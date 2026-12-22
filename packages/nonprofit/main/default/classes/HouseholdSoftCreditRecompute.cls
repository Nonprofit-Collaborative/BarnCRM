/**
 * The asynchronous half of It brings the automatic household soft credits on a
 * household's gifts back into line after its membership changed.
 *
 * Queueable rather than inline, because a household's giving history has no bound and moving one
 * person between households must not fail on the size of it. A job takes households a slice at a
 * time, and chains the rest once it has used half of any limit a recompute spends, so that a
 * change touching any number of households, a data load included, recomputes every one of them
 * without blowing its limits. A slice whose households have more gifts between them than one
 * recompute reads, or that fails, is taken again one household at a time, so that a failure
 * names the household it happened on.
 *
 * A job that cannot be queued at all (an org already at its chaining limit, a trigger context
 * that forbids it) is reported to the Error Log rather than swallowed: recognition that quietly
 * stopped being maintained is the failure mode this rule exists to prevent.
 */
public with sharing class HouseholdSoftCreditRecompute implements Queueable {
	private static final String CONTEXT = 'Household soft credit recompute';

	/**
	 * How many households one recompute call takes together. Small households, the usual case,
	 * share one gift query and one set of credit writes; the gift cap in
	 * `SoftCreditService.recomputeForHouseholds` keeps a slice no dearer than one large household.
	 */
	@TestVisible
	private static final Integer HOUSEHOLDS_PER_SLICE = 20;

	private final List<Id> pending;

	/** How many households at the front of `pending` are to be taken one at a time. */
	private final Integer oneAtATime;

	private HouseholdSoftCreditRecompute(List<Id> pending, Integer oneAtATime) {
		this.pending = pending;
		this.oneAtATime = oneAtATime;
	}

	/**
	 * Queues the recompute for these households. Does nothing when the org has turned automatic
	 * household credits off and there is therefore nothing to keep in line, and nothing in a
	 * context that cannot queue work, which is what a test doing its own DML inside
	 * `Test.startTest` looks like. Nor inside a run that merges many people, where the one job a
	 * batch may queue is taken: the end of the run asks for all its households at once
	 * (`GivingPersonMergeExtension`).
	 */
	public static void enqueue(Set<Id> householdIds) {
		if (householdIds == null || householdIds.isEmpty() || PersonMergeRun.isUnderWay()) {
			return;
		}
		// A household with no gifts has no credits to put right, and its next gift credits its
		// members when it is saved. Leaving those out keeps the job's slot free: loading people
		// into new households (the sample data load is a chain of jobs) queued a recompute that
		// had nothing to do and took the one job the load needed for its next step.
		List<Id> pending = new List<Id>(GiftLookupSelector.selectHouseholdsWithGifts(householdIds));
		if (pending.isEmpty()) {
			return;
		}
		if (System.isFuture() || Limits.getQueueableJobs() >= Limits.getLimitQueueableJobs()) {
			// No async slot to take. A gift's credits are corrected the next time its amount,
			// donor or status changes.
			ErrorLogger.logMessage(
				BarnHelp.text('Giving', 'Giving_SoftCredits_RecomputeDeferred', new List<Object>{ pending.size() }),
				CONTEXT,
				'Warning'
			);
			return;
		}
		System.enqueueJob(new HouseholdSoftCreditRecompute(pending, 0));
	}

	public void execute(QueueableContext jobContext) {
		if (pending == null || pending.isEmpty()) {
			return;
		}
		// The recompute failure below is already caught and logged, but the chained
		// System.enqueueJob call after it is not: if that call itself throws (the org's
		// queueable limit moving under it, for example), the failure would otherwise reach
		// no one but the platform's own failure email. The finalizer is the net under that
		// one path.
		System.attachFinalizer(new RecomputeFinalizer(CONTEXT));
		Integer next = 0;
		Integer single = oneAtATime == null ? 0 : oneAtATime;
		do {
			Integer size = single > 0 ? 1 : Math.min(HOUSEHOLDS_PER_SLICE, pending.size() - next);
			List<Id> slice = new List<Id>();
			for (Integer index = next; index < next + size; index++) {
				slice.add(pending[index]);
			}
			if (recomputed(slice)) {
				next += size;
				single = Math.max(0, single - size);
			} else {
				// Taken again from the same place, one household at a time.
				single = slice.size();
			}
		} while (next < pending.size() && underHalf());
		List<Id> remaining = new List<Id>();
		for (Integer index = next; index < pending.size(); index++) {
			remaining.add(pending[index]);
		}
		if (
			!remaining.isEmpty() &&
			!Test.isRunningTest() &&
			Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()
		) {
			System.enqueueJob(new HouseholdSoftCreditRecompute(remaining, single));
		} else if (remaining.isEmpty()) {
			// The chain has ended. The rollup engine queued the soft credit totals without
			// taking this job's one chained job, so they are calculated now.
			RollupService.startQueuedRecalculation();
		}
	}

	/**
	 * Recomputes one slice. False, with nothing left changed, when the slice is to be taken again
	 * one household at a time: its households have too many gifts between them, or the recompute
	 * failed. One household is always done here: its failure is logged against it.
	 */
	private static Boolean recomputed(List<Id> slice) {
		System.Savepoint beforeSlice = Database.setSavepoint();
		try {
			return SoftCreditService.recomputeForHouseholds(new Set<Id>(slice));
		} catch (Exception failure) {
			Database.rollback(beforeSlice);
			if (slice.size() > 1) {
				return false;
			}
			ErrorLogger.log(failure, CONTEXT, slice[0]);
			return true;
		}
	}

	/** True while the job has used under half of each limit a recompute spends. */
	private static Boolean underHalf() {
		return Limits.getQueries() * 2 < Limits.getLimitQueries() &&
			Limits.getQueryRows() * 2 < Limits.getLimitQueryRows() &&
			Limits.getDmlStatements() * 2 < Limits.getLimitDmlStatements() &&
			Limits.getDmlRows() * 2 < Limits.getLimitDmlRows() &&
			Limits.getCpuTime() * 2 < Limits.getLimitCpuTime();
	}

	/**
	 * Catches whatever escapes execute() uncaught, which today can only be the chained
	 * System.enqueueJob call, and logs it through ErrorLogger. Does nothing else and never
	 * throws, matching the pattern every other Error Log writer in this package follows.
	 */
	private with sharing class RecomputeFinalizer implements System.Finalizer {
		private final String context;

		private RecomputeFinalizer(String context) {
			this.context = context;
		}

		public void execute(System.FinalizerContext ctx) {
			if (ctx.getResult() == ParentJobResult.UNHANDLED_EXCEPTION) {
				ErrorLogger.log(ctx.getException(), context);
			}
		}
	}
}
