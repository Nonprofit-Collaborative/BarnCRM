/**
 * The posting and closed period lock on allocations: the funds of a gift in the
 * books stay what the books hold. Always Runs, like the gift lock it belongs to.
 */
@NamespaceAccessible
public with sharing class GiftAllocationPostingLockHandler extends TriggerHandler {
	@NamespaceAccessible
	public GiftAllocationPostingLockHandler() {
		return;
	}

	public override String getName() {
		return 'GiftAllocationPostingLockHandler';
	}

	public override void beforeInsert() {
		GiftPostingLock.enforceOnAllocations(
			(List<Gift_Allocation__c>) newRecords(),
			null,
			BarnHelp.text('Giving', 'Giving_Posting_OverrideAllocationAdded')
		);
	}

	public override void beforeUpdate() {
		GiftPostingLock.enforceOnAllocations(
			(List<Gift_Allocation__c>) newRecords(),
			(Map<Id, Gift_Allocation__c>) oldRecordsById(),
			BarnHelp.text('Giving', 'Giving_Posting_OverrideAllocationChanged')
		);
	}

	public override void beforeDelete() {
		GiftPostingLock.enforceOnAllocations(
			(List<Gift_Allocation__c>) oldRecords(),
			null,
			BarnHelp.text('Giving', 'Giving_Posting_OverrideAllocationDeleted')
		);
	}

	/** A restored allocation is an allocation added to its gift. */
	public override void afterUndelete() {
		GiftPostingLock.enforceOnAllocations(
			(List<Gift_Allocation__c>) newRecords(),
			null,
			BarnHelp.text('Giving', 'Giving_Posting_OverrideAllocationRestored')
		);
	}
}
