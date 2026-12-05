/**
 * What erasing a person does to their memberships. Core finds
 * this class by name in the module catalog's `Extensions__c` and calls it inside the
 * erasure's own transaction. The terms are kept, as gifts are, so counts and history stand; what
 * the person or staff typed about them is cleared: the directory listing and the notes.
 */
@NamespaceAccessible
public with sharing class MembershipsErasureExtension implements PersonErasureExtension {
	@NamespaceAccessible
	public MembershipsErasureExtension() {
		return;
	}

	public Set<Schema.SObjectField> fieldsToKeep(Schema.SObjectType personType) {
		return new Set<Schema.SObjectField>();
	}

	public List<PersonErasure.Change> erase(Id personId) {
		// Rows are found in system mode, so a person with no memberships erases for any eraser;
		// only when there is something to clear must the eraser hold Memberships access.
		List<Membership_Term__c> terms = [
			SELECT Id
			FROM Membership_Term__c
			WHERE Contact__c = :personId OR Account__c = :personId
			WITH SYSTEM_MODE
		];
		List<PersonErasure.Change> changes = new List<PersonErasure.Change>();
		if (terms.isEmpty()) {
			return changes;
		}
		requireMembershipsAccess();
		List<Id> ids = new List<Id>();
		for (Membership_Term__c term : terms) {
			term.Directory_Opt_In__c = false;
			term.Directory_Location__c = null;
			term.Directory_Bio__c = null;
			term.Notes__c = null;
			ids.add(term.Id);
		}
		update as user terms;
		changes.add(
			new PersonErasure.Change(
				PersonErasure.CLEARED,
				Membership_Term__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getLabelPlural(),
				ids,
				new List<String>{ 'Directory_Opt_In__c', 'Directory_Location__c', 'Directory_Bio__c', 'Notes__c' }
			)
		);
		return changes;
	}

	/**
	 * Clearing needs edit on terms and their cleared fields. Without it the platform would refuse
	 * part way, with its own wording.
	 */
	private static void requireMembershipsAccess() {
		Boolean allowed =
			Schema.SObjectType.Membership_Term__c.isUpdateable() &&
			Schema.SObjectType.Membership_Term__c.fields.Notes__c.isUpdateable() &&
			Schema.SObjectType.Membership_Term__c.fields.Directory_Bio__c.isUpdateable();
		if (!allowed) {
			throw new PersonErasure.ErasureException(BarnHelp.text('Memberships', 'Memberships_Erase_NeedAccess'));
		}
	}
}
