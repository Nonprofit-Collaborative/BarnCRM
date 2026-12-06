/**
 * Membership at a Glance: the card Memberships adds to Core's Contact and Account record pages
 * through the record glance seam, so staff see the level, status and end date of a person's or
 * organization's membership without opening BarnCRM Memberships.
 *
 * It reads the membership terms themselves (a Contact's own, or an Account's), with the viewer's
 * own access: the current term when there is one, otherwise the latest. Someone who cannot read
 * terms, and a record with no term, gets no card. Nothing is copied or counted ahead.
 */
@NamespaceAccessible
public with sharing class MembershipsRecordGlanceExtension implements RecordGlanceExtension {
	@NamespaceAccessible
	public MembershipsRecordGlanceExtension() {
		// Built by name from Core (RecordGlanceExtensions), so it needs a public constructor.
	}

	public RecordGlance.Card glance(Id recordId) {
		if (recordId == null || !Schema.SObjectType.Membership_Term__c.isAccessible()) {
			return null;
		}
		Schema.SObjectType objectType = recordId.getSObjectType();
		List<Membership_Term__c> terms;
		try {
			if (objectType == Contact.SObjectType) {
				terms = [
					SELECT Level__r.Name, Status__c, End_Date__c, Is_Active__c
					FROM Membership_Term__c
					WHERE Contact__c = :recordId
					WITH USER_MODE
					ORDER BY Start_Date__c DESC NULLS LAST, CreatedDate DESC
					LIMIT 20
				];
			} else if (objectType == Account.SObjectType) {
				terms = [
					SELECT Level__r.Name, Status__c, End_Date__c, Is_Active__c
					FROM Membership_Term__c
					WHERE Account__c = :recordId
					WITH USER_MODE
					ORDER BY Start_Date__c DESC NULLS LAST, CreatedDate DESC
					LIMIT 20
				];
			}
		} catch (QueryException noAccess) {
			// The viewer cannot read the membership fields: no card, rather than an error.
			return null;
		}
		return terms == null || terms.isEmpty() ? null : card(chosen(terms));
	}

	/** The current term when there is one, otherwise the latest. */
	@TestVisible
	private static Membership_Term__c chosen(List<Membership_Term__c> newestFirst) {
		for (Membership_Term__c term : newestFirst) {
			if (term.Is_Active__c == true) {
				return term;
			}
		}
		return newestFirst[0];
	}

	private static RecordGlance.Card card(Membership_Term__c term) {
		return new RecordGlance.Card(
				'memberships',
				BarnHelp.text('Memberships', 'Memberships_Glance_Title'),
				'custom:custom45'
			)
			.addText(Membership_Term__c.Level__c.getDescribe().getLabel(), term.Level__r?.Name)
			.addText(Membership_Term__c.Status__c.getDescribe().getLabel(), statusLabel(term.Status__c))
			.addDate(Membership_Term__c.End_Date__c.getDescribe().getLabel(), term.End_Date__c);
	}

	/** The status as the viewer's language shows it. */
	private static String statusLabel(String value) {
		for (Schema.PicklistEntry entry : Membership_Term__c.Status__c.getDescribe().getPicklistValues()) {
			if (entry.getValue() == value) {
				return entry.getLabel();
			}
		}
		return value;
	}
}
