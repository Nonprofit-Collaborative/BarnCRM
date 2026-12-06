/**
 * Grants' document template kind for Core's template store (`DocumentTemplateProvider`): the
 * funder report, any number active, changed by a Grants Admin, who keeps the other Grants setup
 * lists (the checklist items) too.
 *
 * `@NamespaceAccessible`, public, with a public no-argument constructor, because Core builds it
 * by name from the module catalog row.
 */
@NamespaceAccessible
public with sharing class FundersDocumentTemplates implements DocumentTemplateProvider {
	public static final String KIND_FUNDER_REPORT = 'Funder report';
	public static final Set<String> KINDS = new Set<String>{ KIND_FUNDER_REPORT };

	@NamespaceAccessible
	public FundersDocumentTemplates() {
		return;
	}

	public Set<String> kinds() {
		return KINDS;
	}

	public Set<String> oneActiveKinds() {
		return new Set<String>();
	}

	public Boolean canEdit(String kind) {
		return Schema.SObjectType.Grant_Checklist_Item__c.isUpdateable();
	}
}
