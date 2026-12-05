/**
 * Starting a generation run and keeping its record honest while it goes.
 *
 * A run record exists because a year end run over tens of thousands of donors takes long enough
 * that "did it finish" is a real question, and because a chunk that failed has to be visible
 * somewhere other than a log nobody opens. The record is a Run Log row (`Merge_Journal__c`) of
 * Kind Receipt Run: Processed counts donors, Produced counts receipts issued, and Run Id holds the
 * platform job.
 */
public with sharing class ReceiptRunService {
	/** The Run Log kind every receipt run row carries; every query of a run names it. */
	public static final String KIND = 'Receipt Run';
	public static final String STATUS_QUEUED = 'Queued';
	public static final String STATUS_RUNNING = 'Running';
	public static final String STATUS_COMPLETED = 'Completed';
	public static final String STATUS_COMPLETED_WITH_ERRORS = 'Completed with errors';
	public static final String STATUS_FAILED = 'Failed';

	public class ReceiptRunException extends Exception {
	}

	/**
	 * Starts a consolidated statement run for one year and returns its record.
	 *
	 * The run record is written before the batch is queued, so a run that fails to queue at all
	 * still leaves something behind saying it was asked for.
	 */
	public static Merge_Journal__c startStatementRun(Integer statementYear) {
		if (!ReceiptService.canIssueReceipts()) {
			throw new ReceiptRunException(BarnHelp.text('Giving', 'Giving_Receipt_NoPermission'));
		}
		Integer year = statementYear == null ? defaultStatementYear() : statementYear;

		Merge_Journal__c run = new Merge_Journal__c(
			Kind__c = KIND,
			Receipt_Type__c = ReceiptNumberSequence.TYPE_STATEMENT,
			Statement_Year__c = year,
			Status__c = STATUS_QUEUED,
			Processed__c = 0,
			Produced__c = 0,
			Errors__c = 0
		);
		ReceiptWriter.insertRun(run);

		try {
			Id jobId = AsyncStarter.batch(
				new ReceiptStatementBatch(year, run.Id),
				ReceiptStatementBatch.SCOPE,
				'ReceiptRunService'
			);
			run.Run_Id__c = jobId;
			run.Status__c = STATUS_RUNNING;
			run.Started__c = System.now();
		} catch (Exception queueFailure) {
			run.Status__c = STATUS_FAILED;
			run.Finished__c = System.now();
			ErrorLogger.log(queueFailure, 'ReceiptRunService.startStatementRun', run.Id);
		}
		ReceiptWriter.updateRun(run);
		return run;
	}

	/**
	 * The year an administrator most likely means: the one they set in settings, and last year if
	 * they have not, because a statement run happens in January for the year that just ended.
	 */
	public static Integer defaultStatementYear() {
		// 0, the shipped default, means the year that just ended.
		Integer configured = ModuleSettings.integerValue('Giving_Receipt_Statement_Year');
		return configured == null || configured < 2000 ? Date.today().year() - 1 : configured;
	}

	/** Counts written as the run goes, so a run that is still going shows real progress. */
	public static void recordProgress(Id runId, Integer donorsProcessed, Integer receiptsIssued, Integer errors) {
		ReceiptWriter.updateRun(
			new Merge_Journal__c(
				Id = runId,
				Processed__c = donorsProcessed,
				Produced__c = receiptsIssued,
				Errors__c = errors
			)
		);
	}

	/**
	 * Closes a run. A run with any failed chunk ends Completed with errors, never Completed: the
	 * distinction is the whole reason the count is kept.
	 */
	public static void finish(Id runId, Integer donorsProcessed, Integer receiptsIssued, Integer errors) {
		ReceiptWriter.updateRun(
			new Merge_Journal__c(
				Id = runId,
				Processed__c = donorsProcessed,
				Produced__c = receiptsIssued,
				Errors__c = errors,
				Status__c = errors > 0 ? STATUS_COMPLETED_WITH_ERRORS : STATUS_COMPLETED,
				Finished__c = System.now()
			)
		);
	}
}
