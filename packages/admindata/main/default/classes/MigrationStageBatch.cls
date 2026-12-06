/**
 * Reads an import step's source records into its Import Batch, page by page, in the running
 * administrator's access, then starts the batch's dry run. Each
 * record becomes one staged row, or the rows the kit's extension returns, its linked columns
 * pointing at what earlier steps moved. A failure, or a page the platform stopped on a
 * limit, stops the staging and marks the batch Failed with the reason in its run log, so the
 * step can be started again; nothing outside the batch is written.
 */
public with sharing class MigrationStageBatch implements Database.Batchable<SObject>, Database.Stateful {
	private static final String CONTEXT = 'MigrationStageBatch';

	private Id batchId;
	private String kitKey;
	private String stepKey;
	/** The file row number of the next staged row: row 1 is a file's header. */
	private Integer nextRow = 2;
	private String failure;

	public MigrationStageBatch(Id batchId, String kitKey, String stepKey) {
		this.batchId = batchId;
		this.kitKey = kitKey;
		this.stepKey = stepKey;
	}

	public Database.QueryLocator start(Database.BatchableContext job) {
		try {
			return source().locator();
		} catch (Exception unreadable) {
			// Nothing to read; finish marks the batch Failed with the reason.
			failure = unreadable.getMessage();
			ErrorLogger.log(unreadable, CONTEXT);
			return Database.getQueryLocator([SELECT Id FROM Merge_Journal__c WHERE Id = NULL WITH USER_MODE]);
		}
	}

	public void execute(Database.BatchableContext job, List<SObject> records) {
		if (failure != null) {
			return;
		}
		try {
			Migration_Kit__mdt kit = MigrationKitService.kitNamed(kitKey);
			MigrationKitExtension extension = MigrationKitService.extensionFor(kit);
			List<Map<String, Object>> rows = source().rows(records);
			List<Map<String, Object>> shaped = extension == null ? null : extension.rows(stepKey, rows);
			rows = shaped == null ? rows : shaped;
			MigrationKitService.link(
				MigrationKitService.stepNamed(kit, stepKey),
				[
					SELECT Migration_Journal__c
					FROM Import_Batch__c
					WHERE Id = :batchId
					WITH USER_MODE
				]
				.Migration_Journal__c,
				rows
			);
			ImportBatchService.stageRows(batchId, rows, nextRow);
			nextRow += rows.size();
		} catch (Exception stopped) {
			failure = stopped.getMessage();
			ErrorLogger.log(stopped, CONTEXT);
		}
	}

	public void finish(Database.BatchableContext job) {
		if (failure == null && pagesStopped(job)) {
			failure = BarnHelp.text('Migration', 'Migration_StagingPagesStopped');
		}
		if (failure == null) {
			try {
				ImportBatchService.startDryRun(batchId);
			} catch (Exception refused) {
				failure = refused.getMessage();
				ErrorLogger.log(refused, CONTEXT);
			}
		}
		if (failure != null) {
			ImportBatchService.finish(
				batchId,
				true,
				true,
				new List<String>{
					String.format(BarnHelp.text('Migration', 'Migration_StagingFailed'), new List<String>{ failure })
				},
				null,
				null
			);
		}
	}

	/** Tests set whether the platform stopped a page, as the job's error count would say. */
	@TestVisible
	private static Boolean stoppedForTest;

	/**
	 * Whether the platform stopped a page on a limit (CPU, heap, query rows). That exception cannot
	 * be caught: the page ends, the job goes on with the next, and only the job's error count tells.
	 */
	public static Boolean pagesStopped(Database.BatchableContext job) {
		return stoppedForTest ??
			(job != null &&
			[SELECT NumberOfErrors FROM AsyncApexJob WHERE Id = :job.getJobId() WITH SYSTEM_MODE].NumberOfErrors > 0);
	}

	private MigrationKitService.Source source() {
		Migration_Kit__mdt kit = MigrationKitService.kitNamed(kitKey);
		return new MigrationKitService.Source(MigrationKitService.stepNamed(kit, stepKey));
	}
}
