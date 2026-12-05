/**
 * The Rollup Queue and the one processor that works through it
 * (rollup proposal D4, Part 2 section 4, "Parent queue").
 *
 * A save writes the target records its change marked here with `add` and returns: every
 * save by default, and with Rollup Processing set to In the save, a save whose totals are too
 * many to recalculate in it or that is already running in the background. The processor, a
 * Queueable, reads the due entries, merges and sorts their identifiers, recalculates a slice
 * through `RollupEngine`, deletes the entries it finished and runs again while entries remain.
 * Records the platform refused to save come back as a new entry, tried later each time
 * and Failed after the fifth attempt. A run takes records up to a row budget estimated
 * from their entity's stored counts, less what its recalculations have already read beyond
 * those estimates, and leaves the rest for the next run. What was read is measured per entity
 * (all of an entity's records are recalculated in one call), so it protects only the entities
 * after the one that read more than estimated, never that entity's own records. A run that
 * stops on an error it cannot catch has the records it held charged by its finalizer, which
 * retries them alone and a quarter as many at a time, so only a record that stops every run
 * reaches Failed. Records whose
 * source rows are more than a Queueable may read go to `RollupLargeParentBatch` instead: those whose stored counts say so before the run, an entity's records whose
 * recalculation would have passed the run's query row ceiling (`queueRowCeiling`), and a lone
 * record that stopped its run on the query row limit.
 *
 * Recalculation recomputes, so an entry processed twice, or two processors racing, give
 * the same totals; that is what lets this class stay this small.
 *
 * DOCUMENTED EXCEPTION to user mode DML: entries are the
 * engine's own bookkeeping and are written and read in system mode, so a gift saved by someone who
 * cannot see the queue still queues its totals.
 */
