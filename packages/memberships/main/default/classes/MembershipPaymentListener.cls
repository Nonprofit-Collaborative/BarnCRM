/**
 * Told by BarnCRM Payments when a membership payment changes. Paid: a Pending term becomes Current from the payment
 * date, any other term is renewed with the payment on the new term. Refunded: the term the
 * payment made is Cancelled. A notice already applied (the payment id is on a term) changes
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
		for (Map<String, Object> one : told) {
			changed(one);
		}
		MembershipIncomeGifts.record(told);
		return action == 'paymentsChanged' ? true : null;
	}

	private static void changed(Map<String, Object> payment) {
		String paymentId = String.valueOf(payment.get('paymentId'));
		String status = (String) payment.get('status');
		List<Membership_Term__c> paidBy = [
			SELECT Id, Status__c
			FROM Membership_Term__c
			WHERE Payment_Id__c = :paymentId
			WITH SYSTEM_MODE
		];
		if (status == 'Refunded') {
			for (Membership_Term__c term : paidBy) {
				term.Status__c = MembershipService.CANCELLED;
			}
			update as system paidBy;
		} else if (status == 'Paid' && paidBy.isEmpty()) {
			paid(payment, paymentId);
		}
	}

	private static void paid(Map<String, Object> payment, String paymentId) {
		Object source = payment.get('sourceRecordId');
		// The org's date, not the processing user's.
		Date paidOn = payment.get('paidAt') instanceof Datetime
			? OrgDate.dateOf((Datetime) payment.get('paidAt'))
			: MembershipService.today();
		Decimal amount = (Decimal) payment.get('amount');
		List<Membership_Term__c> found = [
			SELECT Id, Status__c, Level__c, Member_Since__c
			FROM Membership_Term__c
			WHERE Id = :String.valueOf(source)
			WITH SYSTEM_MODE
		];
		if (found.isEmpty()) {
			return;
		}
		Membership_Term__c term = found[0];
		if (term.Status__c == MembershipService.PENDING) {
			Membership_Level__c level = MembershipService.levels(new Set<Id>{ term.Level__c }).get(term.Level__c);
			update as system new Membership_Term__c(
				Id = term.Id,
				Status__c = MembershipService.CURRENT,
				Start_Date__c = paidOn,
				End_Date__c = MembershipService.endOf(paidOn, level),
				Member_Since__c = term.Member_Since__c != null ? term.Member_Since__c : paidOn,
				Source__c = 'Online Payment',
				Amount_Paid__c = amount,
				Payment_Id__c = paymentId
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
		MembershipService.renew(new List<MembershipService.Renewal>{ renewal }, true);
	}
}
