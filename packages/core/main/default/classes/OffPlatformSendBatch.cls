/**
 * Sends a data job's exported CSV parts (an archive's, or a backup's) to the off-platform
 * destination: one part per
 * execute (scope 1), so a transaction holds at most one part of about 3 MB under the 12 MB
 * asynchronous heap and the callout size limit. The destination is the installed module's
 * `OffPlatformDestination` with key `offPlatform`; Core names no module class.
 *
 * Its finish hands what was sent and what was not to the job's `ExportFinishHandler`, which
 * the tool that started the send names; nothing is deleted here.
 *
 * Without sharing, and in system mode: a retry started by the nightly run sends parts owned by
 * whoever ran the set. Listed in the without-sharing register.
 */
@NamespaceAccessible
public without sharing class OffPlatformSendBatch implements Database.Batchable<SObject>, Database.AllowsCallouts, Database.Stateful {
	/** The destination key a set or an archive stores. */
	@NamespaceAccessible
	public static final String OFF_PLATFORM = 'offPlatform';
	/** The default: Files only. */
	@NamespaceAccessible
	public static final String FILES = 'files';
	private static final String LOG_CONTEXT = 'OffPlatformSendBatch';

	private final Id jobId;
	private final List<Id> documentIds;
	/** The class name of the job's `ExportFinishHandler`. */
	private final String finishHandler;
	private List<Id> sent = new List<Id>();
	private List<String> failures = new List<String>();

	/** Whether a destination is installed, and when it is not ready or not there, why. */
	@NamespaceAccessible
	public class Status {
		@AuraEnabled
		public Boolean available = false;
		@AuraEnabled
		public String note;

		/** `available`, for another package: an `@AuraEnabled` field cannot be `@NamespaceAccessible`. */
		@NamespaceAccessible
		public Boolean isAvailable() {
			return available;
		}

		/** `note`, for another package. */
		@NamespaceAccessible
		public String noteText() {
			return note;
		}
	}

	/**
	 * @param finishHandler the `ExportFinishHandler` told what was sent once sending ends
	 */
	public OffPlatformSendBatch(Id jobId, List<Id> documentIds, Type finishHandler) {
		this.jobId = jobId;
		this.documentIds = documentIds == null ? new List<Id>() : documentIds;
		this.finishHandler = ExportFinish.nameOf(finishHandler);
	}

	/** The installed off-platform destination, or null when no module provides one. */
	@NamespaceAccessible
	public static OffPlatformDestination destination() {
		for (Object found : ModuleExtensions.all(OffPlatformDestination.class)) {
			OffPlatformDestination candidate = (OffPlatformDestination) found;
			if (candidate.key() == OFF_PLATFORM) {
				return candidate;
			}
		}
		return null;
	}

	/** What the Backup Sets panel and the archive show about the destination. */
	@NamespaceAccessible
	public static Status status() {
		Status result = new Status();
		try {
			OffPlatformDestination found = destination();
			result.available = found != null;
			result.note = found == null ? BarnHelp.text('Core', 'Core_OffPlatform_NotInstalled') : found.notReady();
		} catch (Exception e) {
			ErrorLogger.log(e, LOG_CONTEXT);
			result.note = BarnHelp.text('Core', 'Core_OffPlatform_NotInstalled');
		}
		return result;
	}

	/**
	 * Starts sending these parts of this job, whose `finishHandler` is told what was sent;
	 * returns the async job's Id.
	 */
	@NamespaceAccessible
	public static Id start(Id jobId, List<Id> documentIds, Type finishHandler) {
		return AsyncStarter.batch(new OffPlatformSendBatch(jobId, documentIds, finishHandler), 1, LOG_CONTEXT);
	}

	public Database.QueryLocator start(Database.BatchableContext context) {
		return Database.getQueryLocatorWithBinds(
			'SELECT Id, ContentDocumentId, Title FROM ContentVersion ' +
			'WHERE ContentDocumentId IN :documents AND IsLatest = TRUE ORDER BY CreatedDate',
			new Map<String, Object>{ 'documents' => documentIds },
			AccessLevel.SYSTEM_MODE
		);
	}

	public void execute(Database.BatchableContext context, List<SObject> scope) {
		for (SObject row : scope) {
			ContentVersion part = (ContentVersion) row;
			String failure;
			try {
				OffPlatformDestination found = destination();
				failure = found == null ? BarnHelp.text('Core', 'Core_OffPlatform_NotInstalled') : found.notReady();
				if (failure == null) {
					Blob body = [
						SELECT VersionData
						FROM ContentVersion
						WHERE Id = :part.Id
						WITH SYSTEM_MODE
						LIMIT 1
					]
					.VersionData;
					failure = found.send(part.Title + '.csv', body);
				}
			} catch (Exception e) {
				ErrorLogger.log(e, LOG_CONTEXT, jobId);
				failure = BarnHelp.text('Core', 'Core_OffPlatform_Unexpected', new List<Object>{ e.getTypeName() });
			}
			if (failure == null) {
				sent.add(part.ContentDocumentId);
			} else {
				failures.add(part.Title + ': ' + failure);
			}
		}
	}

	public void finish(Database.BatchableContext context) {
		List<Id> waiting = new List<Id>();
		Set<Id> done = new Set<Id>(sent);
		for (Id documentId : documentIds) {
			if (!done.contains(documentId)) {
				waiting.add(documentId);
			}
		}
		if (!waiting.isEmpty() && failures.isEmpty()) {
			failures.add(BarnHelp.text('Core', 'Core_OffPlatform_FileMissing'));
		}
		if (!failures.isEmpty()) {
			ErrorLogger.logMessage(
				String.join(failures, '\n').left(30000),
				LOG_CONTEXT,
				ErrorLogger.SEVERITY_ERROR,
				jobId
			);
		}
		ExportFinish.handler(finishHandler, jobId)?.afterSent(jobId, sent, waiting, failures);
	}
}
