/**
 * The seam a module with public pages on a Salesforce Site uses (BarnCRM Form Builder's public
 * forms, Payments' receiver, Integration Builder's webhooks). Core's Org Checkup
 * (`PublicSiteChecks`) asks every installed, turned-on module that registers one in its catalog
 * row (`Extensions__c`), so one check covers every module's guest access and Core names no
 * module.
 */
@NamespaceAccessible
public interface PublicSiteExtension {
	/**
	 * The permission set, by API name, that each active Site's guest user needs for this module's
	 * public pages: never one that grants record access.
	 */
	String guestPermissionSet();

	/** Whether the module serves something public now (a published public form, a webhook recipe). */
	Boolean servesPublicPages();
}
