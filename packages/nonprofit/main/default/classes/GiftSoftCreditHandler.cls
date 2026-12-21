/**
 * Keeps a gift's automatic soft credits right.
 *
 * Registered on Gift with execution order 30, so it runs after the gift's own rules have settled
 * the donor, the amount, and the status it is going to save with.
 *
 * It runs after insert, after update when the donor, the amount, or the status changed, before
 * delete, and after undelete. Nothing else moves an automatic credit, and nothing here ever
 * touches a credit a person entered.
 */
@NamespaceAccessible
public with sharing class GiftSoftCreditHandler extends TriggerHandler {
	@NamespaceAccessible
	public GiftSoftCreditHandler() {
		return;
	}

	public override void afterInsert() {
		SoftCreditService.createHouseholdMemberCredits(asGifts(newRecords()));
	}

	public override void afterUpdate() {
		Map<Id, SObject> priorById = oldRecordsById();
		if (newRecords() == null || priorById == null) {
			return;
		}
		List<Gift__c> changed = new List<Gift__c>();
		for (Gift__c gift : asGifts(newRecords())) {
			Gift__c prior = (Gift__c) priorById.get(gift.Id);
			if (prior == null || recognitionChanged(gift, prior)) {
				changed.add(gift);
			}
		}
		SoftCreditService.createHouseholdMemberCredits(changed);
	}

	public override void beforeDelete() {
		Map<Id, SObject> priorById = oldRecordsById();
		if (priorById == null || priorById.isEmpty()) {
			return;
		}
		SoftCreditService.removeAutomaticCredits(priorById.keySet());
	}

	/**
	 * The delete removed the automatic credits on their own before the gift, so the undelete
	 * brings back only the credits a person entered. The automatic ones are worked out again from
	 * the household as it stands now; the recompute compares with what exists, so nothing is
	 * credited twice.
	 */
	public override void afterUndelete() {
		SoftCreditService.createHouseholdMemberCredits(asGifts(newRecords()));
	}

	private static Boolean recognitionChanged(Gift__c gift, Gift__c prior) {
		return gift.Donor_Contact__c != prior.Donor_Contact__c ||
			gift.Donor_Account__c != prior.Donor_Account__c ||
			gift.Amount__c != prior.Amount__c ||
			gift.Status__c != prior.Status__c;
	}

	private static List<Gift__c> asGifts(List<SObject> records) {
		List<Gift__c> gifts = new List<Gift__c>();
		if (records == null) {
			return gifts;
		}
		for (SObject record : records) {
			gifts.add((Gift__c) record);
		}
		return gifts;
	}
}
