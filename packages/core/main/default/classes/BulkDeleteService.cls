/**
 * Bulk delete: every record a Find query returns,
 * checked and counted as the person before anything is deleted.
 *
 * Everything the person sends is checked here, as them: the query document through
 * `QueryCompiler` (no SOQL text is accepted), and the object through `DataProtectedFields` and
 * the person's own describe. The job record is the package's own bookkeeping, written in system
 * mode; every record is deleted in the person's own mode, by `BulkDeleteBatch`.
 */
@NamespaceAccessible
public with sharing class BulkDeleteService {
	public static final String OPERATION_DELETE = 'Delete';
	/** How many records the preview names. */
	public static final Integer SAMPLE_SIZE = 5;
	/** The run limit's default. */
	public static final Integer DEFAULT_RUN_LIMIT = 10000;
	/** The run limit's highest value: what one request can count exactly. */
	public static final Integer MAX_RUN_LIMIT = 48000;
	/** How long the platform keeps a deleted record in the Recycle Bin. */
	public static final Integer RECYCLE_BIN_DAYS = 15;
	/** The most kinds of child record the preview names. */
	private static final Integer MAX_CASCADES = 20;
	/** Query rows left free for the reads around a count. */
	private static final Integer COUNT_MARGIN = 100;
	private static final Integer DEFINITION_VERSION = 1;
	/** The definition's source for a delete by file; a query has none. */
	public static final String SOURCE_FILE = 'file';

	/** Raised for anything the person can fix; the message is for them. */
	@NamespaceAccessible
	public class BulkDeleteException extends Exception {
	}

	/** A checked bulk delete: the query document, or a file's rows, and its object. */
	@NamespaceAccessible
	public class Plan {
		public String queryJson;
		/** True when the records are the Matched rows of a delete by file. */
		public Boolean fromFile = false;
		@NamespaceAccessible
		public String objectName;
		@NamespaceAccessible
		public Schema.SObjectType objectType;
		/** The object's name field, when the person may read it; null otherwise. */
		public String nameField;
		/** An archive: when its file was started; a record changed since is kept. */
		public Datetime notChangedAfter;
		/** An archive whose deleted records are emptied from the Recycle Bin. */
		public Boolean emptyRecycleBin = false;
		/** An archive: `offPlatform` sends the file before the delete; else Files only. */
		public String destination;

		/**
		 * What a job keeps: the query document, or the object a file
		 * names, the confirmed count, and an archive's start time and Recycle Bin choice.
		 */
		public String definition(Integer confirmedCount) {
			Map<String, Object> kept = new Map<String, Object>{
				'version' => DEFINITION_VERSION,
				'confirmedCount' => confirmedCount
			};
			if (fromFile) {
				kept.put('source', SOURCE_FILE);
				kept.put('object', objectName);
			} else {
				kept.put('query', JSON.deserializeUntyped(queryJson));
			}
			if (notChangedAfter != null) {
				kept.put(
					'archive',
					new Map<String, Object>{
						'notChangedAfter' => notChangedAfter,
						'emptyRecycleBin' => emptyRecycleBin,
						'destination' => destination
					}
				);
			}
			return JSON.serialize(kept);
		}

		/**
		 * The fields each chunk reads: the Id and the name the journal keeps, and for an
		 * archive when each record last changed.
		 */
		public Set<String> readFields() {
			Set<String> names = new Set<String>{ 'Id' };
			if (nameField != null) {
				names.add(nameField);
			}
			if (notChangedAfter != null) {
				names.add('SystemModstamp');
			}
			return names;
		}

		/** An archive's records changed after its file was started are left alone. */
		public List<SObject> inFile(List<SObject> records) {
			if (notChangedAfter == null) {
				return records;
			}
			List<SObject> kept = new List<SObject>();
			for (SObject record : records) {
				Datetime changed = (Datetime) record.get('SystemModstamp');
				if (changed != null && changed <= notChangedAfter) {
					kept.add(record);
				}
			}
			return kept;
		}

		/** A record's name for the preview and the journal, or its Id. */
		@NamespaceAccessible
		public String nameOf(SObject record) {
			Object name = nameField == null ? null : record.get(nameField);
			return name == null ? String.valueOf(record.Id) : String.valueOf(name);
		}
	}

	/** One record of the preview's sample. */
	public class SampleRecord {
		@AuraEnabled
		public String recordId;
		@AuraEnabled
		public String name;
	}

	/** What a bulk delete would do. */
	@NamespaceAccessible
	public class Preview {
		/** How many records match now: the number the person confirms. */
		@AuraEnabled
		public Integer count;
		@AuraEnabled
		public String objectLabel;
		/** The object's singular label, for a count of one ("1 Contact matches"). */
		@AuraEnabled
		public String objectLabelSingular;
		@AuraEnabled
		public List<SampleRecord> sample = new List<SampleRecord>();
		/** The kinds of child record the platform deletes with each record. */
		@AuraEnabled
		public List<String> cascades = new List<String>();
		/** How many more kinds there are than the list shows. */
		@AuraEnabled
		public Integer cascadesMore = 0;
		/** The last moment an undo could run, if the job started now. */
		@AuraEnabled
		public Datetime undoDeadline;
	}

	// -------------------------------------------------------------------------------------
	// Checking
	// -------------------------------------------------------------------------------------

	/** Checks a query document as the running user. */
	@NamespaceAccessible
	public static Plan plan(String queryJson) {
		Schema.DescribeSObjectResult described;
		try {
			described = QueryFieldCatalog.describeObject(QueryCompiler.parse(queryJson).objectName);
		} catch (QueryFieldCatalog.QueryFieldCatalogException refused) {
			throw new BulkDeleteException(refused.getMessage());
		}
		Plan result = checked(described);
		result.queryJson = queryJson;
		return result;
	}

	/** Checks a delete by file of this object as the running user. */
	public static Plan planForFile(String objectName) {
		Schema.DescribeSObjectResult described;
		try {
			described = QueryFieldCatalog.describeObject(objectName);
		} catch (QueryFieldCatalog.QueryFieldCatalogException refused) {
			throw new BulkDeleteException(refused.getMessage());
		}
		if (!FeatureManagement.checkPermission(BulkDeleteController.PERMISSION)) {
			throw new BulkDeleteException(BarnHelp.text('Core', 'Core_Import_ErrorDeleteNeedsPermission'));
		}
		Plan result = checked(described);
		result.fromFile = true;
		return result;
	}

	/** A plan for an object the person may bulk delete from, or refused naming why. */
	private static Plan checked(Schema.DescribeSObjectResult described) {
		String reason = objectReason(described);
		if (reason != null) {
			throw new BulkDeleteException(
				String.format(
					BarnHelp.text('Core', 'Core_BulkDelete_ErrorObject'),
					new List<Object>{ described.getLabelPlural(), reason }
				)
			);
		}
		Plan result = new Plan();
		result.objectType = described.getSObjectType();
		result.objectName = described.getName();
		result.nameField = DataJobs.nameField(described);
		return result;
	}

	/** Checks a job's stored definition again, as the person running the job. */
	public static Plan planFromDefinition(String definitionJson) {
		Map<String, Object> definition = (Map<String, Object>) JSON.deserializeUntyped(definitionJson);
		if (SOURCE_FILE.equals(definition.get('source'))) {
			return planForFile((String) definition.get('object'));
		}
		Plan result = plan(JSON.serialize(definition.get('query')));
		Map<String, Object> archive = (Map<String, Object>) definition.get('archive');
		if (archive != null) {
			result.notChangedAfter = (Datetime) JSON.deserialize(
				JSON.serialize(archive.get('notChangedAfter')),
				Datetime.class
			);
			result.emptyRecycleBin = archive.get('emptyRecycleBin') == true;
			result.destination = (String) archive.get('destination');
		}
		return result;
	}

	/** Why no record of this object may be bulk deleted, or null when its records may be. */
	public static String objectReason(Schema.DescribeSObjectResult described) {
		String refused = DataProtectedFields.objectRefusal(described.getSObjectType());
		if (refused != null) {
			return refused;
		}
		if (!described.isDeletable()) {
			return BarnHelp.text('Core', 'Core_BulkDelete_ReasonNoDelete');
		}
		if (!described.isUndeletable()) {
			return BarnHelp.text('Core', 'Core_BulkDelete_ReasonNoUndelete');
		}
		return null;
	}

	// -------------------------------------------------------------------------------------
	// Preview
	// -------------------------------------------------------------------------------------

	/**
	 * Counts the records the query matches now, names the first few, and lists what the
	 * platform deletes with them. The count is the number the person confirms; nothing is
	 * deleted.
	 */
	@NamespaceAccessible
	public static Preview preview(String queryJson) {
		Plan checked = plan(queryJson);
		Integer ceiling = runLimit();
		Preview result = new Preview();
		result.count = countWithin(checked, ceiling);
		if (result.count > ceiling) {
			throw new BulkDeleteException(overLimit(ceiling));
		}
		Schema.DescribeSObjectResult described = checked.objectType.getDescribe(SObjectDescribeOptions.DEFERRED);
		fillObjectAndCascades(result, described);
		result.undoDeadline = undoDeadlineFrom(Datetime.now());
		QueryCompiler.Compiled sample = QueryCompiler.compileSelection(queryJson, checked.readFields(), null);
		sample.binds.put('sampleSize', SAMPLE_SIZE);
		for (
			SObject record : Database.queryWithBinds(
				sample.soql + ' ORDER BY Id LIMIT :sampleSize',
				sample.binds,
				AccessLevel.USER_MODE
			)
		) {
			SampleRecord shown = new SampleRecord();
			shown.recordId = record.Id;
			shown.name = checked.nameOf(record);
			result.sample.add(shown);
		}
		return result;
	}

	/** The object's labels and the kinds deleted with it, cut to what the preview shows. */
	private static void fillObjectAndCascades(Preview result, Schema.DescribeSObjectResult described) {
		result.objectLabel = described.getLabelPlural();
		result.objectLabelSingular = described.getLabel();
		List<String> all = cascades(described);
		result.cascadesMore = Math.max(0, all.size() - MAX_CASCADES);
		while (all.size() > MAX_CASCADES) {
			all.remove(all.size() - 1);
		}
		result.cascades = all;
	}

	/** Child objects the platform keeps for itself: a person has no use for them in the list. */
	private static final List<String> SYSTEM_CHILD_SUFFIXES = new List<String>{
		'Share',
		'History',
		'Feed',
		'ChangeEvent'
	};

	/**
	 * True for a sharing, history, feed or change event child, which no one asks about. Archive
	 * rules leave the same kinds out of an archived record.
	 */
	@NamespaceAccessible
	public static Boolean isSystemChild(String apiName) {
		for (String suffix : SYSTEM_CHILD_SUFFIXES) {
			// A custom object's own are Name__Share, Name__History and the like.
			if (apiName != null && apiName.endsWith(suffix)) {
				return true;
			}
		}
		return false;
	}

	/**
	 * Every kind of child record the platform deletes with a record of this object, by plural
	 * label: child relationships marked cascade delete whose object the person may read, less
	 * the platform's own sharing, history and feed objects. BarnCRM's own objects (custom) come
	 * first, then the standard ones, each in alphabetical order.
	 */
	@TestVisible
	private static List<String> cascades(Schema.DescribeSObjectResult described) {
		Set<String> custom = new Set<String>();
		Set<String> standard = new Set<String>();
		for (Schema.ChildRelationship child : described.getChildRelationships()) {
			if (!child.isCascadeDelete() || child.getChildSObject() == null) {
				continue;
			}
			Schema.DescribeSObjectResult childObject = child.getChildSObject()
				.getDescribe(SObjectDescribeOptions.DEFERRED);
			if (!childObject.isAccessible() || !childObject.isQueryable() || isSystemChild(childObject.getName())) {
				continue;
			}
			if (childObject.isCustom()) {
				custom.add(childObject.getLabelPlural());
			} else {
				standard.add(childObject.getLabelPlural());
			}
		}
		List<String> ordered = new List<String>(custom);
		ordered.sort();
		List<String> standardKinds = new List<String>(standard);
		standardKinds.sort();
		ordered.addAll(standardKinds);
		return ordered;
	}

	/**
	 * How many records match, counting at most one past `ceiling`. Refused when none match, or
	 * when the request cannot read enough rows to tell; a count past the ceiling is returned,
	 * so the caller can say which limit it passed.
	 */
	@NamespaceAccessible
	public static Integer countWithin(Plan checked, Integer ceiling) {
		Integer count = DataJobs.countWithin(checked.queryJson, ceiling, COUNT_MARGIN);
		if (count == null) {
			throw new BulkDeleteException(BarnHelp.text('Core', 'Core_BulkUpdate_ErrorTooManyToCount'));
		}
		if (count == 0) {
			throw new BulkDeleteException(BarnHelp.text('Core', 'Core_BulkDelete_ErrorNothingMatches'));
		}
		return count;
	}

	// -------------------------------------------------------------------------------------
	// Start
	// -------------------------------------------------------------------------------------

	/**
	 * Starts a bulk delete of at most `confirmedCount` records after counting again: refused
	 * when more records match now than were confirmed, or than the run limit allows.
	 */
	public static Import_Batch__c start(String queryJson, Integer confirmedCount) {
		Plan checked = plan(queryJson);
		Integer count = confirmedMatches(checked, confirmedCount);
		Import_Batch__c job = createJob(checked, count, confirmedCount);
		return DataJobs.launch(new BulkDeleteBatch(job.Id), job);
	}

	/** How many records match now, refused past the confirmed count or the run limit. */
	private static Integer confirmedMatches(Plan checked, Integer confirmedCount) {
		if (confirmedCount == null || confirmedCount < 1) {
			throw new BulkDeleteException(BarnHelp.text('Core', 'Core_BulkUpdate_ErrorConfirm'));
		}
		Integer ceiling = runLimit();
		if (confirmedCount > ceiling) {
			throw new BulkDeleteException(overLimit(ceiling));
		}
		Integer count = countWithin(checked, confirmedCount);
		if (count > confirmedCount) {
			throw new BulkDeleteException(
				String.format(
					BarnHelp.text('Core', 'Core_BulkDelete_ErrorMoreThanConfirmed'),
					new List<Object>{ confirmedCount.format() }
				)
			);
		}
		return count;
	}

	/**
	 * Starts an archive: the job now, and the export of every readable field to Files, with
	 * the related records the delete takes with each record, whose finish starts the delete. `emptyConfirmedCount`, the count typed a second time, asks
	 * for the Recycle Bin to be emptied too; null leaves it.
	 */
	@NamespaceAccessible
	public static Import_Batch__c startArchive(String queryJson, Integer confirmedCount, Integer emptyConfirmedCount) {
		return startArchive(queryJson, confirmedCount, emptyConfirmedCount, null);
	}

	/**
	 * The same, with where the file goes: `offPlatform` sends it to the backup
	 * destination and deletes only once every part was sent; anything else is Files only.
	 */
	@NamespaceAccessible
	public static Import_Batch__c startArchive(
		String queryJson,
		Integer confirmedCount,
		Integer emptyConfirmedCount,
		String destination
	) {
		Boolean offPlatform = destination == OffPlatformSendBatch.OFF_PLATFORM;
		if (offPlatform && OffPlatformSendBatch.destination() == null) {
			throw new BulkDeleteException(BarnHelp.text('Core', 'Core_OffPlatform_NotInstalled'));
		}
		Plan checked = plan(queryJson);
		checked.destination = offPlatform ? OffPlatformSendBatch.OFF_PLATFORM : null;
		if (emptyConfirmedCount != null && emptyConfirmedCount != confirmedCount) {
			throw new BulkDeleteException(BarnHelp.text('Core', 'Core_Archive_ErrorEmptyConfirm'));
		}
		Integer count = confirmedMatches(checked, confirmedCount);
		checked.notChangedAfter = Datetime.now();
		checked.emptyRecycleBin = emptyConfirmedCount != null;
		// The related records the delete takes with each record are saved with it.
		Schema.DescribeSObjectResult described = checked.objectType.getDescribe(SObjectDescribeOptions.DEFERRED);
		List<ArchiveRecordJson.ChildKind> childKinds = ArchiveRecordJson.childKinds(described);
		Import_Batch__c job = jobFields(checked, count, confirmedCount);
		job.Run_Log__c +=
			'\n' +
			BarnHelp.text('Core', 'Core_Archive_LogSaving') +
			ArchiveRecordJson.notKeptLine(described);
		Database.insert(job, AccessLevel.SYSTEM_MODE);
		String tag = EncodingUtil.convertToHex(Crypto.generateAesKey(128)).left(6);
		job.Job_Id__c = AsyncStarter.batch(
			FindExportBatch.forArchive(
				queryJson,
				backupFieldNames(checked.objectType),
				tag,
				confirmedCount,
				job.Id,
				childKinds
			),
			childKinds.isEmpty() ? BACKUP_PAGE_SIZE : ARCHIVE_WITH_CHILDREN_PAGE_SIZE,
			'BulkDeleteService'
		);
		Database.update(new Import_Batch__c(Id = job.Id, Job_Id__c = job.Job_Id__c), AccessLevel.SYSTEM_MODE);
		return job;
	}

	/**
	 * Called by an archive's export when it finishes: starts the delete of at most the
	 * rows the file holds, or, when the file was not saved in full or more records match now,
	 * marks the job Failed with nothing deleted. Never throws.
	 */
	public static void afterArchiveExport(Id jobId, Boolean exportFailed, Integer rows, String file) {
		afterArchiveExport(jobId, exportFailed, rows, file, null);
	}

	/**
	 * The same, with the file's parts: an archive whose destination is `offPlatform` sends them
	 * first, and its delete starts from `afterArchiveSent`.
	 */
	public static void afterArchiveExport(
		Id jobId,
		Boolean exportFailed,
		Integer rows,
		String file,
		List<Id> documentIds
	) {
		List<Import_Batch__c> found = [
			SELECT Id, Operation_JSON__c, Run_Log__c, Chunk_Size__c
			FROM Import_Batch__c
			WHERE Id = :jobId
			WITH SYSTEM_MODE
			LIMIT 1
		];
		if (found.isEmpty()) {
			return;
		}
		Import_Batch__c job = found[0];
		String failure;
		try {
			if (exportFailed || rows == null || rows < 1) {
				failure = BarnHelp.text('Core', 'Core_Archive_LogNoFile');
			} else {
				Plan checked = planFromDefinition(job.Operation_JSON__c);
				Integer count = confirmedMatches(checked, rows);
				job.Operation_JSON__c = checked.definition(rows);
				job.Run_Log__c +=
					'\n' +
					String.format(
						BarnHelp.text('Core', 'Core_Archive_LogSaved'),
						new List<Object>{ rows.format(), file }
					);
				job.Row_Count__c = count;
				if (checked.destination == OffPlatformSendBatch.OFF_PLATFORM && documentIds != null) {
					Map<String, Object> definition = (Map<String, Object>) JSON.deserializeUntyped(
						job.Operation_JSON__c
					);
					definition.put('documents', documentIds);
					job.Operation_JSON__c = JSON.serialize(definition);
					job.Run_Log__c += '\n' + BarnHelp.text('Core', 'Core_OffPlatform_LogSending');
					Database.update(job, AccessLevel.SYSTEM_MODE);
					OffPlatformSendBatch.start(job.Id, documentIds, BulkDeleteExportFinish.class);
					return;
				}
				Database.update(job, AccessLevel.SYSTEM_MODE);
				launchArchiveDelete(job);
				return;
			}
		} catch (BulkDeleteException refused) {
			failure = refused.getMessage();
		} catch (Exception e) {
			ErrorLogger.log(e, 'BulkDeleteService.afterArchiveExport', jobId);
			failure = BarnHelp.text('Core', 'Core_Archive_LogNoFile');
		}
		Database.update(
			new Import_Batch__c(
				Id = jobId,
				Status__c = ImportBatchService.STATUS_FAILED,
				Completed_At__c = Datetime.now(),
				Run_Log__c = (job.Run_Log__c + '\n' + failure).right(32768)
			),
			AccessLevel.SYSTEM_MODE
		);
	}

	/**
	 * An archive's delete reads one journal page of its file's Ids per chunk, each page
	 * at most the bulk delete chunk size; the job record keeps its own chunk size.
	 */
	private static void launchArchiveDelete(Import_Batch__c job) {
		job.Chunk_Size__c = 1;
		DataJobs.launch(new BulkDeleteBatch(job.Id), job);
	}

	/**
	 * Called when sending an off-platform archive's parts ends: with every part sent,
	 * the delete starts; otherwise the job is Failed, nothing is deleted and the file stays in
	 * Files. Never throws.
	 */
	public static void afterArchiveSent(Id jobId, List<Id> sent, List<Id> waiting, List<String> failures) {
		Import_Batch__c job;
		try {
			job = [
				SELECT Id, Operation_JSON__c, Run_Log__c, Chunk_Size__c
				FROM Import_Batch__c
				WHERE Id = :jobId
				WITH SYSTEM_MODE
				LIMIT 1
			];
			if (waiting.isEmpty()) {
				job.Run_Log__c +=
					'\n' + BarnHelp.text('Core', 'Core_OffPlatform_LogSent', new List<Object>{ sent.size() });
				Database.update(job, AccessLevel.SYSTEM_MODE);
				launchArchiveDelete(job);
				return;
			}
		} catch (Exception e) {
			ErrorLogger.log(e, 'BulkDeleteService.afterArchiveSent', jobId);
			if (job == null) {
				return;
			}
		}
		Database.update(
			new Import_Batch__c(
				Id = jobId,
				Status__c = ImportBatchService.STATUS_FAILED,
				Completed_At__c = Datetime.now(),
				Run_Log__c = (job.Run_Log__c +
					'\n' +
					BarnHelp.text(
						'Core',
						'Core_OffPlatform_LogArchiveNotSent',
						new List<Object>{ failures.isEmpty() ? '' : failures[0] }
					))
					.right(32768)
			),
			AccessLevel.SYSTEM_MODE
		);
	}

	/**
	 * The job record, committed when it starts, with its undo deadline stamped then: the
	 * earlier of the import undo window and the Recycle Bin's 15 days.
	 */
	@TestVisible
	private static Import_Batch__c createJob(Plan checked, Integer count, Integer confirmedCount) {
		Import_Batch__c job = jobFields(checked, count, confirmedCount);
		Database.insert(job, AccessLevel.SYSTEM_MODE);
		return job;
	}

	/** A bulk delete job's fields as it starts, not yet saved. */
	private static Import_Batch__c jobFields(Plan checked, Integer count, Integer confirmedCount) {
		Datetime now = Datetime.now();
		Import_Batch__c job = new Import_Batch__c(
			Operation__c = OPERATION_DELETE,
			Operation_JSON__c = checked.definition(confirmedCount),
			Status__c = ImportBatchService.STATUS_COMMITTING,
			Is_Dry_Run__c = false,
			Row_Count__c = count,
			Rows_Created__c = 0,
			Rows_Updated__c = 0,
			Rows_Matched__c = 0,
			Rows_Rejected__c = 0,
			Rows_Deleted__c = 0,
			Chunk_Size__c = DataJobs.chunkSize(),
			Started_At__c = now,
			Committed_By__c = UserInfo.getUserId(),
			Undo_Deadline__c = undoDeadlineFrom(now),
			Run_Log__c = String.format(
				BarnHelp.text('Core', 'Core_BulkDelete_LogStarted'),
				new List<Object>{
					UserInfo.getName(),
					now.format(),
					count.format(),
					checked.objectType.getDescribe(SObjectDescribeOptions.DEFERRED).getLabelPlural(),
					confirmedCount.format()
				}
			)
		);
		return job;
	}

	// -------------------------------------------------------------------------------------
	// Delete by file
	// -------------------------------------------------------------------------------------

	/**
	 * What deleting the Matched rows of a dry run of a delete by file would do: their count
	 * (the number the person confirms), five of them by name, the cascade kinds and the undo
	 * deadline. Nothing is deleted; the run limit is checked when it starts.
	 */
	public static Preview filePreview(Id batchId) {
		Import_Batch__c batch = dryRunOfFile(batchId);
		Plan checked = planForFile(objectOfFile(batch));
		Preview result = new Preview();
		result.count = matchedRows(batch.Id);
		Schema.DescribeSObjectResult described = checked.objectType.getDescribe(SObjectDescribeOptions.DEFERRED);
		fillObjectAndCascades(result, described);
		result.undoDeadline = undoDeadlineFrom(Datetime.now());
		Set<Id> firstIds = new Set<Id>();
		for (Import_Row__c row : [
			SELECT Gift_Id__c
			FROM Import_Row__c
			WHERE Import_Batch__c = :batch.Id AND Status__c = :ImportRowProcessor.STATUS_MATCHED AND Gift_Id__c != NULL
			WITH SYSTEM_MODE
			ORDER BY Row_Number__c
			LIMIT :SAMPLE_SIZE
		]) {
			firstIds.add(row.Gift_Id__c);
		}
		for (SObject record : readAgain(checked, firstIds)) {
			SampleRecord shown = new SampleRecord();
			shown.recordId = record.Id;
			shown.name = checked.nameOf(record);
			result.sample.add(shown);
		}
		return result;
	}

	/**
	 * Starts the bulk delete of a delete by file's Matched rows: refused unless the
	 * count typed is the number of Matched rows and within the run limit. The import batch
	 * becomes the bulk delete job, so it leaves the import history.
	 */
	public static Import_Batch__c startFromFile(Id batchId, Integer confirmedCount) {
		Import_Batch__c batch = dryRunOfFile(batchId);
		Plan checked = planForFile(objectOfFile(batch));
		Integer count = matchedRows(batch.Id);
		if (count == 0) {
			throw new BulkDeleteException(BarnHelp.text('Core', 'Core_BulkDelete_ErrorNothingMatches'));
		}
		Integer ceiling = runLimit();
		if (count > ceiling) {
			throw new BulkDeleteException(overLimit(ceiling));
		}
		if (confirmedCount != count) {
			throw new BulkDeleteException(
				String.format(
					BarnHelp.text('Core', 'Core_Import_ErrorDeleteCountDiffers'),
					new List<Object>{ count.format() }
				)
			);
		}
		// Locked, so two starts at once cannot both find the dry run complete.
		Import_Batch__c locked = [
			SELECT Id, Status__c, Run_Log__c
			FROM Import_Batch__c
			WHERE Id = :batch.Id
			WITH SYSTEM_MODE
			LIMIT 1
			FOR UPDATE
		];
		if (!ImportBatchService.STATUS_DRY_RUN_COMPLETE.equals(locked.Status__c)) {
			throw new BulkDeleteException(BarnHelp.text('Core', 'Core_Import_ErrorDryRunFirst'));
		}
		Import_Batch__c job = jobFields(checked, count, count);
		job.Id = batch.Id;
		if (String.isNotBlank(locked.Run_Log__c)) {
			job.Run_Log__c = (locked.Run_Log__c + '\n' + job.Run_Log__c).right(32768);
		}
		Database.update(job, AccessLevel.SYSTEM_MODE);
		return DataJobs.launch(new BulkDeleteBatch(job.Id), job);
	}

	/**
	 * The records a delete by file's chunk names, read again as the person: a record deleted or
	 * hidden since the dry run is not returned. Object and field names come from describe.
	 */
	public static List<SObject> readAgain(Plan checked, Set<Id> ids) {
		if (ids.isEmpty()) {
			return new List<SObject>();
		}
		return Database.queryWithBinds(
			'SELECT ' +
				String.join(new List<String>(checked.readFields()), ', ') +
				' FROM ' +
				checked.objectName +
				' WHERE Id IN :ids',
			new Map<String, Object>{ 'ids' => ids },
			AccessLevel.USER_MODE
		);
	}

	/** A completed dry run of a delete by file, read as the person, or refused. */
	private static Import_Batch__c dryRunOfFile(Id batchId) {
		Import_Batch__c batch = ImportBatchSelector.selectById(batchId);
		if (batch == null) {
			throw new BulkDeleteException(BarnHelp.text('Core', 'Core_Import_ErrorBatchGone'));
		}
		if (!ImportBatchService.STATUS_DRY_RUN_COMPLETE.equals(batch.Status__c)) {
			throw new BulkDeleteException(BarnHelp.text('Core', 'Core_Import_ErrorDryRunFirst'));
		}
		return batch;
	}

	/** The object a delete by file's template names, or refused when it does not delete. */
	private static String objectOfFile(Import_Batch__c batch) {
		Import_Template__c template = ImportTemplateSelector.selectById(batch.Import_Template__c);
		Schema.SObjectType type = ImportObjectSchema.typeOf(template);
		if (type == null || ImportObjectSchema.operationOf(template) != ImportObjectSchema.OPERATION_DELETE) {
			throw new BulkDeleteException(BarnHelp.text('Core', 'Core_Import_ErrorNotDeleteByFile'));
		}
		return type.getDescribe(SObjectDescribeOptions.DEFERRED).getName();
	}

	/** How many rows the dry run Matched: the records a delete by file deletes. */
	private static Integer matchedRows(Id batchId) {
		Integer matched = ImportBatchSelector.countRowsByStatus(batchId).get(ImportRowProcessor.STATUS_MATCHED);
		return matched == null ? 0 : matched;
	}

	// -------------------------------------------------------------------------------------
	// Download these records first
	// -------------------------------------------------------------------------------------

	/** Records read per page of a download: every readable field, so fewer than Find's. */
	@NamespaceAccessible
	public static final Integer BACKUP_PAGE_SIZE = 200;
	/** Records per chunk of an archive that also saves related records, which each chunk reads. */
	private static final Integer ARCHIVE_WITH_CHILDREN_PAGE_SIZE = 100;

	/** One column of a download: a field the person may read. */
	public class BackupColumn {
		@AuraEnabled
		public String fieldName;
		@AuraEnabled
		public String label;
	}

	/** One page of the records a delete would delete, with every field the person may read. */
	public class BackupPage {
		@AuraEnabled
		public String objectName;
		@AuraEnabled
		public List<BackupColumn> columns = new List<BackupColumn>();
		@AuraEnabled
		public List<SObject> rows = new List<SObject>();
		/** Where the next page starts; the browser sends it back. */
		@AuraEnabled
		public String lastId;
		@AuraEnabled
		public Boolean done = true;
	}

	/**
	 * One page of the records a bulk delete (a query document) or a delete by file (a batch's
	 * Matched rows) would delete, in Id order after `afterId`, read as the person with every
	 * field they may read. Nothing is written.
	 */
	public static BackupPage backupPage(String queryJson, Id batchId, String afterId) {
		Plan checked;
		List<Id> ids = new List<Id>();
		if (batchId != null) {
			checked = planForFile(objectOfFile(dryRunOfFile(batchId)));
			// The rows are the package's own bookkeeping; the records are read below
			// as the person.
			for (
				SObject row : Database.queryWithBinds(
					'SELECT Gift_Id__c FROM Import_Row__c WHERE Import_Batch__c = :batchId' +
						' AND Status__c = :matched AND Gift_Id__c != NULL' +
						(String.isBlank(afterId) ? '' : ' AND Gift_Id__c > :after') +
						' ORDER BY Gift_Id__c LIMIT :pageSize',
					new Map<String, Object>{
						'batchId' => batchId,
						'matched' => ImportRowProcessor.STATUS_MATCHED,
						'after' => afterId,
						'pageSize' => BACKUP_PAGE_SIZE
					},
					AccessLevel.SYSTEM_MODE
				)
			) {
				ids.add(Id.valueOf((String) row.get('Gift_Id__c')));
			}
		} else {
			checked = plan(queryJson);
			Id after = String.isBlank(afterId) ? null : Id.valueOf(afterId);
			for (SObject record : QueryCompiler.run(QueryCompiler.compileIdPage(queryJson, after, BACKUP_PAGE_SIZE))) {
				ids.add(record.Id);
			}
		}
		BackupPage page = new BackupPage();
		page.objectName = checked.objectName;
		List<String> fieldNames = new List<String>();
		for (Schema.DescribeFieldResult field : backupFields(checked.objectType)) {
			BackupColumn column = new BackupColumn();
			column.fieldName = field.getName();
			column.label = field.getLabel();
			page.columns.add(column);
			fieldNames.add(column.fieldName);
		}
		page.done = ids.size() < BACKUP_PAGE_SIZE;
		page.lastId = ids.isEmpty() ? afterId : String.valueOf(ids[ids.size() - 1]);
		if (!ids.isEmpty()) {
			page.rows = Database.queryWithBinds(
				'SELECT ' +
					String.join(fieldNames, ', ') +
					' FROM ' +
					checked.objectName +
					' WHERE Id IN :ids ORDER BY Id',
				new Map<String, Object>{ 'ids' => ids },
				AccessLevel.USER_MODE
			);
		}
		return page;
	}

	/** The API names of `backupFields`, in the same order: what an archive or a Backup Set saves. */
	@NamespaceAccessible
	public static List<String> backupFieldNames(Schema.SObjectType type) {
		List<String> names = new List<String>();
		for (Schema.DescribeFieldResult field : backupFields(type)) {
			names.add(field.getName());
		}
		return names;
	}

	/**
	 * The fields a download holds: every field the person may read, Id first, leaving out
	 * compound address and location fields (their parts are listed) and binary content. Backup
	 * Sets save the same fields.
	 */
	public static List<Schema.DescribeFieldResult> backupFields(Schema.SObjectType type) {
		List<Schema.DescribeFieldResult> result = new List<Schema.DescribeFieldResult>();
		List<Schema.DescribeFieldResult> others = new List<Schema.DescribeFieldResult>();
		for (Schema.SObjectField token : type.getDescribe().fields.getMap().values()) {
			Schema.DescribeFieldResult field = token.getDescribe();
			Schema.DisplayType kind = field.getType();
			if (
				!field.isAccessible() ||
				kind == Schema.DisplayType.ADDRESS ||
				kind == Schema.DisplayType.LOCATION ||
				kind == Schema.DisplayType.BASE64
			) {
				continue;
			}
			if (field.getName() == 'Id') {
				result.add(field);
			} else {
				others.add(field);
			}
		}
		result.addAll(others);
		return result;
	}

	// -------------------------------------------------------------------------------------
	// Undo
	// -------------------------------------------------------------------------------------

	/** What an undo of a bulk delete would bring back. */
	public class UndoPreview {
		@AuraEnabled
		public Boolean allowed = false;
		@AuraEnabled
		public String reason;
		/** The records the job deleted: the number the person confirms. */
		@AuraEnabled
		public Integer records = 0;
	}

	/**
	 * Whether a bulk delete can be undone now and how many records it deleted, with the
	 * import undo's guards: once, within the Undo Deadline, not while it runs.
	 */
	public static UndoPreview undoPreview(Id jobId) {
		UndoPreview view = new UndoPreview();
		Import_Batch__c job = jobById(jobId);
		if (job != null && !OPERATION_DELETE.equals(job.Operation__c)) {
			job = null;
		}
		view.reason = job == null
			? BarnHelp.text('Core', 'Core_BulkDelete_ErrorNotBulkDelete')
			: ImportUndoService.refusal(job);
		if (job == null) {
			return view;
		}
		if (binEmptied(job)) {
			view.reason = BarnHelp.text('Core', 'Core_Archive_UndoEmptied');
		}
		view.records = job.Rows_Deleted__c == null ? 0 : job.Rows_Deleted__c.intValue();
		// A job the platform stopped before its finish counted keeps the journal's count.
		if (view.records == 0) {
			view.records = deletedEntries(job.Id);
		}
		if (String.isBlank(view.reason) && view.records == 0) {
			view.reason = BarnHelp.text('Core', 'Core_BulkDelete_UndoNothing');
		}
		view.allowed = String.isBlank(view.reason);
		return view;
	}

	/**
	 * Starts the undo after checking every guard again and that the number of records is the
	 * number the person was shown; takes the once-only latch first.
	 */
	public static Id undo(Id jobId, Integer confirmedRecords) {
		UndoPreview view = undoPreview(jobId);
		if (!view.allowed) {
			throw new BulkDeleteException(view.reason);
		}
		if (confirmedRecords != view.records) {
			throw new BulkDeleteException(
				String.format(
					BarnHelp.text('Core', 'Core_BulkDelete_UndoCountChanged'),
					new List<Object>{
						String.valueOf(confirmedRecords == null ? 0 : confirmedRecords),
						String.valueOf(view.records)
					}
				)
			);
		}
		ImportUndoService.latch(jobId);
		return AsyncStarter.batch(new BulkDeleteUndoBatch(jobId, view.records), 1, 'BulkDeleteService');
	}

	/** An archive that emptied the Recycle Bin, so has nothing to undelete. */
	public static Boolean binEmptied(Import_Batch__c job) {
		return String.isNotBlank(job.Operation_JSON__c) && job.Operation_JSON__c.contains('"emptyRecycleBin":true');
	}

	/** A data job by Id, with the fields the undo guards read, in system mode. */
	private static Import_Batch__c jobById(Id jobId) {
		List<Import_Batch__c> found = [
			SELECT
				Id,
				Status__c,
				Is_Dry_Run__c,
				Undo_Deadline__c,
				Completed_At__c,
				Job_Id__c,
				Operation__c,
				Operation_JSON__c,
				Rows_Deleted__c
			FROM Import_Batch__c
			WHERE Id = :jobId
			WITH SYSTEM_MODE
			LIMIT 1
		];
		return found.isEmpty() ? null : found[0];
	}

	/** How many Deleted entries a job's commit journal holds. */
	private static Integer deletedEntries(Id jobId) {
		return ImportJournalService.actionCount(
			jobId,
			ImportJournalService.PHASE_COMMIT,
			ImportJournalService.ACTION_DELETED
		);
	}

	/** The undo deadline of a bulk delete started at `startedAt`. */
	public static Datetime undoDeadlineFrom(Datetime startedAt) {
		return startedAt.addDays(Math.min(ImportBatchService.undoWindowDays(), RECYCLE_BIN_DAYS));
	}

	/** The run limit from BarnCRM Settings, held between 1 and MAX_RUN_LIMIT. */
	@NamespaceAccessible
	public static Integer runLimit() {
		return DataJobs.wholeNumberSetting('Bulk_Delete_Run_Limit__c', DEFAULT_RUN_LIMIT, 1, MAX_RUN_LIMIT);
	}

	public static String overLimit(Integer ceiling) {
		return String.format(
			BarnHelp.text('Core', 'Core_BulkDelete_ErrorOverLimit'),
			new List<Object>{ ceiling.format() }
		);
	}
}
