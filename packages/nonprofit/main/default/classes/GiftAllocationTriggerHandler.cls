/**
 * Record-level rules for Gift_Allocation__c: the amount and percent are kept in step, and no
 * save may leave a gift over-allocated or under-allocated.
 */
@NamespaceAccessible
public with sharing class GiftAllocationTriggerHandler extends TriggerHandler {
	@NamespaceAccessible
	public GiftAllocationTriggerHandler() {
		return;
	}

	public override String getName() {
		return 'GiftAllocationTriggerHandler';
	}

	public override void beforeInsert() {
		GiftService.applyAmountAndPercent((List<Gift_Allocation__c>) newRecords(), null);
	}

	public override void beforeUpdate() {
		GiftService.applyAmountAndPercent(
			(List<Gift_Allocation__c>) newRecords(),
			(Map<Id, Gift_Allocation__c>) oldRecordsById()
		);
	}

	public override void afterInsert() {
		check((List<Gift_Allocation__c>) newRecords());
	}

	/** Only a row whose amount or gift moved can change what a gift adds up to. */
	public override void afterUpdate() {
		Map<Id, SObject> priorById = oldRecordsById();
		List<Gift_Allocation__c> moved = new List<Gift_Allocation__c>();
		for (Gift_Allocation__c allocation : (List<Gift_Allocation__c>) newRecords()) {
			Gift_Allocation__c prior = priorById == null ? null : (Gift_Allocation__c) priorById.get(allocation.Id);
			if (prior == null || prior.Amount__c != allocation.Amount__c || prior.Gift__c != allocation.Gift__c) {
				moved.add(allocation);
			}
		}
		if (!moved.isEmpty()) {
			check(moved);
		}
	}

	public override void afterDelete() {
		check((List<Gift_Allocation__c>) oldRecords());
	}

	public override void afterUndelete() {
		check((List<Gift_Allocation__c>) newRecords());
	}

	/**
	 * The gifts these allocations belong to must still add up. The message goes on every
	 * allocation of the gift that is in this save, so the person sees it against the row they
	 * were editing.
	 */
	private void check(List<Gift_Allocation__c> allocations) {
		// Edit Funds checks the finished split itself, after its last statement.
		if (GiftService.deferAllocationTotalCheck) {
			return;
		}
		Set<Id> giftIds = new Set<Id>();
		for (Gift_Allocation__c allocation : allocations) {
			if (allocation.Gift__c != null) {
				giftIds.add(allocation.Gift__c);
			}
		}

		Map<Id, String> problems = GiftService.validateAllocations(giftIds);
		if (problems.isEmpty()) {
			return;
		}
		for (Gift_Allocation__c allocation : allocations) {
			String problem = problems.get(allocation.Gift__c);
			if (problem != null) {
				allocation.addError(problem);
			}
		}
	}
}
