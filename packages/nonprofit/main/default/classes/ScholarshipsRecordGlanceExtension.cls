/**
 * Scholarships at a Glance: the card Scholarships adds to Core's Contact and Account record
 * pages through the record glance seam, so staff see a recipient's awards without opening
 * BarnCRM Scholarships: how many they hold (Accepted or Active), the amount awarded and the
 * amount paid on awards not declined or cancelled.
 *
 * A contact is matched as the award's recipient and an account as its Recipient Organization.
 * The figures are read from the awards with the viewer's own access, so they are what an awards
 * report shows. A viewer who cannot read awards, and a record with none, gets no card.
 */
@NamespaceAccessible
public with sharing class ScholarshipsRecordGlanceExtension implements RecordGlanceExtension {
	private static final Set<String> HELD = new Set<String>{ 'Accepted', 'Active' };

	@NamespaceAccessible
	public ScholarshipsRecordGlanceExtension() {
		// Built by name from Core (RecordGlanceExtensions), so it needs a public constructor.
	}

	public RecordGlance.Card glance(Id recordId) {
		if (recordId == null || !Schema.SObjectType.Award__c.isAccessible()) {
			return null;
		}
		Schema.SObjectType objectType = recordId.getSObjectType();
		List<Award__c> awards;
		try {
			if (objectType == Contact.SObjectType) {
				awards = [
					SELECT Status__c, Amount__c, Paid_Amount__c
					FROM Award__c
					WHERE Contact__c = :recordId AND Status__c NOT IN :ScholarshipAwards.CLOSED
					WITH USER_MODE
					LIMIT 2000
				];
			} else if (objectType == Account.SObjectType) {
				awards = [
					SELECT Status__c, Amount__c, Paid_Amount__c
					FROM Award__c
					WHERE Organization__c = :recordId AND Status__c NOT IN :ScholarshipAwards.CLOSED
					WITH USER_MODE
					LIMIT 2000
				];
			}
		} catch (QueryException noAccess) {
			// The viewer cannot read the award fields: no card, rather than an error.
			return null;
		}
		return awards == null || awards.isEmpty() ? null : card(awards);
	}

	private static RecordGlance.Card card(List<Award__c> awards) {
		Integer heldCount = 0;
		Decimal awarded = 0;
		Decimal paid = 0;
		for (Award__c award : awards) {
			if (HELD.contains(award.Status__c)) {
				heldCount++;
			}
			awarded += award.Amount__c == null ? 0 : award.Amount__c;
			paid += award.Paid_Amount__c == null ? 0 : award.Paid_Amount__c;
		}
		return new RecordGlance.Card(
				'scholarships',
				BarnHelp.text('Scholarships', 'Scholarships_Glance_Title'),
				'custom:custom51'
			)
			.addNumber(BarnHelp.text('Scholarships', 'Scholarships_Glance_Held'), heldCount)
			.addCurrency(BarnHelp.text('Scholarships', 'Scholarships_Glance_Awarded'), awarded)
			.addCurrency(BarnHelp.text('Scholarships', 'Scholarships_Glance_Paid'), paid);
	}
}
