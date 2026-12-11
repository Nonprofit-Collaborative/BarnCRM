/**
 * Online dues recorded as Fundraising gifts. After the listener applies Payments' reports, each
 * term a payment made (its Payment ID), Paid or Refunded, is told to Fundraising's `IncomeGifts`,
 * built by name, so Memberships never depends on Fundraising; without it nothing happens.
 * Fundraising's own setting decides whether dues are recorded as gifts.
 *
 * The gift is the member's: the household or organization when the term has one, else the
 * person. Its identifier goes on the term's Gift ID, so the nightly renewal from gifts never
 * renews from the same dues again. Acts for the organization in system mode, as the listener does.
 */
public with sharing class MembershipIncomeGifts {
	private static final String CONTEXT = 'MembershipIncomeGifts';

	/** Stands in for Fundraising in tests, since it is not in this package's org. */
	@TestVisible
	private static Callable giftsForTest;

	/** Tells Fundraising about each term's dues among these reports. */
	public static void record(List<Map<String, Object>> payments) {
		Callable gifts = giftsForTest != null
			? giftsForTest
			: (Callable) NamespaceUtil.build('IncomeGifts', Callable.class, CONTEXT);
		Map<String, Map<String, Object>> byPayment = new Map<String, Map<String, Object>>();
		for (Map<String, Object> payment : payments) {
			String status = String.valueOf(payment?.get('status'));
			if ((status == 'Paid' || status == 'Refunded') && payment.get('paymentId') != null) {
				byPayment.put(String.valueOf(payment.get('paymentId')), payment);
			}
		}
		if (gifts == null || byPayment.isEmpty()) {
			return;
		}
		try {
			List<Membership_Term__c> terms = [
				SELECT Id, Contact__c, Account__c, Gift_Id__c, Payment_Id__c
				FROM Membership_Term__c
				WHERE Payment_Id__c IN :byPayment.keySet()
				WITH SYSTEM_MODE
			];
			List<Object> told = new List<Object>();
			for (Membership_Term__c term : terms) {
				Map<String, Object> payment = byPayment.get(term.Payment_Id__c);
				told.add(
					new Map<String, Object>{
						'source' => 'Memberships',
						'key' => term.Payment_Id__c,
						'status' => String.valueOf(payment.get('status')),
						'amount' => payment.get('amount'),
						'amountRefunded' => payment.get('amountRefunded'),
						'giftDate' => payment.get('paidAt') instanceof Datetime
							? OrgDate.dateOf((Datetime) payment.get('paidAt'))
							: null,
						'contactId' => term.Account__c == null ? term.Contact__c : null,
						'accountId' => term.Account__c,
						'paymentMethod' => String.valueOf(payment.get('processor')) == 'Stripe' ? 'Card' : 'Other',
						'paymentReference' => term.Payment_Id__c,
						'sourceRecordId' => term.Id
					}
				);
			}
			if (told.isEmpty()) {
				return;
			}
			Object answered = gifts.call('record', new Map<String, Object>{ 'gifts' => told });
			Map<String, Id> giftIds = answered instanceof Map<String, Id> ? (Map<String, Id>) answered : null;
			List<Membership_Term__c> linked = new List<Membership_Term__c>();
			for (Membership_Term__c term : terms) {
				Id giftId = giftIds?.get(term.Payment_Id__c);
				if (giftId != null && term.Gift_Id__c == null) {
					linked.add(new Membership_Term__c(Id = term.Id, Gift_Id__c = giftId));
				}
			}
			update as system linked;
		} catch (Exception failed) {
			ErrorLogger.log(failed, CONTEXT);
		}
	}
}
