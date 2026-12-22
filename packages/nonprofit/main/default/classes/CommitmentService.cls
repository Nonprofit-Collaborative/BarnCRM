/**
 * The business rules of commitments: building a schedule, generating and regenerating
 * installments, applying gifts to them, marking them overdue, and moving a commitment
 * between statuses.
 *
 * Paid To Date on the commitment and Paid Amount on the installment are rollup targets
 * written by the Core engine. This service never writes them. It reads the gifts itself
 * so that an installment's status is right in the same transaction as the gift, which is
 * what staff see immediately after saving.
 */
public with sharing class CommitmentService {
	@TestVisible
	private static final String TYPE_PLEDGE = 'Pledge';
	@TestVisible
	private static final String TYPE_RECURRING = 'Recurring';
	@TestVisible
	private static final String STATUS_ACTIVE = 'Active';
	@TestVisible
	private static final String STATUS_PAUSED = 'Paused';
	@TestVisible
	private static final String STATUS_COMPLETED = 'Completed';
	@TestVisible
	private static final String STATUS_CANCELLED = 'Cancelled';
	private static final String GIFT_STATUS_CANCELLED = 'Cancelled';

	/**
	 * The gift statuses whose amounts count as paid, for an installment, for a pledge's
	 * completion and for the Paid To Date rollup alike: the statuses every packaged giving
	 * total counts. A refunded or written off gift still counts, and the
	 * negative gift that reverses it (Received, linked to the same commitment and installment)
	 * takes the amount back off, so what is paid is the net of the two.
	 */
	public static final Set<String> PAID_GIFT_STATUSES = new Set<String>{ 'Received', 'Refunded', 'Written off' };
	@TestVisible
	private static final String INSTALLMENT_SCHEDULED = 'Scheduled';
	@TestVisible
	private static final String INSTALLMENT_PAID = 'Paid';
	@TestVisible
	private static final String INSTALLMENT_PARTIALLY_PAID = 'Partially paid';
	@TestVisible
	private static final String INSTALLMENT_OVERDUE = 'Overdue';
	@TestVisible
	private static final String INSTALLMENT_SKIPPED = 'Skipped';

	private static final String SETTINGS_OBJECT = 'Giving_Settings__c';
	private static final String KEY_HORIZON = 'Installment_Generation_Horizon_Months__c';
	private static final String KEY_GRACE = 'Installment_Overdue_Grace_Days__c';
	private static final String KEY_AUTO_APPLY = 'Auto_Apply_Gifts_To_Installments__c';
	private static final Integer DEFAULT_HORIZON_MONTHS = 12;
	private static final Integer DEFAULT_GRACE_DAYS = 5;
	private static final Integer MAX_SCHEDULE_LENGTH = 520;
	private static final Integer MAX_OVERDUE_ROWS = 5000;

	/** Gifts this transaction has already linked to an installment, so it does not loop. */
	@TestVisible
	private static Set<Id> giftsLinkedThisTransaction = new Set<Id>();

	/**
	 * People and organizations being deleted that are the donor of an open commitment, noted
	 * before each delete and refused after it unless the delete was a merge.
	 */
	private static Set<Id> donorsWithOpenCommitments = new Set<Id>();

	// ------------------------------------------------------------------ schedule shape

	/**
	 * Fills in the expected total of a pledge entered with an amount and a number of
	 * installments but no total: the amount times the installments. Without it the
	 * balance reads zero before anything is paid and negative after, and the pledge never
	 * completes. Nothing is queried, so the same call serves the record save and the preview.
	 */
	public static void fillExpectedTotals(List<Commitment__c> commitments) {
		for (Commitment__c commitment : commitments) {
			if (
				TYPE_PLEDGE.equals(commitment.Type__c) &&
				commitment.Expected_Total__c == null &&
				commitment.Amount__c != null &&
				commitment.Payments_Planned__c != null &&
				commitment.Payments_Planned__c > 0
			) {
				commitment.Expected_Total__c = (commitment.Amount__c * commitment.Payments_Planned__c).setScale(2);
			}
		}
	}

	/**
	 * Refuses, at save, a pledge whose last payment would be zero or less: the
	 * last installment absorbs the expected total minus the even amounts before it, so an
	 * amount times the installments that passes the total would otherwise plan a zero or
	 * negative payment. An update is checked only when the amount, total, count or type
	 * changed, so an older pledge still saves its other edits. Nothing is queried.
	 */
	public static void refuseNonPositiveLastPayments(List<Commitment__c> commitments, Map<Id, Commitment__c> oldMap) {
		for (Commitment__c commitment : commitments) {
			if (
				!TYPE_PLEDGE.equals(commitment.Type__c) ||
				commitment.Expected_Total__c == null ||
				commitment.Amount__c == null ||
				commitment.Amount__c <= 0
			) {
				continue;
			}
			Commitment__c previous = oldMap == null ? null : oldMap.get(commitment.Id);
			if (
				previous != null &&
				previous.Type__c == commitment.Type__c &&
				previous.Amount__c == commitment.Amount__c &&
				previous.Expected_Total__c == commitment.Expected_Total__c &&
				previous.Payments_Planned__c == commitment.Payments_Planned__c
			) {
				continue;
			}
			Integer count = plannedCount(commitment);
			if (count <= 0) {
				continue;
			}
			Decimal last = (commitment.Expected_Total__c - commitment.Amount__c * (count - 1)).setScale(2);
			if (last <= 0) {
				commitment.addError(
					BarnHelp.text(
						'Giving',
						'Giving_Commitment_LastPaymentNotPositive',
						new List<Object>{ last.format() }
					)
				);
			}
		}
	}

	/**
	 * The schedule a commitment implies, as unsaved installments in sequence order.
	 * Nothing is queried and nothing is saved, so the same method serves the preview on
	 * screen and the generation behind it. A recurring gift running long enough to pass
	 * MAX_SCHEDULE_LENGTH installments gets the last that many, numbered where they fall in the
	 * whole schedule.
	 */
	public static List<Scheduled_Payment__c> buildSchedule(Commitment__c commitment) {
		List<Scheduled_Payment__c> plan = new List<Scheduled_Payment__c>();
		if (commitment == null || commitment.Amount__c == null || commitment.Start_Date__c == null) {
			return plan;
		}
		if (commitment.Amount__c <= 0) {
			return plan;
		}
		Integer count = plannedCount(commitment);
		if (count <= 0) {
			return plan;
		}
		for (Integer index = firstScheduledIndex(count); index < count; index++) {
			Date dueDate = dueDateFor(commitment, index);
			if (commitment.End_Date__c != null && dueDate > commitment.End_Date__c) {
				break;
			}
			plan.add(
				new Scheduled_Payment__c(
					Commitment__c = commitment.Id,
					Sequence__c = index + 1,
					Due_Date__c = dueDate,
					Expected_Amount__c = commitment.Amount__c,
					Status__c = INSTALLMENT_SCHEDULED
				)
			);
		}
		if (TYPE_PLEDGE.equals(commitment.Type__c) && commitment.Expected_Total__c != null && !plan.isEmpty()) {
			// The last installment absorbs whatever the even amounts left over: the planned last,
			// or the last on or before an End Date that leaves later ones out, so the schedule
			// always holds the pledge's total (endDateShortfall says how much).
			plan[plan.size() - 1].Expected_Amount__c = (commitment.Expected_Total__c -
				commitment.Amount__c * (plan.size() - 1))
				.setScale(2);
		}
		return plan;
	}

	/**
	 * What a pledge's End Date leaves out: the expected total less the regular
	 * amount of every planned payment on or before the End Date, which the last of them carries
	 * on top of its own (buildSchedule). Zero when every planned payment fits.
	 */
	public static Decimal endDateShortfall(Commitment__c commitment) {
		if (
			!TYPE_PLEDGE.equals(commitment.Type__c) ||
			commitment.End_Date__c == null ||
			commitment.Expected_Total__c == null ||
			commitment.Start_Date__c == null ||
			commitment.Amount__c == null ||
			commitment.Amount__c <= 0
		) {
			return 0;
		}
		Integer planned = plannedCount(commitment);
		Integer fit = 0;
		while (fit < planned && dueDateFor(commitment, fit) <= commitment.End_Date__c) {
			fit++;
		}
		return fit == planned ? 0 : (commitment.Expected_Total__c - commitment.Amount__c * fit).setScale(2);
	}

	/**
	 * How many installments the schedule holds: what the pledge planned, or the total
	 * divided by the amount, or as far ahead as the horizon reaches for a recurring gift.
	 */
	public static Integer plannedCount(Commitment__c commitment) {
		if (TYPE_PLEDGE.equals(commitment.Type__c)) {
			if (commitment.Payments_Planned__c != null && commitment.Payments_Planned__c > 0) {
				return Math.min(commitment.Payments_Planned__c.intValue(), MAX_SCHEDULE_LENGTH);
			}
			if (commitment.Expected_Total__c != null && commitment.Expected_Total__c > 0) {
				Decimal divided = commitment.Expected_Total__c / commitment.Amount__c;
				Integer rounded = divided.setScale(0, System.RoundingMode.HALF_UP).intValue();
				return Math.min(Math.max(rounded, 1), MAX_SCHEDULE_LENGTH);
			}
			return 0;
		}
		// Recurring: as many installments as fit between the start date and the horizon, however
		// long ago the gift started. buildSchedule builds only the last MAX_SCHEDULE_LENGTH of
		// them, so a gift running for decades keeps its next year planned.
		if (commitment.Start_Date__c == null) {
			return 0;
		}
		Date horizon = Date.today().addMonths(horizonMonths());
		if (commitment.End_Date__c != null && commitment.End_Date__c < horizon) {
			horizon = commitment.End_Date__c;
		}
		Integer count = countBelowHorizon(commitment, horizon);
		while (dueDateFor(commitment, count) <= horizon) {
			count++;
		}
		return count;
	}

	/**
	 * A count of installments certain to fall on or before the horizon, a little under the real
	 * one, so `plannedCount` walks only the last few dates rather than every one since the start.
	 */
	private static Integer countBelowHorizon(Commitment__c commitment, Date horizon) {
		Date start = commitment.Start_Date__c;
		if (horizon < start) {
			return 0;
		}
		String frequency = commitment.Frequency__c;
		Integer estimate;
		if ('Weekly'.equals(frequency)) {
			estimate = start.daysBetween(horizon) / 7;
		} else if ('Every two weeks'.equals(frequency)) {
			estimate = start.daysBetween(horizon) / 14;
		} else {
			estimate = start.monthsBetween(horizon) / monthStepOf(frequency);
		}
		// Two under the estimate covers the month a Day of Month can add.
		return Math.max(0, estimate - 2);
	}

	/**
	 * The position the schedule starts from: the first, or for a schedule longer than
	 * MAX_SCHEDULE_LENGTH the one that keeps the last that many. Earlier positions are history the
	 * schedule no longer builds or rewrites.
	 */
	private static Integer firstScheduledIndex(Integer count) {
		return Math.max(0, count - MAX_SCHEDULE_LENGTH);
	}

	/**
	 * The date of the installment at a position in the schedule. A day of month past the
	 * end of a short month falls on that month's last day, and the month after that it is
	 * back where it belongs, because every date is computed from the start rather than
	 * from the date before it.
	 */
	public static Date dueDateFor(Commitment__c commitment, Integer index) {
		Date start = commitment.Start_Date__c;
		String frequency = commitment.Frequency__c;
		if ('Weekly'.equals(frequency)) {
			return start.addDays(7 * index);
		}
		if ('Every two weeks'.equals(frequency)) {
			return start.addDays(14 * index);
		}
		// A Day of Month earlier than the start puts the first one on the first such day after the
		// start, a month on; every later one is counted from that first.
		Integer lead = monthlyDate(start, 0, commitment.Day_of_Month__c) < start ? 1 : 0;
		return monthlyDate(start, lead + monthStepOf(frequency) * index, commitment.Day_of_Month__c);
	}

	/** The months between two installments of a month based frequency. */
	private static Integer monthStepOf(String frequency) {
		if ('Quarterly'.equals(frequency)) {
			return 3;
		}
		if ('Twice a year'.equals(frequency)) {
			return 6;
		}
		if ('Yearly'.equals(frequency)) {
			return 12;
		}
		return 1;
	}

	/**
	 * The start date moved on by whole months, landing on the day of month asked for and
	 * never past the end of a short month.
	 */
	@TestVisible
	private static Date monthlyDate(Date start, Integer monthsToAdd, Decimal dayOfMonth) {
		Date firstOfMonth = Date.newInstance(start.year(), start.month(), 1).addMonths(monthsToAdd);
		Integer daysInMonth = Date.daysInMonth(firstOfMonth.year(), firstOfMonth.month());
		Integer day = dayOfMonth == null ? start.day() : dayOfMonth.intValue();
		if (day < 1) {
			day = 1;
		}
		return Date.newInstance(firstOfMonth.year(), firstOfMonth.month(), Math.min(day, daysInMonth));
	}

	// ------------------------------------------------------------------- generation

	/**
	 * Fills in the installments a commitment is missing and leaves every existing one
	 * alone, including one a person has edited. Safe to run repeatedly.
	 */
	public static void generateInstallments(Set<Id> commitmentIds) {
		applySchedule(commitmentIds, false);
	}

	/**
	 * Rebuilds the installments that are still unpaid, because the amount, the frequency,
	 * the day of month, or the end date changed. Paid and partly paid rows are
	 * never rewritten, because a gift already refers to them.
	 */
	public static void regenerateFutureInstallments(Set<Id> commitmentIds) {
		applySchedule(commitmentIds, true);
	}

	private static void applySchedule(Set<Id> commitmentIds, Boolean rewriteUnpaid) {
		if (commitmentIds == null || commitmentIds.isEmpty()) {
			return;
		}
		List<Commitment__c> commitments = new CommitmentSelector().selectByIds(commitmentIds);
		Map<Id, List<Scheduled_Payment__c>> existingByCommitment = groupByCommitment(
			new InstallmentSelector().selectByCommitmentIds(commitmentIds)
		);

		List<Scheduled_Payment__c> toInsert = new List<Scheduled_Payment__c>();
		List<Scheduled_Payment__c> toUpdate = new List<Scheduled_Payment__c>();
		List<Scheduled_Payment__c> toDelete = new List<Scheduled_Payment__c>();

		for (Commitment__c commitment : commitments) {
			if (STATUS_CANCELLED.equals(commitment.Status__c) || STATUS_PAUSED.equals(commitment.Status__c)) {
				continue;
			}
			List<Scheduled_Payment__c> plan = buildSchedule(commitment);
			Map<Integer, Scheduled_Payment__c> existingBySequence = new Map<Integer, Scheduled_Payment__c>();
			List<Scheduled_Payment__c> existing = existingByCommitment.get(commitment.Id);
			if (existing != null) {
				for (Scheduled_Payment__c installment : existing) {
					existingBySequence.put(sequenceOf(installment), installment);
				}
			}
			for (Scheduled_Payment__c planned : plan) {
				Scheduled_Payment__c current = existingBySequence.remove(sequenceOf(planned));
				if (current == null) {
					toInsert.add(planned);
					continue;
				}
				if (!rewriteUnpaid || !isUnpaid(current)) {
					continue;
				}
				if (
					current.Due_Date__c != planned.Due_Date__c ||
					current.Expected_Amount__c != planned.Expected_Amount__c
				) {
					toUpdate.add(
						new Scheduled_Payment__c(
							Id = current.Id,
							Due_Date__c = planned.Due_Date__c,
							Expected_Amount__c = planned.Expected_Amount__c
						)
					);
				}
			}
			// Anything left over sits beyond the schedule the commitment now implies, except the
			// history before a long recurring schedule's first built position, which stays.
			Integer firstSequence = plan.isEmpty() ? 1 : sequenceOf(plan[0]);
			for (Scheduled_Payment__c leftOver : existingBySequence.values()) {
				Integer leftOverSequence = sequenceOf(leftOver);
				Boolean history = leftOverSequence != null && leftOverSequence < firstSequence;
				if (rewriteUnpaid && isUnpaid(leftOver) && !history) {
					toDelete.add(leftOver);
				}
			}
		}

		toDelete = withoutLinkedGifts(toDelete);

		if (!toInsert.isEmpty()) {
			insert as user toInsert;
		}
		if (!toUpdate.isEmpty()) {
			update as user toUpdate;
		}
		if (!toDelete.isEmpty()) {
			delete as user toDelete;
		}
	}

	/**
	 * Extends the schedules of the active recurring commitments handed in, and is what each
	 * chunk of the daily batch calls. The batch hands in a chunk small enough that the
	 * installments one chunk generates stay well inside the row limits of one transaction,
	 * which a single capped query over the whole org could not promise.
	 */
	public static Integer topUpRecurringSchedules(List<Commitment__c> commitments) {
		if (commitments == null || commitments.isEmpty()) {
			return 0;
		}
		Set<Id> commitmentIds = new Map<Id, Commitment__c>(commitments).keySet();
		generateInstallments(commitmentIds);
		return commitmentIds.size();
	}

	// ------------------------------------------------------------ gift application

	/**
	 * Applies received gifts to the commitment they pay: links a gift that names only a
	 * commitment to that commitment's earliest unpaid installment, then sets each
	 * touched installment's status from the gifts against it, then completes a
	 * pledge that is fully paid.
	 */
	public static void applyGift(List<Gift__c> gifts) {
		applyGift(gifts, new Set<Id>());
	}

	/**
	 * As above, but the gifts in `notAutoLinked` are not linked to an installment: a gift moved
	 * back from Cancelled to Pending waits for a person to pick one.
	 */
	public static void applyGift(List<Gift__c> gifts, Set<Id> notAutoLinked) {
		if (gifts == null || gifts.isEmpty()) {
			return;
		}
		Set<Id> commitmentIds = new Set<Id>();
		Set<Id> installmentIds = new Set<Id>();
		List<Gift__c> awaitingInstallment = new List<Gift__c>();

		for (Gift__c gift : gifts) {
			if (gift.Commitment__c != null) {
				commitmentIds.add(gift.Commitment__c);
			}
			if (gift.Scheduled_Payment__c != null) {
				installmentIds.add(gift.Scheduled_Payment__c);
			} else if (
				gift.Commitment__c != null &&
				!giftsLinkedThisTransaction.contains(gift.Id) &&
				!notAutoLinked.contains(gift.Id) &&
				gift.Status__c != GIFT_STATUS_CANCELLED &&
				gift.Original_Gift__c == null
			) {
				// A Cancelled gift keeps its pledge as history but pays nothing, so it is not
				// linked to the next open installment, nor when it goes back to Pending.
				// A refund or write-off takes money back from the payment its original paid,
				// never from the next open one, so it is not linked either.
				awaitingInstallment.add(gift);
			}
		}

		if (!awaitingInstallment.isEmpty() && autoApplyGifts()) {
			installmentIds.addAll(linkToEarliestUnpaid(awaitingInstallment));
		}

		refreshInstallmentStatuses(installmentIds);
		completeFullyPaidPledges(commitmentIds);
	}

	/**
	 * Links each gift to the earliest installment of its commitment that is not yet paid,
	 * and returns the installments it touched.
	 */
	private static Set<Id> linkToEarliestUnpaid(List<Gift__c> gifts) {
		Set<Id> commitmentIds = new Set<Id>();
		for (Gift__c gift : gifts) {
			commitmentIds.add(gift.Commitment__c);
		}
		Map<Id, List<Scheduled_Payment__c>> byCommitment = groupByCommitment(
			new InstallmentSelector().selectByCommitmentIds(commitmentIds)
		);

		Set<Id> touched = new Set<Id>();
		Set<Id> claimed = new Set<Id>();
		List<Gift__c> updates = new List<Gift__c>();
		for (Gift__c gift : gifts) {
			List<Scheduled_Payment__c> candidates = byCommitment.get(gift.Commitment__c);
			if (candidates == null) {
				continue;
			}
			for (Scheduled_Payment__c candidate : candidates) {
				Boolean open =
					INSTALLMENT_SCHEDULED.equals(candidate.Status__c) ||
					INSTALLMENT_OVERDUE.equals(candidate.Status__c) ||
					INSTALLMENT_PARTIALLY_PAID.equals(candidate.Status__c);
				if (!open || claimed.contains(candidate.Id)) {
					continue;
				}
				claimed.add(candidate.Id);
				touched.add(candidate.Id);
				updates.add(new Gift__c(Id = gift.Id, Scheduled_Payment__c = candidate.Id));
				giftsLinkedThisTransaction.add(gift.Id);
				break;
			}
		}
		if (!updates.isEmpty()) {
			update as user updates;
		}
		return touched;
	}

	/**
	 * Sets each installment's status from the paid gifts linked to it, net of refunds and
	 * write-offs. Skipped is left alone, because it is the one status only a person sets.
	 */
	public static void refreshInstallmentStatuses(Set<Id> installmentIds) {
		if (installmentIds == null || installmentIds.isEmpty()) {
			return;
		}
		InstallmentSelector selector = new InstallmentSelector();
		Map<Id, Decimal> paidByInstallment = selector.sumPaidGifts(installmentIds);
		Date cutoff = Date.today().addDays(-graceDays());
		List<Scheduled_Payment__c> changed = new List<Scheduled_Payment__c>();
		for (Scheduled_Payment__c installment : selector.selectByIds(installmentIds)) {
			if (INSTALLMENT_SKIPPED.equals(installment.Status__c)) {
				continue;
			}
			Decimal paid = paidByInstallment.get(installment.Id);
			String status = statusFor(installment, paid == null ? 0 : paid, cutoff);
			if (!status.equals(installment.Status__c)) {
				changed.add(statusChange(installment.Id, status));
			}
		}
		if (!changed.isEmpty()) {
			update as user changed;
		}
	}

	@TestVisible
	private static String statusFor(Scheduled_Payment__c installment, Decimal paid, Date cutoff) {
		Decimal expected = installment.Expected_Amount__c == null ? 0 : installment.Expected_Amount__c;
		if (expected > 0 && paid >= expected) {
			return INSTALLMENT_PAID;
		}
		if (paid > 0) {
			return INSTALLMENT_PARTIALLY_PAID;
		}
		if (installment.Due_Date__c != null && installment.Due_Date__c < cutoff) {
			return INSTALLMENT_OVERDUE;
		}
		return INSTALLMENT_SCHEDULED;
	}

	/**
	 * A pledge whose paid gifts reach its expected total is Completed. A
	 * recurring commitment is never completed automatically.
	 */
	private static void completeFullyPaidPledges(Set<Id> commitmentIds) {
		if (commitmentIds == null || commitmentIds.isEmpty()) {
			return;
		}
		CommitmentSelector selector = new CommitmentSelector();
		Map<Id, Decimal> paidByCommitment = selector.sumPaidGifts(commitmentIds);
		List<Commitment__c> changed = new List<Commitment__c>();
		for (Commitment__c commitment : selector.selectByIds(commitmentIds)) {
			if (!TYPE_PLEDGE.equals(commitment.Type__c) || !STATUS_ACTIVE.equals(commitment.Status__c)) {
				continue;
			}
			if (commitment.Expected_Total__c == null || commitment.Expected_Total__c <= 0) {
				continue;
			}
			Decimal paid = paidByCommitment.get(commitment.Id);
			if (paid != null && paid >= commitment.Expected_Total__c) {
				changed.add(new Commitment__c(Id = commitment.Id, Status__c = STATUS_COMPLETED));
			}
		}
		if (!changed.isEmpty()) {
			update as user changed;
		}
	}

	/**
	 * Reopens a pledge that deleted gifts, or a refund or write-off, had taken below its total:
	 * Completed, fully paid with the removed amounts, and short without them. A pledge
	 * staff completed short of its total was not completed by these gifts and stays Completed.
	 */
	public static void reopenPledgesNoLongerPaid(Map<Id, Decimal> removedByCommitment) {
		if (removedByCommitment == null || removedByCommitment.isEmpty()) {
			return;
		}
		CommitmentSelector selector = new CommitmentSelector();
		Map<Id, Decimal> paidByCommitment = selector.sumPaidGifts(removedByCommitment.keySet());
		List<Commitment__c> changed = new List<Commitment__c>();
		for (Commitment__c commitment : selector.selectByIds(removedByCommitment.keySet())) {
			if (
				!TYPE_PLEDGE.equals(commitment.Type__c) ||
				!STATUS_COMPLETED.equals(commitment.Status__c) ||
				commitment.Expected_Total__c == null
			) {
				continue;
			}
			Decimal paid = paidByCommitment.get(commitment.Id);
			paid = paid == null ? 0 : paid;
			Decimal before = paid + removedByCommitment.get(commitment.Id);
			if (before >= commitment.Expected_Total__c && paid < commitment.Expected_Total__c) {
				changed.add(new Commitment__c(Id = commitment.Id, Status__c = STATUS_ACTIVE));
			}
		}
		if (!changed.isEmpty()) {
			update as user changed;
		}
	}

	/** Whether a gift's amount counts toward what a commitment has been paid. */
	public static Boolean countsAsPaid(Gift__c gift) {
		return PAID_GIFT_STATUSES.contains(gift.Status__c);
	}

	// ------------------------------------------------------------- donor delete guard

	/**
	 * Before delete of a Contact or Account: notes which of them is the donor of an Active or
	 * Paused commitment, or the account of a person who is. Nothing is refused yet, because a
	 * merge deletes the losing record too and says so only after delete. Each delete reads the
	 * commitments afresh: a donor refused earlier in the transaction is not refused again once
	 * their commitment is no longer open.
	 */
	public static void noteDonorsWithOpenCommitments(List<SObject> records) {
		Set<Id> recordIds = new Map<Id, SObject>(records).keySet();
		donorsWithOpenCommitments.removeAll(recordIds);
		for (Commitment__c commitment : new CommitmentSelector().selectOpenNaming(recordIds)) {
			for (
				Id reference : new List<Id>{
					commitment.Donor_Contact__c,
					commitment.Donor_Contact__r?.AccountId,
					commitment.Donor_Account__c
				}
			) {
				if (reference != null && recordIds.contains(reference)) {
					donorsWithOpenCommitments.add(reference);
				}
			}
		}
	}

	/**
	 * After delete: refuses deleting a noted record that was not merged. The platform
	 * would clear the commitment's donor, and a commitment with no donor can never be saved
	 * again, not even by its own totals. A merged record's commitments moved to the survivor.
	 */
	public static void refuseDeletingOpenCommitmentDonors(List<SObject> records) {
		for (SObject record : records) {
			if (donorsWithOpenCommitments.contains(record.Id) && record.get('MasterRecordId') == null) {
				record.addError(BarnHelp.text('Giving', 'Giving_Commitment_DonorDeleteBlocked'));
			}
		}
	}

	// ------------------------------------------------------------------- overdue job

	/**
	 * Marks unpaid installments Overdue once their due date is further in the past than the
	 * org's grace period, and is what the daily job calls. Returns how many changed.
	 */
	public static Integer markOverdue() {
		Date cutoff = Date.today().addDays(-graceDays());
		List<Scheduled_Payment__c> candidates = new InstallmentSelector()
			.selectUnpaidDueBefore(cutoff, MAX_OVERDUE_ROWS);
		if (candidates.isEmpty()) {
			return 0;
		}
		Set<Id> installmentIds = new Map<Id, Scheduled_Payment__c>(candidates).keySet();
		Map<Id, Decimal> paidByInstallment = new InstallmentSelector().sumPaidGifts(installmentIds);
		List<Scheduled_Payment__c> changed = new List<Scheduled_Payment__c>();
		for (Scheduled_Payment__c installment : candidates) {
			Decimal paid = paidByInstallment.get(installment.Id);
			String status = statusFor(installment, paid == null ? 0 : paid, cutoff);
			if (!status.equals(installment.Status__c)) {
				changed.add(statusChange(installment.Id, status));
			}
		}
		if (!changed.isEmpty()) {
			update as user changed;
		}
		return changed.size();
	}

	// ------------------------------------------------------------------ transitions

	/** Stops generation and leaves the installments already scheduled where they are. */
	public static void pause(Set<Id> commitmentIds) {
		transition(commitmentIds, STATUS_PAUSED, new Set<String>{ STATUS_ACTIVE });
	}

	/** Starts generation again and fills in whatever the pause left missing. */
	public static void resume(Set<Id> commitmentIds) {
		transition(commitmentIds, STATUS_ACTIVE, new Set<String>{ STATUS_PAUSED });
		generateInstallments(commitmentIds);
	}

	/** Stops generation and marks the unpaid installments Skipped. */
	public static void cancel(Set<Id> commitmentIds) {
		transition(commitmentIds, STATUS_CANCELLED, new Set<String>{ STATUS_ACTIVE, STATUS_PAUSED });
		skipUnpaidInstallments(commitmentIds);
	}

	/** Ends a commitment that has been paid in full or that staff consider finished. */
	public static void complete(Set<Id> commitmentIds) {
		transition(commitmentIds, STATUS_COMPLETED, new Set<String>{ STATUS_ACTIVE, STATUS_PAUSED });
	}

	private static void transition(Set<Id> commitmentIds, String target, Set<String> allowedFrom) {
		if (commitmentIds == null || commitmentIds.isEmpty()) {
			return;
		}
		List<Commitment__c> changed = new List<Commitment__c>();
		for (Commitment__c commitment : new CommitmentSelector().selectByIds(commitmentIds)) {
			if (target.equals(commitment.Status__c)) {
				continue;
			}
			if (!allowedFrom.contains(commitment.Status__c)) {
				throw new CommitmentException(BarnHelp.text('Giving', 'Giving_Commitment_TransitionNotAllowed'));
			}
			changed.add(new Commitment__c(Id = commitment.Id, Status__c = target));
		}
		if (!changed.isEmpty()) {
			update as user changed;
		}
	}

	private static void skipUnpaidInstallments(Set<Id> commitmentIds) {
		List<Scheduled_Payment__c> changed = new List<Scheduled_Payment__c>();
		for (Scheduled_Payment__c installment : new InstallmentSelector().selectByCommitmentIds(commitmentIds)) {
			if (isUnpaid(installment)) {
				changed.add(statusChange(installment.Id, INSTALLMENT_SKIPPED));
			}
		}
		if (!changed.isEmpty()) {
			update as user changed;
		}
	}

	/**
	 * Records when the top up job last finished and what it did, which is what the Nightly Jobs
	 * page and the Hub show. The sentence is written whether or not the run changed anything: a
	 * bare timestamp says the job woke up, not that it did any work.
	 */
	public static void recordTopUpRun(Datetime completedAt, String summary) {
		GivingState.recordRun(
			GivingState.INSTALLMENT_TOP_UP_LAST_RUN,
			GivingState.INSTALLMENT_TOP_UP_SUMMARY,
			completedAt,
			summary
		);
	}

	/**
	 * Records when the overdue pass last finished and what it marked. Without this an
	 * administrator cannot tell a pass that ran and found nothing overdue from a pass that never
	 * ran at all, which is the state of an org that keeps no record of its runs.
	 */
	public static void recordOverdueRun(Datetime completedAt, String summary) {
		GivingState.recordRun(
			GivingState.INSTALLMENT_OVERDUE_LAST_RUN,
			GivingState.INSTALLMENT_OVERDUE_SUMMARY,
			completedAt,
			summary
		);
	}

	// ---------------------------------------------------------------------- helpers

	/**
	 * An installment carrying only its Id and the new status. A user mode update checks every
	 * field the record holds, so saving the row a selector returned would fail on the fields no
	 * one may edit (the master detail to the commitment, the name, the rolled up paid amount).
	 */
	private static Scheduled_Payment__c statusChange(Id installmentId, String status) {
		return new Scheduled_Payment__c(Id = installmentId, Status__c = status);
	}

	private static Integer sequenceOf(Scheduled_Payment__c installment) {
		return installment.Sequence__c == null ? null : installment.Sequence__c.intValue();
	}

	/**
	 * Drops from a delete list any installment a gift of any status points at. Paid Amount
	 * counts only paid gifts, so a pending gift would otherwise have its installment
	 * removed from under it and lose the link.
	 */
	private static List<Scheduled_Payment__c> withoutLinkedGifts(List<Scheduled_Payment__c> installments) {
		if (installments.isEmpty()) {
			return installments;
		}
		Map<Id, Integer> giftCounts = new InstallmentSelector()
			.countGifts(new Map<Id, Scheduled_Payment__c>(installments).keySet());
		List<Scheduled_Payment__c> safe = new List<Scheduled_Payment__c>();
		for (Scheduled_Payment__c installment : installments) {
			Integer gifts = giftCounts.get(installment.Id);
			if (gifts == null || gifts == 0) {
				safe.add(installment);
			}
		}
		return safe;
	}

	/** True when nothing has been received against this installment. */
	@TestVisible
	private static Boolean isUnpaid(Scheduled_Payment__c installment) {
		if (
			INSTALLMENT_PAID.equals(installment.Status__c) || INSTALLMENT_PARTIALLY_PAID.equals(installment.Status__c)
		) {
			return false;
		}
		return installment.Paid_Amount__c == null || installment.Paid_Amount__c == 0;
	}

	private static Map<Id, List<Scheduled_Payment__c>> groupByCommitment(List<Scheduled_Payment__c> installments) {
		Map<Id, List<Scheduled_Payment__c>> grouped = new Map<Id, List<Scheduled_Payment__c>>();
		for (Scheduled_Payment__c installment : installments) {
			if (!grouped.containsKey(installment.Commitment__c)) {
				grouped.put(installment.Commitment__c, new List<Scheduled_Payment__c>());
			}
			grouped.get(installment.Commitment__c).add(installment);
		}
		return grouped;
	}

	@TestVisible
	private static Integer horizonMonths() {
		Integer months = readInteger(KEY_HORIZON);
		return months == null || months <= 0 ? DEFAULT_HORIZON_MONTHS : months;
	}

	@TestVisible
	private static Integer graceDays() {
		Integer days = readInteger(KEY_GRACE);
		return days == null || days < 0 ? DEFAULT_GRACE_DAYS : days;
	}

	@TestVisible
	private static Boolean autoApplyGifts() {
		return SettingsService.flag(SETTINGS_OBJECT, KEY_AUTO_APPLY);
	}

	/**
	 * A whole number setting. The settings object returns a Decimal for a number field and
	 * a String only when the value came from text, so both are accepted and a value that is
	 * neither is logged and treated as unset.
	 */
	private static Integer readInteger(String key) {
		Object value = SettingsService.getValue(SETTINGS_OBJECT, key);
		if (value == null) {
			return null;
		}
		if (value instanceof Decimal) {
			return ((Decimal) value).intValue();
		}
		if (value instanceof Integer) {
			return (Integer) value;
		}
		String text = String.valueOf(value).trim();
		if (String.isBlank(text)) {
			return null;
		}
		try {
			return Integer.valueOf(text);
		} catch (System.TypeException parseFailure) {
			ErrorLogger.log(parseFailure, 'CommitmentService.' + key);
			return null;
		}
	}

	/** Raised when a status change is not one the commitment allows. */
	public class CommitmentException extends Exception {
	}
}
