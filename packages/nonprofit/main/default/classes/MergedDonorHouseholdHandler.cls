/**
 * Has the giving of a person who is merged away follow the person kept into their household
 * (`MergedDonorHouseholds`), whichever screen or tool started the merge.
 *
 * Registered on Contact and on Account, for people stored as accounts, ahead of Core's own
 * upkeep: that removes the household memberships of the person being deleted, and which gifts
 * counted in their household is read from them first.
 */
@NamespaceAccessible
public with sharing class MergedDonorHouseholdHandler extends TriggerHandler {
	@NamespaceAccessible
	public MergedDonorHouseholdHandler() {
		return;
	}

	public override String getName() {
		return 'MergedDonorHouseholdHandler';
	}

	public override void beforeDelete() {
		MergedDonorHouseholds.note(oldRecords());
	}

	public override void afterDelete() {
		MergedDonorHouseholds.follow(oldRecords());
	}

	public override void afterUpdate() {
		// A contact's account is its household only in contact mode. Elsewhere a merge changes the
		// kept person's household through their memberships, before what is noted follows them.
		if (newRecords()[0].getSObjectType() == Contact.SObjectType && !HouseholdService.isJunctionMode()) {
			MergedDonorHouseholds.followAgain((List<Contact>) newRecords(), (Map<Id, Contact>) oldRecordsById());
		}
	}
}
