/**
 * Record-level rules for Scheduled_Payment__c, run by the Core trigger dispatcher through the
 * Automation Registry row `Installment_Protection`.
 *
 * An installment a gift has been received against is part of the giving history, so it is
 * not deleted. Staff mark it Skipped instead.
 */
@NamespaceAccessible
public with sharing class InstallmentTriggerHandler extends TriggerHandler {
	@NamespaceAccessible
	public InstallmentTriggerHandler() {
		return;
	}

	public override void beforeDelete() {
		onBeforeDelete((List<Scheduled_Payment__c>) oldRecords());
	}

	@TestVisible
	private void onBeforeDelete(List<Scheduled_Payment__c> installments) {
		Map<Id, Integer> giftCounts = new InstallmentSelector()
			.countGifts(new Map<Id, Scheduled_Payment__c>(installments).keySet());
		for (Scheduled_Payment__c installment : installments) {
			Integer gifts = giftCounts.get(installment.Id);
			Boolean paid =
				(gifts != null && gifts > 0) || (installment.Paid_Amount__c != null && installment.Paid_Amount__c != 0);
			if (paid) {
				installment.addError(BarnHelp.text('Giving', 'Giving_Installment_DeleteBlocked'));
			}
		}
	}
}
