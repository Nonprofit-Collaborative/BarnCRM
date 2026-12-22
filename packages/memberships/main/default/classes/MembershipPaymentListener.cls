/**
 * Told by BarnCRM Payments when a membership payment changes. Paid: a Pending term becomes Current from the payment
 * date, any other term is renewed with the payment on the new term. Refunded: the term the
 * payment made is Cancelled, and a term it renewed gets back the status its dates give. A notice already applied (the payment id is on a term) changes
 * nothing, so being told twice is safe. The dues of each also become a Fundraising gift where
 * Fundraising records them (`MembershipIncomeGifts`). Payments builds this class by name and runs it as its
 * processing administrator; it acts for the organization, in system mode, and makes no callout.
 */
@NamespaceAccessible
public with sharing class MembershipPaymentListener implements Callable {
	@NamespaceAccessible
	public MembershipPaymentListener() {
		return;
	}

	/**
	 * `paymentsChanged` with every changed payment of a run (answers true) or `paymentChanged`
	 * with one: each is applied to its term, then the paid and refunded dues are told to
	 * Fundraising together (`MembershipIncomeGifts`).
	 */
	public Object call(String action, Map<String, Object> payment) {
		List<Map<String, Object>> told = new List<Map<String, Object>>();
		if (action == 'paymentsChanged' && payment?.get('payments') instanceof List<Object>) {
			for (Object one : (List<Object>) payment.get('payments')) {
				if (one instanceof Map<String, Object>) {
					told.add((Map<String, Object>) one);
				}
			}
		} else if (action == 'paymentChanged' && payment != null) {
			told.add(payment);
		} else {
			return null;
		}
		applyAll(told);
		MembershipIncomeGifts.record(told);
		return action == 'paymentsChanged' ? true : null;
	}

	/**
	 * Every payment of the call with one set of reads and writes, however many there are. A
	 * term a payment already made is left alone when paid again; a second payment for the same
	 * term in one call adds nothing, as it would once the first had renewed it.
	 */
	private static void applyAll(List<Map<String, Object>> told) {
		Set<String> paymentIds = new Set<String>();
		Set<Id> sourceIds = new Set<Id>();
		for (Map<String, Object> payment : told) {
			paymentIds.add(String.valueOf(payment.get('paymentId')));
			sourceIds.add(sourceId(payment));
		}
		sourceIds.remove(null);
		Map<String, List<Membership_Term__c>> byPayment = new Map<String, List<Membership_Term__c>>();
		for (Membership_Term__c term : [
			SELECT
				Id,
				Status__c,
				Payment_Id__c,
				Previous_Term__c,
				Previous_Term__r.Status__c,
				Previous_Term__r.End_Date__c,
				Previous_Term__r.Level__r.Grace_Days__c
			FROM Membership_Term__c
			WHERE Payment_Id__c IN :paymentIds
			WITH SYSTEM_MODE
		]) {
			if (!byPayment.containsKey(term.Payment_Id__c)) {
				byPayment.put(term.Payment_Id__c, new List<Membership_Term__c>());
			}
			byPayment.get(term.Payment_Id__c).add(term);
		}
		Map<Id, Membership_Term__c> sources = new Map<Id, Membership_Term__c>(
			[
				SELECT Id, Status__c, Level__c, Member_Since__c
				FROM Membership_Term__c
				WHERE Id IN :sourceIds
				WITH SYSTEM_MODE
			]
		);
		Set<Id> levelIds = new Set<Id>();
		for (Membership_Term__c term : sources.values()) {
			levelIds.add(term.Level__c);
		}
		Map<Id, Membership_Level__c> levels = MembershipService.levels(levelIds);

		Map<Id, Membership_Term__c> refunds = new Map<Id, Membership_Term__c>();
		List<Membership_Term__c> activations = new List<Membership_Term__c>();
		List<MembershipService.Renewal> renewals = new List<MembershipService.Renewal>();
		Set<Id> taken = new Set<Id>();
		for (Map<String, Object> payment : told) {
			String paymentId = String.valueOf(payment.get('paymentId'));
			String status = (String) payment.get('status');
			List<Membership_Term__c> paidBy = byPayment.containsKey(paymentId)
				? byPayment.get(paymentId)
				: new List<Membership_Term__c>();
			if (status == 'Refunded') {
				refunded(paidBy, refunds);
			} else if (status == 'Paid' && paidBy.isEmpty()) {
				Membership_Term__c term = sources.get(sourceId(payment));
				if (term == null || taken.contains(term.Id)) {
					continue;
				}
				taken.add(term.Id);
				paid(payment, paymentId, term, levels, activations, renewals);
			}
		}
		update as system refunds.values();
		update as system activations;
		MembershipService.renew(renewals, true);
	}

	/** The term the payment was for, or null when it names none. */
	private static Id sourceId(Map<String, Object> payment) {
		String source = String.valueOf(payment.get('sourceRecordId'));
		return source != null && source instanceof Id ? Id.valueOf(source) : null;
	}

	/**
	 * The terms a refunded payment made are Cancelled. When one was a renewal, the term it
	 * renewed gets back the status its own dates give (Current, Grace or Lapsed), so the member
	 * keeps the membership they had before paying.
	 */
	private static void refunded(List<Membership_Term__c> paidBy, Map<Id, Membership_Term__c> refunds) {
		for (Membership_Term__c term : paidBy) {
			Boolean stillHeld =
				term.Status__c != MembershipService.CANCELLED &&
				term.Status__c != MembershipService.RENEWED;
			refunds.put(term.Id, new Membership_Term__c(Id = term.Id, Status__c = MembershipService.CANCELLED));
			Membership_Term__c before = term.Previous_Term__r;
			if (stillHeld && before != null && before.Status__c == MembershipService.RENEWED) {
				refunds.put(
					term.Previous_Term__c,
					new Membership_Term__c(
						Id = term.Previous_Term__c,
						Status__c = MembershipService.statusByDates(before.End_Date__c, before.Level__r?.Grace_Days__c)
					)
				);
			}
		}
	}

	/** A Pending term becomes Current from the payment date; any other open term is renewed. */
	private static void paid(
		Map<String, Object> payment,
		String paymentId,
		Membership_Term__c term,
		Map<Id, Membership_Level__c> levels,
		List<Membership_Term__c> activations,
		List<MembershipService.Renewal> renewals
	) {
		// The org's date, not the processing user's.
		Date paidOn = payment.get('paidAt') instanceof Datetime
			? OrgDate.dateOf((Datetime) payment.get('paidAt'))
			: MembershipService.today();
		Decimal amount = (Decimal) payment.get('amount');
		if (term.Status__c == MembershipService.PENDING) {
			activations.add(
				new Membership_Term__c(
					Id = term.Id,
					Status__c = MembershipService.CURRENT,
					Start_Date__c = paidOn,
					End_Date__c = MembershipService.endOf(paidOn, levels.get(term.Level__c)),
					Member_Since__c = term.Member_Since__c != null ? term.Member_Since__c : paidOn,
					Source__c = 'Online Payment',
					Amount_Paid__c = amount,
					Payment_Id__c = paymentId
				)
			);
			return;
		}
		if (term.Status__c == MembershipService.RENEWED || term.Status__c == MembershipService.CANCELLED) {
			// Renewed meanwhile (by a gift or staff): the payment stands in Payments, nothing to add.
			return;
		}
		MembershipService.Renewal renewal = new MembershipService.Renewal(term.Id);
		renewal.onDate = paidOn;
		renewal.source = 'Online Payment';
		renewal.amountPaid = amount;
		renewal.paymentId = paymentId;
		renewals.add(renewal);
	}
}
