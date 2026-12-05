/**
 * Org Optimizer's pass of the nightly Record Cleanup: saved Field Utilization counts older
 * than Days to Keep Field Utilization (default 730, 90 to 3650; a value outside that range is
 * read as the nearest end).
 *
 * `without sharing` and system mode, like Core's `RecordRetentionBatch` that calls it: the run
 * works for the organization, not for what whoever scheduled it can see. Registered in the
 * Org Optimizer catalog row's `Extensions__c`.
 */
@NamespaceAccessible
public without sharing class FieldUtilizationCleanup implements RecordCleanupExtension {
	/** The setting's key. */
	public static final String SETTING = 'Field_Utilization_Retention_Days__c';

	@NamespaceAccessible
	public FieldUtilizationCleanup() {
		// Built by name from Core (ModuleExtensions), so it needs a public constructor.
	}

	/** Days to Keep Field Utilization: the org's value, or the default when blank, held in range. */
	public static Integer keepDays() {
		return DataJobs.wholeNumberSetting(SETTING, 730, 90, 3650);
	}

	public Database.QueryLocator expiredRecords() {
		return Database.getQueryLocatorWithBinds(
			'SELECT Id FROM Field_Utilization_Snapshot__c WHERE Taken_At__c < :cutoff ORDER BY Taken_At__c',
			new Map<String, Object>{ 'cutoff' => Datetime.now().addDays(-keepDays()) },
			AccessLevel.SYSTEM_MODE
		);
	}
}
