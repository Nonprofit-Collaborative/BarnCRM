/**
 * The Fundraising Settings page (admin guide fundraising-settings.md): which of its sections this
 * person may open in this org. Each section is one Fundraising setup tool, shown only to someone
 * the tool lets in, and each tool keeps its own server check. The four connections show only
 * where they apply: each record sync only in an org with the Salesforce object it copies to, and
 * Accounting Export in every org. Fundraising Home's setup tiles open the same sections.
 */
public with sharing class FundraisingSettingsController {
	public static final String RECEIPTS = 'receipts';
	public static final String DONOR_LEVELS = 'donorLevels';
	public static final String STEWARDSHIP = 'stewardship';
	public static final String ACCOUNTING_PERIODS = 'accountingPeriods';
	public static final String OPPORTUNITY_SYNC = 'opportunitySync';
	public static final String CAMPAIGN_SYNC = 'campaignSync';
	public static final String GIFT_TRANSACTION_SYNC = 'giftTransactionSync';
	public static final String ACCOUNTING_EXPORT = 'accountingExport';

	private static final String USE_OPPORTUNITY_SYNC = 'Use_Opportunity_Mirror';
	private static final String USE_GIFT_TRANSACTION_SYNC = 'Use_Gift_Transaction_Mirror';
	private static final String EXPORT_ACCOUNTING = 'Export_Accounting';

	/** The sections this person may open here, in the order the page shows them. */
	@AuraEnabled(cacheable=true)
	public static List<String> sections() {
		return available();
	}

	/** The same list, for Apex callers such as Fundraising Home. */
	public static List<String> available() {
		// The org-wide setup sections are for someone who manages BarnCRM Settings or holds
		// Fundraising Admin (the set that creates donor levels and plan templates). Without
		// Manage BarnCRM Settings each tool opens read-only.
		Boolean setup =
			BarnCRMPermissions.canManageSettings() ||
			Schema.SObjectType.Donor_Level__c.isCreateable() ||
			Schema.SObjectType.Stewardship_Plan_Template__c.isCreateable();
		List<String> names = new List<String>();
		if (Schema.SObjectType.Receipt__c.isAccessible()) {
			names.add(RECEIPTS);
		}
		if (setup && Schema.SObjectType.Donor_Level__c.isAccessible()) {
			names.add(DONOR_LEVELS);
		}
		if (setup && Schema.SObjectType.Stewardship_Plan_Template__c.isAccessible()) {
			names.add(STEWARDSHIP);
		}
		if (setup) {
			names.add(ACCOUNTING_PERIODS);
		}
		Boolean opportunitySync = FeatureManagement.checkPermission(USE_OPPORTUNITY_SYNC);
		Boolean giftTransactionSync = FeatureManagement.checkPermission(USE_GIFT_TRANSACTION_SYNC);
		if (opportunitySync && OpportunityMirrorService.isAvailable()) {
			names.add(OPPORTUNITY_SYNC);
		}
		if ((opportunitySync || giftTransactionSync) && CampaignSyncService.isAvailable()) {
			names.add(CAMPAIGN_SYNC);
		}
		if (giftTransactionSync && GiftTransactionMirrorService.isAvailable()) {
			names.add(GIFT_TRANSACTION_SYNC);
		}
		if (FeatureManagement.checkPermission(EXPORT_ACCOUNTING)) {
			names.add(ACCOUNTING_EXPORT);
		}
		return names;
	}
}
