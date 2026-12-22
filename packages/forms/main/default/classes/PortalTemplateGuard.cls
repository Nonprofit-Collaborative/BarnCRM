/**
 * Keeps a portal from opening what its author cannot see. A portal reads and writes in system
 * mode for the people who sign in, so its template is checked against the saving person's own
 * access whenever it could start to matter: when the template is saved, and when the portal is
 * made Active. Run by the Core trigger dispatcher through the registry row
 * `Portal_Template_Access`, which always runs, so the record page, the API and a data load are
 * all covered. A portal saved earlier is not checked until one of the two happens.
 *
 * A template that cannot be read has nothing to check it against, so it may be kept as a draft
 * on an Inactive portal and never on an Active one.
 */
@NamespaceAccessible
public with sharing class PortalTemplateGuard extends TriggerHandler {
	@NamespaceAccessible
	public PortalTemplateGuard() {
		return;
	}

	public override String getName() {
		return 'PortalTemplateGuard';
	}

	public override void beforeInsert() {
		check((List<Portal__c>) newRecords(), null);
	}

	public override void beforeUpdate() {
		check((List<Portal__c>) newRecords(), oldRecordsById());
	}

	private static void check(List<Portal__c> portals, Map<Id, SObject> before) {
		for (Portal__c portal : portals) {
			Portal__c old = before == null ? null : (Portal__c) before.get(portal.Id);
			if (String.isBlank(portal.Template__c) || !needsCheck(portal, old)) {
				continue;
			}
			String refusal = refusalFor(portal);
			if (refusal != null) {
				portal.addError(refusal);
			}
		}
	}

	private static Boolean needsCheck(Portal__c portal, Portal__c old) {
		// equals, because Apex != ignores letter case, which a where value does not.
		return old == null || !portal.Template__c.equals(old.Template__c) || (isActive(portal) && !isActive(old));
	}

	private static Boolean isActive(Portal__c portal) {
		return portal.Status__c == PortalAuth.STATUS_ACTIVE;
	}

	/** Why the running user may not save this portal's template, or null when they may. */
	private static String refusalFor(Portal__c portal) {
		try {
			List<String> gaps = PortalTemplate.parseForSaving(portal.Template__c).accessGaps();
			return gaps.isEmpty()
				? null
				: BarnHelp.text('Portal', 'Portal_Save_NoAccess', new List<Object>{ String.join(gaps, '; ') });
		} catch (PortalTemplate.TemplateException broken) {
			return isActive(portal)
				? BarnHelp.text('Portal', 'Portal_Save_BrokenTemplate', new List<Object>{ broken.getMessage() })
				: null;
		}
	}
}
