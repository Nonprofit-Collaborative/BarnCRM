/**
 * Find's export to Files,
 * run as the person who started it.
 *
 * - **At most the export limit.** The query locator is the document's filter in Id order, in
 *   user mode, with the limit as its LIMIT, so the server never reads past it.
 * - **CSV parts in Files.** Rows are written as CSV into a text buffer kept between
 *   chunks; a new `ContentVersion`, owned by the person, is written every `ROWS_PER_PART` rows or
 *   about `CHARS_PER_PART` characters, each with the header row. A `ContentVersion` cannot be
 *   appended to, and one transaction's heap cannot hold a large export.
 * - **Told when it is over.** The finish writes the last part and sends the notification,
 *   opening the first file.
 */
@NamespaceAccessible
public with sharing class FindExportBatch implements Database.Batchable<SObject>, Database.Stateful {
	/** Records per chunk: wide rows, so fewer than a query page. */
	public static final Integer SCOPE = 500;
	@TestVisible
	private static Integer rowsPerPart = 50000;
	@TestVisible
	private static Integer charsPerPart = 4000000;
	/**
	 * An archive's or a Backup Set run's parts are smaller, so one part and its request
	 * fit one asynchronous transaction's heap and the callout size limit when sent off platform.
	 */
	@TestVisible
	private static Integer archiveCharsPerPart = 3000000;
	private Integer partChars = charsPerPart;

	private static final String CRLF = '\r\n';
	private static final String BYTE_ORDER_MARK = String.fromCharArray(new List<Integer>{ 65279 });

	private final String queryJson;
	private final Map<String, String> labelsByPath;
	private final String tag;
	private final Integer rowLimit;
	private final Id recipientId;

	private List<String> paths = new List<String>();
	private String objectName;
	private String header;
	private List<String> buffer = new List<String>();
	private Integer bufferChars = 0;
	private Integer rowsInPart = 0;
	private Integer rowsWritten = 0;
	/** Every file written, the records' and their related records'. */
	private Integer parts = 0;
	/**
	 * The records' own files, numbered apart from their related records' files, so the first is
	 * always part 1, the title the run log and a Backup Set name.
	 */
	private Integer recordParts = 0;
	private Id firstDocumentId;
	private Boolean failed = false;
	/** An archive: every field it saves, headed by API name, and its bulk delete job. */
	private Set<String> archiveFields;
	private Id archiveJobId;
	/** A data job's export: the job, and the `ExportFinishHandler` its finish hands the result to. */
	private Id finishJobId;
	private String finishHandler;
	/** An archive's or a data job export's parts, in order, so they can be found again. */
	private List<Id> documentIds = new List<Id>();
	/**
	 * An archive, or the backup before an archive rule run: the cascade-delete related records
	 * the delete would take with each record, written as CSV parts of their own, by child object
	 * and field.
	 */
	private Map<String, ChildPart> childParts;
	/** Related rows one chunk reads at most; past it the backup fails, so no archive starts. */
	@TestVisible
	private static Integer childRowsPerChunk = 10000;

	/** One kind of related record being backed up, and its unwritten rows. */
	private class ChildPart {
		String objectName;
		String fieldName;
		List<String> paths;
		String header;
		List<String> buffer = new List<String>();
		Integer chars = 0;
		Integer parts = 0;
	}

	/**
	 * A backup with related records: a data job export's file of the records, plus the related
	 * records of each kind in `childKinds`, read with each chunk in user mode.
	 */
	@NamespaceAccessible
	public static FindExportBatch forArchiveBackup(
		String queryJson,
		List<String> fields,
		String tag,
		Integer rowLimit,
		Id jobId,
		List<ArchiveRecordJson.ChildKind> childKinds,
		Type finishHandler
	) {
		FindExportBatch backup = forBackup(queryJson, fields, tag, rowLimit, jobId, finishHandler);
		backup.addChildParts(childKinds);
		return backup;
	}

	/**
	 * An archive's export: the query's records with these fields, at most `rowLimit`, and the
	 * related records of each kind in `childKinds`, which the delete takes with them, each kind
	 * in parts of its own; its finish hands the bulk delete job the rows written
	 * (`BulkDeleteExportFinish`). A chunk whose related records cannot all be read fails the
	 * export, so nothing is deleted.
	 */
	public static FindExportBatch forArchive(
		String queryJson,
		List<String> fields,
		String tag,
		Integer rowLimit,
		Id jobId,
		List<ArchiveRecordJson.ChildKind> childKinds
	) {
		FindExportBatch archive = fileExport(queryJson, fields, tag, rowLimit);
		archive.archiveJobId = jobId;
		archive.finishJobId = jobId;
		archive.finishHandler = ExportFinish.nameOf(BulkDeleteExportFinish.class);
		archive.addChildParts(childKinds);
		return archive;
	}

	/** One part per kind of related record, headed by API name, written as the chunks read them. */
	private void addChildParts(List<ArchiveRecordJson.ChildKind> childKinds) {
		if (childKinds == null || childKinds.isEmpty()) {
			return;
		}
		childParts = new Map<String, ChildPart>();
		for (ArchiveRecordJson.ChildKind kind : childKinds) {
			ChildPart part = new ChildPart();
			part.objectName = kind.objectName;
			part.fieldName = kind.fieldName;
			part.paths = BulkDeleteService.backupFieldNames(NamespaceUtil.objectType(kind.objectName));
			List<String> names = new List<String>();
			for (String path : part.paths) {
				names.add(cell(path, false));
			}
			part.header = String.join(names, ',');
			childParts.put(kind.objectName + '.' + kind.fieldName, part);
		}
	}

	/**
	 * A data job's backup file of the query's records with these fields, at most `rowLimit`,
	 * deleting nothing; its finish hands the result to `finishHandler`, an
	 * `ExportFinishHandler` the job's tool provides.
	 */
	@NamespaceAccessible
	public static FindExportBatch forBackup(
		String queryJson,
		List<String> fields,
		String tag,
		Integer rowLimit,
		Id jobId,
		Type finishHandler
	) {
		FindExportBatch backup = fileExport(queryJson, fields, tag, rowLimit);
		backup.finishJobId = jobId;
		backup.finishHandler = ExportFinish.nameOf(finishHandler);
		return backup;
	}

	/** An archive-shaped export: every field headed by API name, in parts sized to be sent on. */
	private static FindExportBatch fileExport(String queryJson, List<String> fields, String tag, Integer rowLimit) {
		FindExportBatch made = new FindExportBatch(queryJson, null, tag, rowLimit);
		made.archiveFields = new Set<String>(fields);
		// Smaller still when the destination asks: a multipart request holds the part more than once.
		Integer asked = OffPlatformSendBatch.destination()?.partChars();
		made.partChars = Math.min(charsPerPart, Math.min(archiveCharsPerPart, asked ?? archiveCharsPerPart));
		return made;
	}

	/**
	 * @param queryJson the Find query document
	 * @param labelsByPath each column's label as the page shows it, by field path
	 * @param tag six hex digits naming this export's files
	 * @param rowLimit the export row limit
	 */
	public FindExportBatch(String queryJson, Map<String, String> labelsByPath, String tag, Integer rowLimit) {
		this.queryJson = queryJson;
		this.labelsByPath = new Map<String, String>();
		if (labelsByPath != null) {
			for (String path : labelsByPath.keySet()) {
				this.labelsByPath.put(path.toLowerCase(), labelsByPath.get(path));
			}
		}
		this.tag = tag;
		this.rowLimit = rowLimit;
		this.recipientId = JobNotifier.starter();
	}

	public Database.QueryLocator start(Database.BatchableContext context) {
		try {
			QueryCompiler.Compiled compiled;
			if (archiveFields == null) {
				compiled = QueryCompiler.compileServerExport(queryJson, rowLimit);
			} else {
				compiled = QueryCompiler.compileSelection(queryJson, archiveFields, null);
				compiled.binds.put('exportLimit', rowLimit);
				compiled.soql += ' ORDER BY Id LIMIT :exportLimit';
			}
			objectName = compiled.objectName;
			paths = compiled.fields;
			List<String> labels = new List<String>();
			for (String path : paths) {
				String label = labelsByPath.get(path.toLowerCase());
				labels.add(cell(String.isBlank(label) ? path : label, false));
			}
			header = String.join(labels, ',');
			return Database.getQueryLocatorWithBinds(compiled.soql, compiled.binds, AccessLevel.USER_MODE);
		} catch (Exception e) {
			failed = true;
			if (!(e instanceof QueryCompiler.QueryCompilerException)) {
				ErrorLogger.log(e, 'FindExportBatch.start');
			}
			return Database.getQueryLocatorWithBinds(
				'SELECT Id FROM User WHERE Id = NULL',
				new Map<String, Object>(),
				AccessLevel.SYSTEM_MODE
			);
		}
	}

	public void execute(Database.BatchableContext context, List<SObject> records) {
		try {
			for (SObject record : records) {
				List<String> cells = new List<String>();
				for (String path : paths) {
					cells.add(valueCell(record, path));
				}
				String line = String.join(cells, ',');
				buffer.add(line);
				bufferChars += line.length() + 2;
				rowsInPart++;
				rowsWritten++;
				if (rowsInPart >= rowsPerPart || bufferChars >= partChars) {
					writePart();
				}
			}
			if (childParts != null && !records.isEmpty()) {
				backUpChildren(new Map<Id, SObject>(records).keySet());
			}
			if (archiveJobId != null) {
				journalWritten(records);
			}
		} catch (Exception e) {
			failed = true;
			ErrorLogger.log(e, 'FindExportBatch.execute');
		}
	}

	/**
	 * An archive journals the Ids it wrote, the only records its delete takes; a write
	 * that fails fails the export, so nothing is deleted.
	 */
	private void journalWritten(List<SObject> records) {
		List<Map<String, Object>> entries = new List<Map<String, Object>>();
		for (SObject record : records) {
			entries.add(
				new Map<String, Object>{
					'action' => ImportJournalService.PHASE_ARCHIVED,
					'object' => objectName,
					'id' => String.valueOf(record.Id)
				}
			);
		}
		if (!ImportJournalService.write(archiveJobId, ImportJournalService.PHASE_ARCHIVED, entries)) {
			failed = true;
		}
	}

	/** Adds the related records of these records to their parts, in user mode, as the archive reads them. */
	private void backUpChildren(Set<Id> ids) {
		Integer read = 0;
		for (ChildPart part : childParts.values()) {
			Integer room = childRowsPerChunk - read + 1;
			Integer readLimit = ArchiveRecordJson.readLimit(part.objectName, room);
			List<SObject> found = ArchiveRecordJson.readChildren(
				'SELECT ' +
					String.join(part.paths, ', ') +
					' FROM ' +
					part.objectName +
					' WHERE ' +
					part.fieldName +
					' IN :ids ORDER BY Id LIMIT :room',
				new Map<String, Object>{ 'ids' => ids, 'room' => readLimit }
			);
			read += found.size();
			if (read > childRowsPerChunk || ArchiveRecordJson.isCutOff(readLimit, room, found.size())) {
				failed = true;
				return;
			}
			for (SObject child : found) {
				List<String> cells = new List<String>();
				for (String path : part.paths) {
					cells.add(valueCell(child, path));
				}
				String line = String.join(cells, ',');
				part.buffer.add(line);
				part.chars += line.length() + 2;
				if (part.buffer.size() >= rowsPerPart || part.chars >= partChars) {
					writeChildPart(part);
				}
			}
		}
	}

	/** Writes a related kind's rows as its next part, titled by its object and field. */
	private void writeChildPart(ChildPart part) {
		part.parts++;
		parts++;
		String title = titleOf(part.objectName + '.' + part.fieldName, tag, part.parts);
		ContentVersion version = new ContentVersion(
			Title = title,
			PathOnClient = title + '.csv',
			VersionData = Blob.valueOf(BYTE_ORDER_MARK + part.header + CRLF + String.join(part.buffer, CRLF) + CRLF)
		);
		Database.insert(version, AccessLevel.USER_MODE);
		documentIds.add(
			[SELECT ContentDocumentId FROM ContentVersion WHERE Id = :version.Id WITH USER_MODE LIMIT 1]
			.ContentDocumentId
		);
		part.buffer = new List<String>();
		part.chars = 0;
	}

	public void finish(Database.BatchableContext context) {
		// A chunk stopped by a limit is not in the files and no catch saw it: the run
		// fails, so a Backup Set keeps its older runs and an archive deletes nothing.
		failed |= DataJobs.chunkStopped(context, null);
		try {
			for (ChildPart part : childParts == null ? new List<ChildPart>() : childParts.values()) {
				if (!part.buffer.isEmpty()) {
					writeChildPart(part);
				}
			}
			if (!buffer.isEmpty() || recordParts == 0) {
				writePart();
			}
		} catch (Exception e) {
			failed = true;
			ErrorLogger.log(e, 'FindExportBatch.finish');
		}
		JobNotifier.aboutRecord(
			recipientId,
			System.Label.Core_Find_ExportFiles,
			failed,
			String.format(
				BarnHelp.text('Core', 'Core_JobNotice_FindExportBody'),
				new List<Object>{ rowsWritten.format(), parts.format() }
			),
			firstDocumentId
		);
		if (finishJobId != null) {
			ExportFinish result = new ExportFinish();
			result.jobId = finishJobId;
			result.failed = failed;
			result.rows = rowsWritten;
			result.parts = parts;
			result.firstDocumentId = firstDocumentId;
			result.firstTitle = titleOf(objectName, tag, 1);
			result.full = rowsWritten >= rowLimit;
			result.documentIds = documentIds;
			ExportFinish.handler(finishHandler, finishJobId)?.afterExport(result);
		}
	}

	/** Writes the buffer as the next part, with the header row, as a file the person owns. */
	private void writePart() {
		parts++;
		recordParts++;
		String title = titleOf(objectName, tag, recordParts);
		String body =
			BYTE_ORDER_MARK +
			(header == null ? '' : header) +
			CRLF +
			(buffer.isEmpty() ? '' : String.join(buffer, CRLF) + CRLF);
		ContentVersion version = new ContentVersion(
			Title = title,
			PathOnClient = title + '.csv',
			VersionData = Blob.valueOf(body)
		);
		Database.insert(version, AccessLevel.USER_MODE);
		if (firstDocumentId == null || archiveFields != null) {
			Id documentId = [
				SELECT ContentDocumentId
				FROM ContentVersion
				WHERE Id = :version.Id
				WITH USER_MODE
				LIMIT 1
			]
			.ContentDocumentId;
			firstDocumentId = firstDocumentId == null ? documentId : firstDocumentId;
			documentIds.add(documentId);
		}
		buffer = new List<String>();
		bufferChars = 0;
		rowsInPart = 0;
	}

	/** A part's title: `Contact-2026-10-13-a1b2c3-part-2`. */
	public static String titleOf(String objectName, String tag, Integer part) {
		return String.valueOf(objectName == null ? 'export' : objectName) +
			'-' +
			String.valueOf(Date.today()) +
			'-' +
			tag +
			'-part-' +
			part;
	}

	/** The cell for a field path such as `Account.Name`, as the page shows the value. */
	private static String valueCell(SObject record, String path) {
		List<String> names = path.split('\\.');
		SObject current = record;
		for (Integer i = 0; i < names.size() - 1 && current != null; i++) {
			current = current.getSObject(names[i]);
		}
		Object value = current == null ? null : current.get(names[names.size() - 1]);
		if (value == null) {
			return '';
		}
		if (value instanceof Datetime) {
			return ((Datetime) value).formatGmt('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'Z\'');
		}
		if (value instanceof Date) {
			return String.valueOf(value);
		}
		if (value instanceof Decimal) {
			return ((Decimal) value).toPlainString();
		}
		Boolean numeric = value instanceof Integer || value instanceof Long || value instanceof Double;
		return cell(String.valueOf(value), numeric);
	}

	/**
	 * One CSV cell as `c/findCsv` writes it: text starting = + - @, a tab or a carriage
	 * return gets a leading single quote, and a cell holding a comma, quote or line break is
	 * quoted.
	 */
	@TestVisible
	private static String cell(String text, Boolean numeric) {
		String result = text == null ? '' : text;
		if (!numeric && result.length() > 0 && '=+-@\t\r'.contains(result.left(1))) {
			result = '\'' + result;
		}
		if (result.contains(',') || result.contains('"') || result.contains('\r') || result.contains('\n')) {
			result = '"' + result.replace('"', '""') + '"';
		}
		return result;
	}
}
