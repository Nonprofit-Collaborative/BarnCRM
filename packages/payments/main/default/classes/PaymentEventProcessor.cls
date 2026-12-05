/**
 * Processes received processor events. Scheduled from Health Check by an administrator, it runs as them, in user mode; their
 * Payments Admin permission set gives the principal access its Named Credential callouts need.
 *
 * Four scheduled jobs, at :10, :25, :40 and :55, offset from Forms (:05, :20, :35, :50) and the
 * hourly Core jobs (:00, :15) so they do not all start in the same second (perf review P-07).
 * Each enqueues `Abandon`, which cancels abandoned
 * checkouts, and `Run` when events wait. `Run` reads up to PER_RUN events with every callout first
 * (fetching each Stripe event back from Stripe; PayPal verification and capture), then writes them
 * all, since Salesforce allows no callout after a write; it enqueues itself again while more wait.
 */
public with sharing class PaymentEventProcessor implements Schedulable {
	public static final String JOB_NAME = 'BarnCRM Payments Processing';
	/** The status of an event waiting to be processed, and its Queue Key while it waits. */
	public static final String RECEIVED = 'Received';
	@TestVisible
	private static final List<Integer> MINUTES = new List<Integer>{ 10, 25, 40, 55 };
	/** The minutes the jobs were scheduled at before P-07: a full set still counts as scheduled. */
	@TestVisible
	private static final List<Integer> EARLIER_MINUTES = new List<Integer>{ 0, 15, 30, 45 };
	/** Events per transaction: a PayPal event takes up to three callouts, plus one sign-in. */
	@TestVisible
	private static final Integer PER_RUN = 20;
	/** Abandoned checkouts cancelled per transaction. */
	@TestVisible
	private static final Integer ABANDON_PER_RUN = 50;
	/** Reading stops after this long, leaving room for one more event's three 20-second callouts. */
	@TestVisible
	private static Long calloutBudgetMs = 60000;
	private static final String CONTEXT = 'PaymentEventProcessor';

	public static String jobName(Integer minute) {
		return JOB_NAME + ' :' + String.valueOf(minute).leftPad(2, '0');
	}

	/**
	 * Schedules the four jobs as the running user; those already scheduled are kept. Jobs at the
	 * earlier minutes are stopped first, so events are never processed twice an interval.
	 */
	public static void schedule() {
		for (Integer minute : EARLIER_MINUTES) {
			ScheduledJobSelector.stopNamed(jobName(minute));
		}
		for (Integer minute : MINUTES) {
			ScheduledJobSelector.ensure(jobName(minute), '0 ' + minute + ' * * * ?', new PaymentEventProcessor());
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
		// A second chain would read the same Received events (or abandoned checkouts) before the
		// first marks them, and apply them twice: the chain that is going carries on instead.
		if (going()) {
			return;
		}
		System.enqueueJob(new Abandon());
		if (!waiting(1).isEmpty()) {
			System.enqueueJob(new Run());
		}
	}

	/** Whether a `Run` or `Abandon` (reported as this class) still waits or runs. */
	private static Boolean going() {
		return goingForTest ||
			[
				SELECT COUNT()
				FROM AsyncApexJob
				WHERE
					JobType = 'Queueable'
					AND ApexClass.Name = 'PaymentEventProcessor'
					AND Status NOT IN ('Completed', 'Aborted', 'Failed')
				WITH SYSTEM_MODE
			] > 0;
	}

	/**
	 * Cancels up to ABANDON_PER_RUN abandoned checkouts in a transaction of its own, so
	 * their listeners never share limits with event processing; enqueues itself while more wait.
	 */
	public with sharing class Abandon implements Queueable {
		public void execute(QueueableContext job) {
			Integer cancelled = 0;
			try {
				cancelled = PaymentService.cancelAbandoned(ABANDON_PER_RUN);
			} catch (Exception e) {
				ErrorLogger.log(e, CONTEXT + '.cancelAbandoned');
			}
			if (cancelled == ABANDON_PER_RUN && !Test.isRunningTest()) {
				System.enqueueJob(new Abandon());
			}
		}
	}

	/**
	 * Reads and applies up to PER_RUN events, then enqueues itself while more wait. Reading stops
	 * once the callout-time budget is spent (a PayPal event can take three 20-second callouts and
	 * a transaction allows 120 seconds of them), leaving the rest Received. An event whose
	 * callout failed in transport stays Received too, and is read again by the next run. Each
	 * processor's oldest events are read (Stripe's first), and a processor whose reads fail in
	 * transport twice is left for the next run, so an outage at one never holds up the other's.
	 */
	public with sharing class Run implements Queueable, Database.AllowsCallouts {
		public void execute(QueueableContext job) {
			List<Payment_Event__c> batch = waiting(PER_RUN + 1, PaymentService.PAYPAL);
			batch.addAll(waiting(PER_RUN + 1, PaymentService.STRIPE));
			List<PaymentService.Outcome> outcomes = new List<PaymentService.Outcome>();
			// Logged after the last callout: the Error Log's direct-insert fallback is DML, and DML
			// before a callout in the same transaction is refused.
			Map<Id, Exception> readFailures = new Map<Id, Exception>();
			// The processor of each read that failed in transport: twice, and its events wait.
			String down = '';
			Long started = System.currentTimeMillis();
			Boolean more = false;
			Integer reads = 0;
			for (Payment_Event__c event : batch) {
				if (down.countMatches(event.Processor__c) > 1) {
					continue;
				}
				if (
					reads == PER_RUN ||
					(reads++ > 0 &&
					(System.currentTimeMillis() - started > calloutBudgetMs ||
					Limits.getCallouts() + 4 > Limits.getLimitCallouts()))
				) {
					more = true;
					break;
				}
				try {
					outcomes.add(
						event.Processor__c == PaymentService.PAYPAL
							? PaymentPayPal.read(event)
							: PaymentStripe.read(event)
					);
				} catch (CalloutException e) {
					readFailures.put(event.Id, e);
					down += event.Processor__c;
				} catch (Exception e) {
					readFailures.put(event.Id, e);
					outcomes.add(
						new PaymentService.Outcome(event)
							.nothing(
								'Failed',
								BarnHelp.text('Payments', 'Payments_Event_Failed', new List<Object>{ e.getMessage() })
							)
					);
				}
			}
			for (Id eventId : readFailures.keySet()) {
				ErrorLogger.log(readFailures.get(eventId), CONTEXT + '.read', eventId);
			}
			if (outcomes.isEmpty()) {
				// Every read failed in transport: the next scheduled run tries again.
				return;
			}
			try {
				PaymentService.apply(outcomes);
			} catch (Exception e) {
				ErrorLogger.log(e, CONTEXT + '.apply');
				markFailed(outcomes, e);
			}
			if (more && !Test.isRunningTest()) {
				System.enqueueJob(new Run());
			}
		}
	}

	/** Marks the run's read events Failed so they are not taken up again and again. */
	private static void markFailed(List<PaymentService.Outcome> outcomes, Exception e) {
		List<Payment_Event__c> failed = new List<Payment_Event__c>();
		for (PaymentService.Outcome outcome : outcomes) {
			failed.add(
				new Payment_Event__c(
					Id = outcome.event.Id,
					Status__c = 'Failed',
					Message__c = BarnHelp.text('Payments', 'Payments_Event_Failed', new List<Object>{ e.getMessage() })
						.abbreviate(255)
				)
			);
		}
		Database.update(failed, false, AccessLevel.USER_MODE);
	}

	/** The oldest received events, up to the count. */
	public static List<Payment_Event__c> waiting(Integer count) {
		return waiting(count, null);
	}

	/**
	 * The oldest received events of every processor but the other one, up to the count. Read by
	 * Queue Key, whose index holds only the waiting ones, so the read does not grow with every
	 * event kept.
	 */
	private static List<Payment_Event__c> waiting(Integer count, String other) {
		return [
			SELECT Id, Processor__c, Event_Key__c, Event_Type__c, Payload__c, Headers__c
			FROM Payment_Event__c
			WHERE Queue_Key__c = :RECEIVED AND Status__c = :RECEIVED AND Processor__c != :other
			WITH USER_MODE
			ORDER BY CreatedDate ASC, Id ASC
			LIMIT :count
		];
	}
}
