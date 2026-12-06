/**
 * Received grant payments recorded as Fundraising gifts. The received-payment rule
 * (`GrantPaymentReceivedHandler`) tells Fundraising's `IncomeGifts`, built by name so Grants
 * never depends on Fundraising, about each payment that is Received (its amount and received
 * date, kept in step), and about each that leaves Received or is deleted, whose gift goes too.
 * Without Fundraising nothing happens; Fundraising's own setting decides whether grant payments
 * are recorded as gifts.
 *
 * The gift is the funder's, with the payment method Grant, booked to the grant's fund when the
 * grant names one. The grant is read in system mode for its funder and fund, as the ledger rule
 * reads it; the gift is written as the person, so it needs their Fundraising access.
 */
public with sharing class GrantIncomeGifts {
	private static final String CONTEXT = 'GrantIncomeGifts';

	/** Stands in for Fundraising in tests that check what Grants tells it. */
	@TestVisible
	private static Callable giftsForTest;

	/**
	 * @param payments the payments saved, or being deleted
	 * @param oldById their saved versions on update, else null
	 * @param deleting true when the payments are being deleted
	 */
	public static void sync(List<Grant_Payment__c> payments, Map<Id, Grant_Payment__c> oldById, Boolean deleting) {
		List<Grant_Payment__c> received = new List<Grant_Payment__c>();
		List<Grant_Payment__c> gone = new List<Grant_Payment__c>();
		for (Grant_Payment__c payment : payments) {
			Grant_Payment__c old = oldById?.get(payment.Id);
			Boolean isReceived = payment.Status__c == GrantPaymentService.STATUS_RECEIVED;
			if (!deleting && isReceived) {
				received.add(payment);
			} else if (deleting ? isReceived : old?.Status__c == GrantPaymentService.STATUS_RECEIVED) {
				gone.add(payment);
			}
		}
		if (received.isEmpty() && gone.isEmpty()) {
			return;
		}
		Callable gifts = giftsForTest != null
			? giftsForTest
			: (Callable) NamespaceUtil.build('IncomeGifts', Callable.class, CONTEXT);
		if (gifts == null) {
			return;
		}
		try {
			List<Object> told = new List<Object>();
			for (Grant_Payment__c payment : gone) {
				told.add(new Map<String, Object>{ 'source' => 'Grants', 'key' => payment.Id, 'status' => 'Removed' });
			}
			Map<Id, Grant__c> grants = grantsOf(received);
			for (Grant_Payment__c payment : received) {
				Grant__c grant = grants.get(payment.Grant__c);
				told.add(
					new Map<String, Object>{
						'source' => 'Grants',
						'key' => payment.Id,
						'status' => 'Paid',
						'amount' => payment.Amount__c,
						'giftDate' => payment.Received_Date__c,
						'accountId' => grant?.Funder__c,
						'paymentMethod' => 'Grant',
						'paymentReference' => payment.Name,
						'fundId' => grant?.Fund_Id__c,
						'sourceRecordId' => payment.Id
					}
				);
			}
			gifts.call('record', new Map<String, Object>{ 'gifts' => told });
		} catch (Exception failed) {
			ErrorLogger.log(failed, CONTEXT);
		}
	}

	private static Map<Id, Grant__c> grantsOf(List<Grant_Payment__c> payments) {
		Set<Id> grantIds = new Set<Id>();
		for (Grant_Payment__c payment : payments) {
			grantIds.add(payment.Grant__c);
		}
		return new Map<Id, Grant__c>(
			[
				SELECT Id, Funder__c, Fund_Id__c
				FROM Grant__c
				WHERE Id IN :grantIds
				WITH SYSTEM_MODE
			]
		);
	}
}
