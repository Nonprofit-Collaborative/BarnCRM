/**
 * Grants at a Glance: the card Grants adds to Core's Account and Contact record pages through
 * the record glance seam, so staff see a funder's open grants, what it granted this fiscal
 * year and the next deadline without opening BarnCRM Grants.
 *
 * An account is matched as the grant's Funder and a contact as its Funder Contact. The figures
 * are read from the grants themselves with the viewer's own access, so they are what a grants
 * report shows. A viewer who cannot read grants, and a record with no grants, gets no card.
 */
@NamespaceAccessible
public with sharing class FundersRecordGlanceExtension implements RecordGlanceExtension {
	private static final Set<String> DECIDED = new Set<String>{ 'Awarded', 'Declined' };
	private static final String AWARDED = 'Awarded';

	@NamespaceAccessible
	public FundersRecordGlanceExtension() {
		// Built by name from Core (RecordGlanceExtensions), so it needs a public constructor.
	}

	public RecordGlance.Card glance(Id recordId) {
		if (recordId == null || !Schema.SObjectType.Grant__c.isAccessible()) {
			return null;
		}
		Schema.SObjectType objectType = recordId.getSObjectType();
		String matchField;
		if (objectType == Account.SObjectType) {
			matchField = Schema.SObjectType.Grant__c.fields.Funder__c.getName();
		} else if (objectType == Contact.SObjectType) {
			matchField = Schema.SObjectType.Grant__c.fields.Funder_Contact__c.getName();
		} else {
			return null;
		}
		List<Grant__c> grants;
		try {
			grants = Database.queryWithBinds(
				'SELECT Stage__c, Amount_Awarded__c, Decision_Date__c, Application_Deadline__c FROM Grant__c' +
					' WHERE ' +
					matchField +
					' = :recordId AND (Stage__c NOT IN :decided OR Decision_Date__c = THIS_FISCAL_YEAR)' +
					' ORDER BY Application_Deadline__c ASC NULLS LAST LIMIT 2000',
				new Map<String, Object>{ 'recordId' => recordId, 'decided' => DECIDED },
				AccessLevel.USER_MODE
			);
		} catch (QueryException noAccess) {
			// The viewer cannot read the grant fields: no card, rather than an error.
			return null;
		}
		return grants.isEmpty() ? null : card(grants);
	}

	@TestVisible
	private static RecordGlance.Card card(List<Grant__c> grants) {
		Integer open = 0;
		Decimal granted = 0;
		Date nextDeadline;
		for (Grant__c grant : grants) {
			if (!DECIDED.contains(grant.Stage__c)) {
				open++;
				Date deadline = grant.Application_Deadline__c;
				if (nextDeadline == null && deadline != null && deadline >= Date.today()) {
					nextDeadline = grant.Application_Deadline__c;
				}
			} else if (grant.Stage__c == AWARDED && grant.Amount_Awarded__c != null) {
				granted += grant.Amount_Awarded__c;
			}
		}
		if (open == 0 && granted == 0) {
			// Only grants declined this year: nothing worth a card.
			return null;
		}
		return new RecordGlance.Card('funders', BarnHelp.text('Funders', 'Funders_Glance_Title'), 'custom:custom8')
			.addNumber(BarnHelp.text('Funders', 'Funders_Glance_Open'), open)
			.addCurrency(BarnHelp.text('Funders', 'Funders_Glance_GrantedThisYear'), granted)
			.addDate(BarnHelp.text('Funders', 'Funders_Glance_NextDeadline'), nextDeadline);
	}
}