@NamespaceAccessible
public without sharing class RollupQueue implements Queueable {
	@NamespaceAccessible
	public static final String STATUS_PENDING = 'Pending';
	@NamespaceAccessible
	public static final String STATUS_FAILED = 'Failed';

	/** Identifiers per entry at most. */
	public static final Integer IDS_PER_ENTRY = 200;

	/** Attempts before an entry is Failed and waits for Retry. */
	public static final Integer MAX_ATTEMPTS = 5;

	private static final String LOG_CONTEXT = 'RollupQueue';
	private static final String CLASS_NAME = 'RollupQueue';
	private static final String SEPARATOR = ',';
	private static final Integer LAST_ERROR_LENGTH = 32768;
	private static final Integer DEFINITION_IDS_LENGTH = 32768;

	/** The longest delay the platform accepts for a queued job, in minutes. */
	private static final Integer LONGEST_DELAY_MINUTES = 10;

	/** The shortest chain of queued jobs any org allows: Developer Edition, trial, scratch. */
	private static final Integer LOWEST_CHAIN_DEPTH = 5;

	/** Test seam: stands in for this job's depth in its chain; null reads the platform. */
	@TestVisible
	private static Integer stackDepthForTest;

	/** Target records one run recalculates per target entity. */
	@TestVisible
	private static Integer defaultSliceSize = 200;

	/** Entries one run reads at most. */
	@TestVisible
	private static Integer entriesPerRun = 500;

	/** A test cannot chain queued jobs, so a run only says it would have; a test may allow it. */
	@TestVisible
	private static Boolean chainInTests = false;

	/** The delay, in minutes, of the follow-on run the last run asked for, or null for none. */
	@TestVisible
	private static Integer lastChainDelay;

	/** Set once a processor is queued, or is this job, so one transaction asks for one only. */
	private static Boolean processorRequested = false;

	/** Set when this transaction queued a processor, or is one: it reads what this one commits. */
	private static Boolean processorComing = false;

	/** Set once this transaction inserts entries, which no processor reads until it commits. */
	private static Boolean insertedEntries = false;

	/** The first entry of this transaction's last insert, and the DML statements counted then. */
	private static Id lastEntryId;
	private static Integer dmlStatementsAtLastInsert = 0;
	/** Entries sent to emptyRecycleBin; a test cannot see the bin emptied before it ends. */
	@TestVisible
	private static Integer emptiedForTest = 0;

	/** What was asked for before each insert of this transaction, oldest first. */
	private static List<Asked> askedBeforeInserts = new List<Asked>();

	/** The processor state just before one insert, and the DML statements counted then. */
	private class Asked {
		final Integer dmlStatementsBefore;
		final Boolean requested;
		final Boolean coming;
		final Boolean inserted;
		final Integer readyEvents;

		Asked(Integer dmlStatementsBefore) {
			this.dmlStatementsBefore = dmlStatementsBefore;
			this.requested = processorRequested;
			this.coming = processorComing;
			this.inserted = insertedEntries;
			this.readyEvents = readyEventsPublished;
		}

		void restore() {
			processorRequested = requested;
			processorComing = coming;
			insertedEntries = inserted;
			readyEventsPublished = readyEvents;
		}
	}

	/**
	 * Test seam: stands in for the DML statements counted; null reads the platform. A test
	 * cannot make the platform retry a partial save the way production does (it does not roll
	 * a test's queued job back), so it rolls back to a savepoint and sets this to the count the
	 * platform would have put back.
	 */
	@TestVisible
	private static Integer dmlStatementsForTest;

	/** Test seam: what a fresh transaction starts with, as the Ready event's subscriber has. */
	@TestVisible
	private static void newTransactionForTest() {
		processorRequested = false;
		processorComing = false;
		insertedEntries = false;
		readyEventsPublished = 0;
		lastEntryId = null;
		dmlStatementsAtLastInsert = 0;
		askedBeforeInserts.clear();
	}

	/** Test seam: stands in for the processors queued and not yet started; null reads them. */
	@TestVisible
	private static Integer waitingForTest;

	/** Test seam: with `waitingForTest`, stands in for the processors running; null is none. */
	@TestVisible
	private static Integer runningForTest;

	/** Test seam: the run lock's wait times out, as when another run holds it too long. */
	@TestVisible
	private static Boolean busyLockForTest = false;

	/** The delay, in minutes, of the last processor this transaction queued. */
	@TestVisible
	private static Integer lastProcessorDelay;

	/** Test seam: true stands in for a transaction with no queueable job left to give. */
	@TestVisible
	private static Boolean noQueueableJobsLeftForTest;

	/** How many Rollup_Queue_Ready__e this transaction published: one at most. */
	@TestVisible
	private static Integer readyEventsPublished = 0;

	/** Test seam: true or false stands in for `System.isQueueable()`; null reads the platform. */
	@TestVisible
	private static Boolean queueableForTest;

	// ------------------------------------------------------------------------------- writers

	/**
	 * Appends entries for these target records, one per target entity and 200 identifiers, and
	 * makes sure a processor will run. Never updates an entry, so two saves never
	 * contend for one.
	 *
	 * @param idsByTarget the target records, by target entity API name
	 */
	public static void add(Map<String, Set<Id>> idsByTarget) {
		add(idsByTarget, null);
	}

	/**
	 * As above, naming the definitions to recalculate for each target entity's records, so the
	 * processor runs only those.
	 *
	 * @param idsByTarget the target records, by target entity API name
	 * @param definitionIdsByTarget the definitions, by the same names; a missing or empty set
	 *        means every active definition on the entity
	 */
	public static void add(Map<String, Set<Id>> idsByTarget, Map<String, Set<Id>> definitionIdsByTarget) {
		List<Rollup_Queue__c> entries = new List<Rollup_Queue__c>();
		for (String target : idsByTarget == null ? new Set<String>() : idsByTarget.keySet()) {
			entries.addAll(
				entriesFor(
					target,
					idsByTarget.get(target),
					0,
					null,
					definitionIdsByTarget == null ? null : definitionIdsByTarget.get(target)
				)
			);
		}
		insertEntries(entries);
	}

	/**
	 * Queues the records the platform refused to save, to be tried again later, or marks them
	 * Failed when this was their fifth attempt.
	 *
	 * @param targetObject the entity of the records
	 * @param messageById the platform's message for each record
	 * @param attemptsSoFar the attempts already made before this one
	 */
	public static void retryLater(String targetObject, Map<Id, String> messageById, Integer attemptsSoFar) {
		retryLater(targetObject, messageById, attemptsSoFar, null);
	}

	/**
	 * As above, for these definitions only; null means every active definition on the entity.
	 */
	public static void retryLater(
		String targetObject,
		Map<Id, String> messageById,
		Integer attemptsSoFar,
		Set<Id> definitionIds
	) {
		if (messageById == null || messageById.isEmpty()) {
			return;
		}
		String message = String.format(
			BarnHelp.text('Rollups', 'Core_Rollups_QueueSaveFailed'),
			new List<String>{ messageById.values()[0] }
		);
		insertEntries(
			entriesFor(
				targetObject,
				messageById.keySet(),
				(attemptsSoFar == null ? 0 : attemptsSoFar) + 1,
				message,
				definitionIds
			)
		);
	}

	private static List<Rollup_Queue__c> entriesFor(
		String targetObject,
		Set<Id> ids,
		Integer attempts,
		String lastError,
		Set<Id> definitionIds
	) {
		List<Rollup_Queue__c> entries = new List<Rollup_Queue__c>();
		if (String.isBlank(targetObject) || ids == null) {
			return entries;
		}
		List<String> sorted = new List<String>();
		for (Id recordId : ids) {
			if (recordId != null) {
				sorted.add(String.valueOf(recordId));
			}
		}
		sorted.sort();
		String definitions = joinedDefinitionIds(definitionIds);
		for (Integer start = 0; start < sorted.size(); start += IDS_PER_ENTRY) {
			List<String> chunk = new List<String>();
			for (Integer i = start; i < Math.min(start + IDS_PER_ENTRY, sorted.size()); i++) {
				chunk.add(sorted[i]);
			}
			entries.add(entry(targetObject, chunk, attempts, lastError, definitions));
		}
		return entries;
	}

	/**
	 * The definitions as an entry holds them, or null for every definition: none named, or
	 * more than the attribute holds.
	 */
	private static String joinedDefinitionIds(Set<Id> definitionIds) {
		if (definitionIds == null || definitionIds.isEmpty() || definitionIds.contains(null)) {
			return null;
		}
		List<String> sorted = new List<String>();
		for (Id definitionId : definitionIds) {
			sorted.add(String.valueOf(definitionId));
		}
		sorted.sort();
		String joined = String.join(sorted, SEPARATOR);
		return joined.length() > DEFINITION_IDS_LENGTH ? null : joined;
	}

	private static Rollup_Queue__c entry(
		String targetObject,
		List<String> ids,
		Integer attempts,
		String lastError,
		String definitionIds
	) {
		return new Rollup_Queue__c(
			Target_Object__c = targetObject,
			Record_Ids__c = String.join(ids, SEPARATOR),
			Definition_Ids__c = definitionIds,
			Record_Count__c = ids.size(),
			Attempts__c = attempts,
			Status__c = attempts >= MAX_ATTEMPTS ? STATUS_FAILED : STATUS_PENDING,
			Next_Attempt__c = attempts > 0 ? nextAttempt(attempts) : null,
			Last_Error__c = lastError == null ? null : lastError.left(LAST_ERROR_LENGTH)
		);
	}

	/** Later each time: two minutes after the first failure, then four, eight and sixteen. */
	public static Datetime nextAttempt(Integer attempts) {
		Integer power = Math.max(1, Math.min(attempts, MAX_ATTEMPTS - 1));
		Integer minutes = Math.pow(2, power).intValue();
		return Datetime.now().addMinutes(minutes);
	}

	/**
	 * Retry from the Rollup Builder's Needs attention list (slice S13): Failed entries
	 * go back to Pending with no attempts and are tried within minutes.
	 *
	 * @param entryIds the entries to retry, or null for every Failed entry
	 * @return how many entries went back in the queue
	 */
	public static Integer retry(Set<Id> entryIds) {
		List<Rollup_Queue__c> failed = entryIds == null
			? [
					SELECT Id
					FROM Rollup_Queue__c
					WHERE Status__c = :STATUS_FAILED
					WITH SYSTEM_MODE
					LIMIT 10000
			  ]
			: [
					SELECT Id
					FROM Rollup_Queue__c
					WHERE Status__c = :STATUS_FAILED AND Id IN :entryIds
					WITH SYSTEM_MODE
			  ];
		for (Rollup_Queue__c entry : failed) {
			entry.Status__c = STATUS_PENDING;
			entry.Attempts__c = 0;
			entry.Next_Attempt__c = null;
		}
		if (!failed.isEmpty()) {
			Database.update(failed, AccessLevel.SYSTEM_MODE);
		}
		// Retry also starts entries still Pending that no processor is coming for.
		processPending();
		return failed.size();
	}

	/**
	 * The nightly run's release: Pending entries held for a later attempt, a refused
	 * write's wait or a large record's hours, are due now, so none waits past the night.
	 *
	 * @return how many entries were released
	 */
	public static Integer releaseHeld() {
		Datetime now = Datetime.now();
		List<Rollup_Queue__c> held = [
			SELECT Id
			FROM Rollup_Queue__c
			WHERE Status__c = :STATUS_PENDING AND Next_Attempt__c > :now
			WITH SYSTEM_MODE
			LIMIT 10000
		];
		for (Rollup_Queue__c entry : held) {
			entry.Next_Attempt__c = null;
		}
		Database.update(held, false, AccessLevel.SYSTEM_MODE);
		return held.size();
	}

	/**
	 * Starts a processor when Pending entries wait and none is queued (ROLLUPS-7). A save that
	 * could not queue a job (its allowance used, or automation paused) leaves its entries for the
	 * next save that does; the nightly run, the end of a pause and Retry call this so they never
	 * wait for one.
	 *
	 * @return true when Pending entries were found
	 */
	public static Boolean processPending() {
		Boolean pending =
			[
				SELECT Id
				FROM Rollup_Queue__c
				WHERE Status__c = :STATUS_PENDING
				WITH SYSTEM_MODE
				LIMIT 1
			]
			.size() > 0;
		if (pending) {
			requestProcessor();
		}
		return pending;
	}

	private static void insertEntries(List<Rollup_Queue__c> entries) {
		if (entries.isEmpty()) {
			return;
		}
		forgetRolledBackAttempt();
		askedBeforeInserts.add(new Asked(dmlStatements()));
		Database.insert(entries, AccessLevel.SYSTEM_MODE);
		lastEntryId = entries[0].Id;
		dmlStatementsAtLastInsert = dmlStatements();
		insertedEntries = true;
		requestProcessor();
	}

	/**
	 * A partial save (allOrNone false, as the Bulk API, Data Loader and a partial Database
	 * delete save) whose records partly fail is rolled back and its triggers run again for the
	 * records that passed. The rollback takes this transaction's entries and the processor or
	 * Ready event it asked for, but static variables are kept: the retry would believe its
	 * processor already queued and leave its entries Pending with nothing coming for them.
	 *
	 * The platform puts governor limits back where they were before the attempt, so fewer DML
	 * statements than this transaction's last insert counted means a rollback, or a test's
	 * startTest or stopTest. The entry that insert wrote tells them apart: rolled back, it is
	 * gone, while one a processor finished is still in the Recycle Bin. One query, only when the
	 * count went down.
	 *
	 * After a rollback the state goes back to what it was before the attempt's first insert, so
	 * the retry asks again for what the rollback took and no more: a processor queued earlier in
	 * the transaction, or the processor this job is, survives the rollback and still counts. The
	 * retry reaches its first insert with the count the attempt's first insert started from, so
	 * that insert is the first one noted at or above the count now.
	 */
	private static void forgetRolledBackAttempt() {
		Integer counted = dmlStatements();
		if (lastEntryId == null || counted >= dmlStatementsAtLastInsert) {
			return;
		}
		Boolean rolledBack = [
				SELECT Id
				FROM Rollup_Queue__c
				WHERE Id = :lastEntryId
				WITH SYSTEM_MODE
				ALL ROWS
			]
			.isEmpty();
		lastEntryId = null;
		if (!rolledBack) {
			// A test's startTest or stopTest: every insert so far stands.
			askedBeforeInserts.clear();
			return;
		}
		for (Integer i = 0; i < askedBeforeInserts.size(); i++) {
			Asked before = askedBeforeInserts[i];
			if (before.dmlStatementsBefore >= counted) {
				before.restore();
				while (askedBeforeInserts.size() > i) {
					askedBeforeInserts.remove(i);
				}
				return;
			}
		}
	}

	private static Integer dmlStatements() {
		return dmlStatementsForTest == null ? Limits.getDmlStatements() : dmlStatementsForTest;
	}

	/**
	 * Queues a processor unless one already waits to start (`startProcessor`).
	 *
	 * Never from inside a Queueable. A Queueable may queue one job, and the job running
	 * may need that one job for its own next step: the sample data load and the household soft
	 * credit recompute chain themselves after saving gifts and people, and so may a subscriber's
	 * integration. Taking it stopped the sample data load with "Too many queueable jobs added to
	 * the queue: 2". There the transaction publishes one Rollup_Queue_Ready__e instead, after
	 * commit, and its subscriber starts the processor.
	 */
	private static void requestProcessor() {
		if (RollupService.isStopped()) {
			return;
		}
		if (processorRequested) {
			// Asked earlier, before these entries existed, and nothing of this transaction's
			// own is coming for them.
			if (!processorComing) {
				askAgainAfterCommit();
			}
			return;
		}
		if (inQueueable()) {
			announceReady();
			return;
		}
		if (insertedEntries) {
			startProcessorForSave();
			return;
		}
		startProcessor();
	}

	/**
	 * How long after a processor was asked for a save takes it to be still coming:
	 * the longest delay a chained processor waits, so a recent request is never taken as gone.
	 */
	@TestVisible
	private static final Integer REQUEST_FRESH_MINUTES = LONGEST_DELAY_MINUTES;

	/**
	 * `startProcessor` for a save that has just queued entries, without a query: the
	 * save knows entries are pending, and when a processor was asked for within the last
	 * `REQUEST_FRESH_MINUTES` (the run-state row `Rollups.Processor_Requested_At__c`, read through
	 * `SettingsState`, whose one query of the State rows a transaction shares) it publishes the
	 * Ready event, whose subscriber checks exactly once this commits, as when one waits. Otherwise it queues one. A processor that died, or one asked
	 * for that has finished, is still found missing: by the subscriber's exact check while the
	 * request is recent, and by the next save once it is not.
	 */
	private static void startProcessorForSave() {
		processorRequested = true;
		if (noQueueableJobsLeft() || requestedRecently()) {
			askAgainAfterCommit();
			return;
		}
		enqueueProcessor(new RollupQueue(), 0);
	}

	private static Boolean noQueueableJobsLeft() {
		return noQueueableJobsLeftForTest == true || Limits.getQueueableJobs() >= Limits.getLimitQueueableJobs();
	}

	/** Test seam: stands in for the stamp; null reads it. */
	@TestVisible
	private static Datetime requestedAtForTest;

	/**
	 * Test seam: a test reads the stored stamp only when it says so, so the stamp an earlier
	 * step of a test wrote never stands in for the waiting processors other tests set.
	 */
	@TestVisible
	private static Boolean readStampInTests = false;

	@TestVisible
	private static Boolean requestedRecently() {
		if (requestedAtForTest == null && Test.isRunningTest() && readStampInTests != true) {
			return false;
		}
		Datetime requestedAt = requestedAtForTest != null ? requestedAtForTest : SettingsState.moment(REQUESTED_KEY);
		return requestedAt != null && requestedAt > Datetime.now().addMinutes(-REQUEST_FRESH_MINUTES);
	}

	/** The run-state key of when the last processor was asked for. */
	@TestVisible
	private static final String REQUESTED_KEY = RollupService.stateKey('Processor_Requested_At__c');

	/** Queues a processor and notes when it is due, so saves can tell one is coming. */
	private static void enqueueProcessor(RollupQueue job, Integer delayMinutes) {
		if (delayMinutes > 0) {
			System.enqueueJob(job, delayMinutes);
		} else {
			System.enqueueJob(job);
		}
		processorComing = true;
		lastProcessorDelay = delayMinutes;
		noteRequested(Datetime.now().addMinutes(delayMinutes));
	}

	/**
	 * Stamps the request on its run-state row (created at install), caught, so a busy moment's
	 * lock never fails the save that asked.
	 */
	private static void noteRequested(Datetime dueAt) {
		try {
			SettingsState.put(new Map<String, Object>{ REQUESTED_KEY => dueAt });
		} catch (Exception notNoted) {
			// The stamp only saves a query later; without it the next save queues a processor.
			ErrorLogger.log(notNoted, LOG_CONTEXT);
		}
	}

	/**
	 * Publishes one Rollup_Queue_Ready__e per transaction. It is published after commit, so a
	 * job that rolls back announces nothing, and it takes no queueable job. If it cannot be
	 * published the entries wait for a later processor or the nightly run, as before.
	 */
	private static void announceReady() {
		if (readyEventsPublished > 0) {
			return;
		}
		readyEventsPublished++;
		Database.SaveResult result = EventBus.publish(new Rollup_Queue_Ready__e());
		if (!result.isSuccess()) {
			ErrorLogger.logMessage(result.getErrors()[0].getMessage(), 'RollupQueue.announceReady', 'Warning');
		}
	}

	/** Whether this transaction is a Queueable job, whose one chained job is not the engine's. */
	private static Boolean inQueueable() {
		return queueableForTest == null ? System.isQueueable() : queueableForTest;
	}

	/**
	 * Starts a processor now when entries are pending and none waits to start. For a background
	 * job that saved records the engine queued, called when the job has no next step of its own,
	 * so its totals catch up within minutes instead of waiting for the nightly run.
	 *
	 * A processor waiting to start reads every entry committed by the time it starts, but this
	 * transaction's own entries are not committed yet: the waiting one may start, find nothing
	 * and finish before they are, and then nothing ever comes for them (parallel Bulk API
	 * batches left 47 so). So a transaction that inserted entries and queues no processor
	 * publishes one Rollup_Queue_Ready__e, which is delivered after it commits; its subscriber
	 * asks again then, when a processor still waiting is sure to read them. The
	 * same covers a transaction with no queueable job left to give.
	 */
	public static void startProcessor() {
		if (processorRequested || RollupService.isStopped()) {
			return;
		}
		processorRequested = true;
		if (noQueueableJobsLeft()) {
			askAgainAfterCommit();
			return;
		}
		Integer pending = [
			SELECT COUNT()
			FROM Rollup_Queue__c
			WHERE Status__c = :STATUS_PENDING
			WITH SYSTEM_MODE
			LIMIT 1
		];
		if (pending == 0) {
			return;
		}
		ProcessorJobs jobs = processorJobs(null);
		if (jobs.waiting > 0) {
			askAgainAfterCommit();
		} else if (jobs.running > 0) {
			// One is running: the one queued here starts after it, as a successor, and takes the
			// run lock only once that one commits (perf review P-01).
			enqueueProcessor(new RollupQueue(), BUSY_DELAY_MINUTES);
		} else {
			enqueueProcessor(new RollupQueue(), 0);
		}
	}

	/** Minutes a processor queued while another runs waits before it starts (perf review P-01). */
	@TestVisible
	private static final Integer BUSY_DELAY_MINUTES = 1;

	/** The processor jobs other than one: those waiting to start, and those running. */
	private class ProcessorJobs {
		public Integer waiting = 0;
		public Integer running = 0;
	}

	/**
	 * The processor jobs waiting (Queued, Holding) and running (Processing), leaving out this one.
	 * With `waitingForTest` set the seams stand in for the whole list and nothing is read.
	 */
	private static ProcessorJobs processorJobs(Id thisJobId) {
		ProcessorJobs jobs = new ProcessorJobs();
		if (waitingForTest != null) {
			jobs.waiting = waitingForTest;
			jobs.running = runningForTest == null ? 0 : runningForTest;
			return jobs;
		}
		for (AsyncApexJob job : [
			SELECT Status
			FROM AsyncApexJob
			WHERE
				JobType = 'Queueable'
				AND ApexClass.Name = :CLASS_NAME
				AND Status IN ('Queued', 'Holding', 'Processing')
				AND Id != :thisJobId
			WITH SYSTEM_MODE
			LIMIT 200
		]) {
			if (job.Status == 'Processing') {
				jobs.running++;
			} else {
				jobs.waiting++;
			}
		}
		return jobs;
	}

	/**
	 * The Ready event for entries this transaction inserted. Only for those: the subscriber
	 * inserts none, so it never announces again while a processor waits.
	 */
	private static void askAgainAfterCommit() {
		if (insertedEntries) {
			announceReady();
		}
	}

	// ----------------------------------------------------------------------------- processor

	/** One run: a slice of the due entries, recalculated, then the next run if more are due. */
	public void execute(QueueableContext context) {
		processorRequested = true;
		processorComing = true;
		if (RollupService.isStopped()) {
			// The entries wait, also while the module is turned off;
			// the nightly run puts Both totals right after the pause.
			return;
		}
		if (!lockRuns()) {
			handOffWhileBusy(context == null ? null : context.getJobId());
			return;
		}
		// Attached once the lock is held, so a run that found another going charges nothing.
		Drain drain = new Drain();
		System.attachFinalizer(drain);

		Slice slice = take(selectDue(entriesPerRun), defaultSliceSize);
		drain.held.addAll(slice.entries);
		List<Rollup_Queue__c> large = new List<Rollup_Queue__c>();
		List<Rollup_Queue__c> deferred = new List<Rollup_Queue__c>();
		Integer budget = RollupLargeParentBatch.sliceRowBudget();
		Integer recalculationRows = 0;
		Boolean anyTaken = false;
		Integer failed = 0;
		Reasons reasons = new Reasons();
		for (String target : slice.idsByTarget.keySet()) {
			Set<Id> definitionIds = slice.definitionIdsFor(target);
			Schema.SObjectType targetType = SettingsService.typeByName(target);
			List<Rollup_Definition__c> definitions = definitionIds != null
				? RollupSelector.selectActiveByIds(definitionIds)
				: targetType == null
						? new List<Rollup_Definition__c>()
						: RollupSelector.selectActiveForTarget(String.valueOf(targetType), RollupService.everyMode());
			// Until the split below, every record is charged if the run stops.
			drain.takenIds.addAll(slice.idsByTarget.get(target));
			// A record whose source rows would stop this run goes to the batch route, and
			// records past the run's row budget wait for the next run.
			Map<Id, Integer> rowsById = RollupLargeParentBatch.estimate(
				targetType,
				definitions,
				slice.idsByTarget.get(target)
			);
			// What earlier entities' recalculations read counts as read, not as estimated: one
			// that read more than its stored counts said leaves less for this one. Only later
			// entities are protected: this entity's records are recalculated in one call below.
			budget = rowsLeft(budget, recalculationRows);
			Set<Id> ids = new Set<Id>();
			Set<Id> oversized = new Set<Id>();
			Set<Id> later = new Set<Id>();
			for (Id recordId : slice.idsByTarget.get(target)) {
				Integer rows = rowsById.get(recordId);
				if (rows >= RollupLargeParentBatch.largeParentRows()) {
					oversized.add(recordId);
				} else if (rows > budget && anyTaken) {
					later.add(recordId);
				} else {
					// The first record always runs, so a run never takes nothing.
					budget -= rows;
					anyTaken = true;
					ids.add(recordId);
				}
			}
			Integer attempts = slice.attemptsByTarget.get(target);
			large.addAll(entriesFor(target, oversized, attempts, null, definitionIds));
			deferred.addAll(entriesFor(target, later, attempts, null, definitionIds));
			drain.takenIds.removeAll(oversized);
			drain.takenIds.removeAll(later);
			Integer rowsBefore = Limits.getQueryRows();
			RollupEngine.Result result = new RollupEngine.Result();
			RollupAggregator.limitQueryRows(RollupLargeParentBatch.queueRowCeiling());
			try {
				result = RollupEngine.recalculate(ids, definitions);
			} catch (RollupAggregator.RowCeilingException tooLarge) {
				// A stale or filtered count took a record as small, and its next query
				// would have stopped the run. Nothing was written: the batch reads them in chunks.
				large.addAll(entriesFor(target, ids, attempts, null, definitionIds));
				drain.takenIds.removeAll(ids);
			} finally {
				RollupAggregator.limitQueryRows(null);
			}
			recalculationRows += Limits.getQueryRows() - rowsBefore;
			if (!result.failed.isEmpty()) {
				retryLater(target, result.failed, slice.attemptsByTarget.get(target), definitionIds);
				failed += result.failed.size();
				reasons.addAll(result.failed.values());
			}
		}
		// Partial success: an entry another run already finished is simply gone.
		Database.update(slice.remainders, false, AccessLevel.SYSTEM_MODE);
		deleteForGood(slice.finished);
		if (!deferred.isEmpty()) {
			Database.insert(deferred, AccessLevel.SYSTEM_MODE);
		}
		if (!large.isEmpty()) {
			Database.insert(large, AccessLevel.SYSTEM_MODE);
			RollupLargeParentBatch.begin(large, true);
		}
		if (failed > 0) {
			ErrorLogger.logMessage(runSummary(failed, reasons), LOG_CONTEXT, ErrorLogger.SEVERITY_WARNING);
		}
		drain.finished = true;
		chainIfMoreDue();
	}

	/**
	 * The run's Error Log summary: how many records' totals the platform refused, and its first
	 * distinct reasons, so a passing row lock reads apart from a validation rule that will refuse
	 * every try (perf review P-02). The entries holding each reason are deleted once a retry
	 * succeeds, so the summary is where the reason stays.
	 */
	@TestVisible
	private static String runSummary(Integer failed, Reasons reasons) {
		return String.format(
			BarnHelp.text('Rollups', 'Core_Rollups_QueueRunSummary'),
			new List<String>{ String.valueOf(failed), String.join(reasons.shown, ' | ') }
		);
	}

	/**
	 * The platform's first distinct refusal messages, up to `MAX_REASONS`. Two messages that
	 * differ only in the record identifiers they name (a row lock names its record) count as one.
	 */
	@TestVisible
	private class Reasons {
		public List<String> shown = new List<String>();
		private Set<String> seen = new Set<String>();

		public void addAll(List<String> messages) {
			for (String message : messages) {
				if (this.shown.size() >= MAX_REASONS) {
					return;
				}
				String text = String.isBlank(message) ? '' : message.trim();
				String same = text.replaceAll('\\b[a-zA-Z0-9]{15}(?:[a-zA-Z0-9]{3})?\\b', '').toLowerCase();
				if (String.isNotBlank(text) && this.seen.add(same)) {
					this.shown.add(text);
				}
			}
		}
	}

	/** Distinct refusal reasons a run summary names at most. */
	@TestVisible
	private static final Integer MAX_REASONS = 3;

	/**
	 * Takes the processor's run lock until this run commits: the run-state row
	 * `Rollups.Processor_Lock__c`, created at install (`RollupsPostInstall`) and here when an org
	 * lacks it, the pattern of `RollupLargeParentBatch.lockRuns`. Two processors started close
	 * together both read the same oldest entries, recalculated the same records and locked each
	 * other's rows (the sample load's refused saves, perf review P-01); with the lock the second
	 * waits for the first to commit and then reads only what is left.
	 *
	 * @return false when the wait timed out because another run holds the lock
	 */
	@TestVisible
	private static Boolean lockRuns() {
		try {
			if (busyLockForTest == true) {
				throw new QueryException('Record currently unavailable');
			}
			SettingsState.lockOrCreate(PROCESSOR_LOCK_KEY);
			return true;
		} catch (QueryException unavailable) {
			// Another run holds the row past the platform's wait: it is busy, not broken.
			return false;
		}
	}

	/** The run-state key the processor's run lock is taken on (perf review P-01). */
	@TestVisible
	private static final String PROCESSOR_LOCK_KEY = RollupService.stateKey('Processor_Lock__c');

	/**
	 * A run that could not take the lock leaves the entries to whoever comes next, and makes sure
	 * someone does. A processor waiting to start (Queued, Holding) starts after the one holding
	 * the lock and reads every entry committed by then, so nothing more is needed. Otherwise this
	 * queues one successor a minute later: the run holding the lock may already have looked for
	 * more entries before the latest saves committed, so returning quietly could leave them with
	 * no processor until the nightly run.
	 *
	 * @param thisJobId this job, left out of the job list; null in a test
	 */
	@TestVisible
	private static void handOffWhileBusy(Id thisJobId) {
		lastChainDelay = null;
		if (processorJobs(thisJobId).waiting > 0) {
			return;
		}
		lastChainDelay = BUSY_DELAY_MINUTES;
		enqueue(new RollupQueue(), BUSY_DELAY_MINUTES);
	}

	/**
	 * The run's row budget still free: what its estimates leave, or less when the recalculations
	 * it has run already read more than those estimates said.
	 *
	 * @param estimated the budget less the estimates of the records taken so far
	 * @param read the query rows the run's recalculations have read so far
	 */
	@TestVisible
	private static Integer rowsLeft(Integer estimated, Integer read) {
		return Math.min(estimated, RollupLargeParentBatch.sliceRowBudget() - read);
	}

	/** What one run takes: the identifiers by target entity, and what becomes of each entry. */
	@TestVisible
	private class Slice {
		public Map<String, Set<Id>> idsByTarget = new Map<String, Set<Id>>();
		public Map<String, Integer> attemptsByTarget = new Map<String, Integer>();
		/** Every entry the run holds, for the finalizer. */
		public List<Rollup_Queue__c> entries = new List<Rollup_Queue__c>();
		/** Entries whose identifiers are all taken: deleted when the run finishes. */
		public List<Rollup_Queue__c> finished = new List<Rollup_Queue__c>();
		/** Entries larger than the slice: rewritten with the identifiers left over. */
		public List<Rollup_Queue__c> remainders = new List<Rollup_Queue__c>();
		/** The definitions the entries taken name, by target entity. */
		public Map<String, Set<Id>> definitionIdsByTarget = new Map<String, Set<Id>>();
		/** Target entities with an entry that names none, so every definition runs. */
		public Set<String> everyDefinition = new Set<String>();

		/** The definitions to run for this target entity, or null for every one. */
		public Set<Id> definitionIdsFor(String target) {
			return this.everyDefinition.contains(target) ? null : this.definitionIdsByTarget.get(target);
		}

		public void addDefinitions(String target, Rollup_Queue__c entry) {
			List<Id> named = idsIn(entry.Definition_Ids__c);
			if (named.isEmpty()) {
				this.everyDefinition.add(target);
				return;
			}
			if (!this.definitionIdsByTarget.containsKey(target)) {
				this.definitionIdsByTarget.put(target, new Set<Id>());
			}
			this.definitionIdsByTarget.get(target).addAll(named);
		}
	}

	/**
	 * Merges entries per target entity while the merged set stays within the slice, so a load that
	 * touches one household 5,000 times is one small recalculation. An entry larger than the
	 * slice on its own gives up only its first identifiers.
	 *
	 * The first due entry decides what a run takes: only entries with the same attempts, narrowed
	 * or not. Entries charged because a run stopped while holding them merge only with each
	 * other, for one entity, and a quarter as many identifiers per attempt (50, 12, 3, then 1 of
	 * a 200 slice), so a record that stops every run holding it is narrowed down to itself and
	 * only it reaches Failed. Entries whose save the platform refused are already one
	 * record each in their own right (saves succeed record by record), so they run at the full
	 * slice like fresh ones.
	 */
	@TestVisible
	private static Slice take(List<Rollup_Queue__c> due, Integer sliceSize) {
		Slice slice = new Slice();
		String runKind;
		String retryTarget;
		for (Rollup_Queue__c entry : due) {
			Integer attempts = entry.Attempts__c == null ? 0 : entry.Attempts__c.intValue();
			Boolean narrowed = narrows(entry);
			String kind = attempts + (narrowed ? ':narrowed' : ':full');
			if (runKind == null) {
				runKind = kind;
			}
			String target = String.isBlank(entry.Target_Object__c) ? '' : entry.Target_Object__c;
			if (kind != runKind || (retryTarget != null && target != retryTarget)) {
				continue;
			}
			Integer maxIds = sliceSize;
			if (narrowed) {
				retryTarget = target;
				maxIds = retrySlice(attempts, sliceSize);
			}
			Set<Id> taken = slice.idsByTarget.containsKey(target) ? slice.idsByTarget.get(target) : new Set<Id>();
			Set<Id> merged = new Set<Id>(taken);
			merged.addAll(idsOf(entry));
			if (!taken.isEmpty() && merged.size() > maxIds) {
				continue;
			}
			takeEntry(slice, entry, maxIds);
		}
		return slice;
	}

	/**
	 * Whether a run takes this entry narrowed: it has attempts that are not a refused save. A
	 * refused save is known by the start of its reason, so anything else (a stopped run, a held
	 * large parent) narrows, the safe side.
	 */
	@TestVisible
	private static Boolean narrows(Rollup_Queue__c entry) {
		if (entry.Attempts__c == null || entry.Attempts__c <= 0) {
			return false;
		}
		String refused = BarnHelp.text('Rollups', 'Core_Rollups_QueueSaveFailed').substringBefore('{0}');
		return String.isBlank(refused) || entry.Last_Error__c == null || !entry.Last_Error__c.startsWith(refused);
	}

	/** The identifiers a retried entry gives one run: a quarter as many per attempt, at least 1. */
	@TestVisible
	private static Integer retrySlice(Integer attempts, Integer sliceSize) {
		return Math.max(1, sliceSize >> (2 * Math.min(attempts, 8)));
	}

	/** Adds an entry's identifiers to the slice, splitting off what the limit leaves over. */
	private static void takeEntry(Slice slice, Rollup_Queue__c entry, Integer sliceSize) {
		String target = String.isBlank(entry.Target_Object__c) ? '' : entry.Target_Object__c;
		Set<Id> taken = slice.idsByTarget.containsKey(target) ? slice.idsByTarget.get(target) : new Set<Id>();
		List<Id> ids = idsOf(entry);
		Set<Id> merged = new Set<Id>(taken);
		merged.addAll(ids);
		if (merged.size() > sliceSize) {
			// Only an entry taken first for its entity gets here: the merge skips the others.
			merged = new Set<Id>();
			List<String> rest = new List<String>();
			for (Id recordId : ids) {
				if (merged.size() < sliceSize) {
					merged.add(recordId);
				} else {
					rest.add(String.valueOf(recordId));
				}
			}
			slice.remainders.add(
				new Rollup_Queue__c(
					Id = entry.Id,
					Record_Ids__c = String.join(rest, SEPARATOR),
					Record_Count__c = rest.size()
				)
			);
		} else {
			slice.finished.add(entry);
		}
		slice.entries.add(entry);
		slice.idsByTarget.put(target, merged);
		slice.addDefinitions(target, entry);
		Integer attempts = entry.Attempts__c == null ? 0 : entry.Attempts__c.intValue();
		Integer highest = slice.attemptsByTarget.get(target);
		slice.attemptsByTarget.put(target, highest == null ? attempts : Math.max(highest, attempts));
	}

	/** The identifiers an entry holds; anything that is not one is dropped. */
	public static List<Id> idsOf(Rollup_Queue__c entry) {
		return idsIn(entry.Record_Ids__c);
	}

	private static List<Id> idsIn(String joined) {
		List<Id> ids = new List<Id>();
		if (String.isBlank(joined)) {
			return ids;
		}
		for (String part : joined.split(SEPARATOR)) {
			try {
				ids.add(Id.valueOf(part.trim()));
			} catch (Exception notAnId) {
				continue;
			}
		}
		return ids;
	}

	@TestVisible
	private static List<Rollup_Queue__c> selectDue(Integer maxEntries) {
		Datetime now = Datetime.now();
		return [
			SELECT Id, Target_Object__c, Record_Ids__c, Definition_Ids__c, Attempts__c, Last_Error__c
			FROM Rollup_Queue__c
			WHERE Status__c = :STATUS_PENDING AND (Next_Attempt__c = NULL OR Next_Attempt__c <= :now)
			WITH SYSTEM_MODE
			ORDER BY CreatedDate, Id
			LIMIT :maxEntries
		];
	}

	/**
	 * Runs again while Pending entries remain: now when one is due, or when the earliest one
	 * becomes due, up to the platform's ten minute limit on a delay.
	 */
	private static void chainIfMoreDue() {
		List<Rollup_Queue__c> next = [
			SELECT Next_Attempt__c
			FROM Rollup_Queue__c
			WHERE Status__c = :STATUS_PENDING
			WITH SYSTEM_MODE
			ORDER BY Next_Attempt__c ASC NULLS FIRST
			LIMIT 1
		];
		if (next.isEmpty()) {
			lastChainDelay = null;
			return;
		}
		Integer delay = 0;
		if (next[0].Next_Attempt__c != null) {
			Long millis = next[0].Next_Attempt__c.getTime() - Datetime.now().getTime();
			Integer minutes = Math.ceil(millis / 60000.0).intValue();
			delay = Math.min(LONGEST_DELAY_MINUTES, Math.max(0, minutes));
		}
		lastChainDelay = delay;
		enqueue(new RollupQueue(), delay);
	}

	private static void enqueue(RollupQueue job, Integer delayMinutes) {
		if (atChainDepthLimit()) {
			// The platform would refuse the next link, the refusal kills this run, and the
			// entries would stay Pending with nothing to process them. The Ready event starts a
			// fresh chain after this run commits instead. Not logged: on a
			// busy org it happens every few runs and needs nothing doing.
			announceReady();
			return;
		}
		if (Test.isRunningTest() && chainInTests != true) {
			return;
		}
		if (Limits.getQueueableJobs() >= Limits.getLimitQueueableJobs()) {
			return;
		}
		enqueueProcessor(job, delayMinutes == null ? 0 : delayMinutes);
	}

	/**
	 * Whether this job is as deep in its chain as the platform lets a chain go, so the job it
	 * queued would be refused. A chain given no depth of its own is held to the lowest depth the
	 * platform sets on any org (five, in Developer Edition, trial and scratch orgs), so the same
	 * code stays safe everywhere at the cost of one Ready event per five runs.
	 */
	private static Boolean atChainDepthLimit() {
		// The platform throws when asked for the depth outside a queueable (a run started by hand).
		Integer depth = stackDepthForTest != null
			? stackDepthForTest
			: (System.isQueueable() ? AsyncInfo.getCurrentQueueableStackDepth() : null);
		if (depth == null) {
			return false;
		}
		Integer limitDepth = AsyncInfo.hasMaxStackDepth()
			? AsyncInfo.getMaximumQueueableStackDepth()
			: LOWEST_CHAIN_DEPTH;
		return depth >= limitDepth;
	}

	/**
	 * What happens when a run dies of something it could not catch, such as a governor limit.
	 * Only the records the run was recalculating are charged: they move to a new
	 * entry with one more attempt and the reason, Failed after the fifth, and the rest of each
	 * entry it held stays as it was. Retried entries merge only with the same attempts, a
	 * quarter as large each attempt (`take`), so a record that stops every run narrows down to itself and only it
	 * reaches Failed. A run of one record that stopped on the query row limit hands that record to
	 * `RollupLargeParentBatch` instead, which reads its source rows in chunks however many there
	 * are.
	 *
	 * The queue carries on in a fresh processor started by the Ready event, never by a job this
	 * finalizer queues: the platform stops re-queuing from finalizers after five failed jobs in a
	 * row and refuses a link past the chain depth limit, and on the tier 1 scale test that left
	 * 826 entries Pending with nothing to process them.
	 *
	 * Without sharing, as the queue itself: it charges entries another user's save queued.
	 */
	public without sharing class Drain implements System.Finalizer {
		public List<Rollup_Queue__c> held = new List<Rollup_Queue__c>();
		/** The records the run was recalculating when it stopped. */
		public Set<Id> takenIds = new Set<Id>();
		public Boolean finished = false;

		public void execute(System.FinalizerContext context) {
			if (this.finished || this.held.isEmpty() || context.getResult() == System.ParentJobResult.SUCCESS) {
				return;
			}
			Exception thrown = context.getException();
			if (thrown != null) {
				ErrorLogger.log(thrown, LOG_CONTEXT);
			}
			stopped(this.held, this.takenIds, thrown == null ? '' : thrown.getMessage());
		}
	}

	/** The message the platform gives when a transaction reads more rows than it may. */
	private static final String ROW_LIMIT = 'Too many query rows';

	/**
	 * The entries of a run that stopped: the records it was recalculating charged (or, a lone
	 * record over the row limit, handed to the large parent batch), the rest left as they were,
	 * and a fresh processor announced.
	 *
	 * @param held the entries the run held, as they were before it
	 * @param takenIds the records it was recalculating; empty charges every record held
	 * @param reason why it stopped
	 */
	@TestVisible
	private static void stopped(List<Rollup_Queue__c> held, Set<Id> takenIds, String reason) {
		String message = String.format(
				BarnHelp.text('Rollups', 'Core_Rollups_QueueRunStopped'),
				new List<String>{ reason }
			)
			.left(LAST_ERROR_LENGTH);
		Set<Id> charging = new Set<Id>(takenIds);
		if (charging.isEmpty()) {
			for (Rollup_Queue__c entry : held) {
				charging.addAll(idsOf(entry));
			}
		}
		Boolean toBatch = charging.size() == 1 && reason.contains(ROW_LIMIT);
		List<Rollup_Queue__c> rest = new List<Rollup_Queue__c>();
		List<Rollup_Queue__c> emptied = new List<Rollup_Queue__c>();
		List<Rollup_Queue__c> charged = new List<Rollup_Queue__c>();
		for (Rollup_Queue__c entry : held) {
			Set<Id> hit = new Set<Id>();
			List<String> left = new List<String>();
			for (Id recordId : idsOf(entry)) {
				if (charging.contains(recordId)) {
					hit.add(recordId);
				} else {
					left.add(String.valueOf(recordId));
				}
			}
			if (hit.isEmpty()) {
				continue;
			}
			if (left.isEmpty()) {
				emptied.add(new Rollup_Queue__c(Id = entry.Id));
			} else {
				rest.add(
					new Rollup_Queue__c(
						Id = entry.Id,
						Record_Ids__c = String.join(left, SEPARATOR),
						Record_Count__c = left.size()
					)
				);
			}
			Integer attempts = entry.Attempts__c == null ? 0 : entry.Attempts__c.intValue();
			List<Id> named = definitionIdsOf(entry);
			charged.addAll(
				entriesFor(
					entry.Target_Object__c,
					hit,
					attempts + 1,
					message,
					named.isEmpty() ? null : new Set<Id>(named)
				)
			);
		}
		Database.update(rest, false, AccessLevel.SYSTEM_MODE);
		deleteForGood(emptied);
		Database.insert(charged, false, AccessLevel.SYSTEM_MODE);
		if (toBatch) {
			// Already charged above: the batch only holds it.
			RollupLargeParentBatch.begin(charged, false);
		}
		announceReady();
	}

	/**
	 * Deletes entries and empties them from the Recycle Bin, where every processed entry would
	 * otherwise wait fifteen days. Partial success, as before: an entry another run finished is
	 * simply gone. This transaction's last insert stays in the bin, as `forgetRolledBackAttempt`
	 * looks for it there to tell a test's stopTest from a rollback.
	 */
	private static void deleteForGood(List<Rollup_Queue__c> entries) {
		List<Id> gone = new List<Id>();
		for (Database.DeleteResult result : Database.delete(entries, false, AccessLevel.SYSTEM_MODE)) {
			if (result.isSuccess() && result.getId() != lastEntryId) {
				gone.add(result.getId());
			}
		}
		if (gone.isEmpty()) {
			return;
		}
		try {
			Database.emptyRecycleBin(gone);
			emptiedForTest += gone.size();
		} catch (DmlException notEmptied) {
			// The entries are deleted; left in the bin they only wait out the fifteen days.
			ErrorLogger.log(notEmptied, LOG_CONTEXT);
		}
	}

	/** The definitions an entry names; none means every active definition on its entity. */
	public static List<Id> definitionIdsOf(Rollup_Queue__c entry) {
		return idsIn(entry.Definition_Ids__c);
	}

	/**
	 * One more attempt on each entry, with why it stopped, and Failed after the fifth.
	 *
	 * @return the entries as charged
	 */
	public static List<Rollup_Queue__c> charge(List<Rollup_Queue__c> entries, String reason) {
		String message = String.format(
				BarnHelp.text('Rollups', 'Core_Rollups_QueueRunStopped'),
				new List<String>{ reason }
			)
			.left(LAST_ERROR_LENGTH);
		List<Rollup_Queue__c> charged = new List<Rollup_Queue__c>();
		for (Rollup_Queue__c entry : entries) {
			Integer attempts = (entry.Attempts__c == null ? 0 : entry.Attempts__c.intValue()) + 1;
			charged.add(
				new Rollup_Queue__c(
					Id = entry.Id,
					Attempts__c = attempts,
					Status__c = attempts >= MAX_ATTEMPTS ? STATUS_FAILED : STATUS_PENDING,
					Next_Attempt__c = nextAttempt(attempts),
					Last_Error__c = message
				)
			);
		}
		Database.update(charged, false, AccessLevel.SYSTEM_MODE);
		return charged;
	}
}
