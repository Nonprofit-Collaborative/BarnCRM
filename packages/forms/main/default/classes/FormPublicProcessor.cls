/**
 * Processes public submissions. Scheduled from Health Check by an administrator, it runs as that
 * administrator, so Core's matchers find people in user mode exactly as for a staff submission;
 * the guest who sent the answers never reads a record.
 *
 * Four scheduled jobs, at :05, :20, :35 and :50 (a cron expression takes one minute value),
 * offset from Payments (:10, :25, :40, :55) and the hourly Core jobs (:00, :15) so they do not
 * all start in the same second (perf review P-07). Each enqueues `Run` when anything is waiting,
 * which processes a few submissions per transaction and enqueues itself again while more wait (a
 * Queueable may not also be Schedulable).
 */
public with sharing class FormPublicProcessor implements Schedulable {
	public static final String JOB_NAME = 'BarnCRM Forms Public Processing';
	@TestVisible
	private static final List<Integer> MINUTES = new List<Integer>{ 5, 20, 35, 50 };
	/** The minutes the jobs were scheduled at before P-07: a full set still counts as scheduled. */
	@TestVisible
	private static final List<Integer> EARLIER_MINUTES = new List<Integer>{ 0, 15, 30, 45 };
	/** Submissions per transaction: each may run several matcher queries and writes. */
	@TestVisible
	private static final Integer PER_RUN = 5;
	private static final String CONTEXT = 'FormPublicProcessor';

	/** The name of the job at one minute past the hour. */
	public static String jobName(Integer minute) {
		return JOB_NAME + ' :' + String.valueOf(minute).leftPad(2, '0');
	}

	/**
	 * Schedules the four jobs as the running user; those already scheduled are kept. Jobs at the
	 * earlier minutes are stopped first, so the submissions are never processed twice an interval.
	 */
	public static void schedule() {
		for (Integer minute : EARLIER_MINUTES) {
			ScheduledJobSelector.stopNamed(jobName(minute));
		}
		for (Integer minute : MINUTES) {
			ScheduledJobSelector.ensure(jobName(minute), '0 ' + minute + ' * * * ?', new FormPublicProcessor());
		}
	}

	/** True when every one of the four jobs is scheduled, at these minutes or the earlier ones. */
	public static Boolean isScheduled() {
		return allScheduled(MINUTES) || allScheduled(EARLIER_MINUTES);
	}

	private static Boolean allScheduled(List<Integer> minutes) {
		for (Integer minute : minutes) {
			if (!ScheduledJobSelector.isScheduled(jobName(minute))) {
				return false;
			}
		}
		return true;
	}

	/** Tests set it to act as if a chain from an earlier quarter were still going. */
	@TestVisible
	private static Boolean goingForTest = false;

	public void execute(SchedulableContext context) {
		deleteExpiredDrafts();
		// A second chain would take the same Received submissions before the first marks them,
		// and process them twice: the chain that is going carries on instead.
		if (!waiting(1).isEmpty() && !going()) {
			System.enqueueJob(new Run());
		}
	}

	/** Whether a `Run` (reported as this class) still waits or runs. */
	private static Boolean going() {
		return goingForTest ||
			[
				SELECT COUNT()
				FROM AsyncApexJob
				WHERE
					JobType = 'Queueable'
					AND ApexClass.Name = 'FormPublicProcessor'
					AND Status IN ('Queued', 'Preparing', 'Processing', 'Holding')
				WITH SYSTEM_MODE
			] > 0;
	}

	/** Deletes answers saved for later whose emailed link has expired. */
	public static void deleteExpiredDrafts() {
		try {
			delete as user [
				SELECT Id
				FROM Form_Draft__c
				WHERE Expires__c < :Datetime.now()
				WITH USER_MODE
				LIMIT 200
			];
		} catch (Exception e) {
			ErrorLogger.log(e, CONTEXT + '.deleteExpiredDrafts');
		}
	}

	/** Processes up to PER_RUN waiting submissions, then enqueues itself while more wait. */
	public with sharing class Run implements Queueable {
		public void execute(QueueableContext job) {
			List<Form_Submission__c> batch = waiting(PER_RUN + 1);
			Integer done = 0;
			for (Form_Submission__c submission : batch) {
				if (done == PER_RUN) {
					break;
				}
				done++;
				try {
					FormSubmitService.processReceived(submission.Id);
				} catch (Exception e) {
					// Marked Failed so it is not taken up again; staff can Process Again.
					ErrorLogger.log(e, CONTEXT + '.execute', submission.Id);
					markFailed(submission.Id, e);
				}
			}
			// A processed submission may have used the one chained slot (Events starts a checkout
			// job); the next scheduled run picks up the rest rather than failing this one.
			if (batch.size() > PER_RUN && canChain() && !Test.isRunningTest()) {
				System.enqueueJob(new Run());
			}
		}
	}

	/** True while this transaction may still enqueue another job. */
	@TestVisible
	private static Boolean canChain() {
		return Limits.getQueueableJobs() < Limits.getLimitQueueableJobs();
	}

	@TestVisible
	private static void markFailed(Id submissionId, Exception e) {
		try {
			update as user new Form_Submission__c(
				Id = submissionId,
				Status__c = FormSubmitService.FAILED,
				Message__c = BarnHelp.text('Forms', 'Forms_Submit_Failed', new List<Object>{ e.getMessage() })
					.abbreviate(255)
			);
		} catch (Exception again) {
			ErrorLogger.log(again, CONTEXT + '.markFailed', submissionId);
		}
	}

	/**
	 * The oldest received public submissions, up to the count. Read by Queue Key, whose index
	 * holds only the waiting ones, so the read does not grow with every submission kept.
	 */
	public static List<Form_Submission__c> waiting(Integer count) {
		return [
			SELECT Id
			FROM Form_Submission__c
			WHERE Queue_Key__c = :FormIntakeService.RECEIVED AND Status__c = :FormIntakeService.RECEIVED
			WITH USER_MODE
			ORDER BY CreatedDate ASC, Id ASC
			LIMIT :count
		];
	}
}
