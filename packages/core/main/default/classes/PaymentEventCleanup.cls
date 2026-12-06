/**
 * Payments' pass of the nightly Record Cleanup (owner decision P-03): processed events older than Days to Keep Payment Events (default 365, 30 to 3650).
 * Processed means Applied, Ignored, Rejected or Failed: no job reads those again
 * (`PaymentEventProcessor` takes only Received ones, and marks a failed run Failed so it is not
 * taken up again). A Received event is never deleted, whatever its age.
 *
 * The receiver's hourly cap counts only the last hour's events (`PaymentWebhookRest`), and the
 * shortest period is 30 days, so the cleanup never changes what it counts.
 *
 * `without sharing` and system mode, like Core's `RecordRetentionBatch` that calls it: events are
 * Private, and the run works for the organization, not for what whoever scheduled it can see
 * (Without Sharing Register, Payments). Registered in the Payments catalog row's `Extensions__c`.
 */
@NamespaceAccessible
public without sharing class PaymentEventCleanup implements RecordCleanupExtension {
	/** The setting's Setting Definition name. */
	public static final String SETTING = 'Payments_Event_Retention_Days';
	/** The shipped default, for a setting that cannot be read. */
	private static final Integer DEFAULT_DAYS = 365;
	/** The statuses no job reads again. */
	@TestVisible
	private static final List<String> PROCESSED = new List<String>{ 'Applied', 'Ignored', 'Rejected', 'Failed' };

	@NamespaceAccessible
	public PaymentEventCleanup() {
		// Built by name from Core (ModuleExtensions), so it needs a public constructor.
	}

	/** Days to Keep Payment Events: the org's value, or the default when blank or out of range. */
	public static Integer keepDays() {
		return ModuleSettings.integerValue(SETTING) ?? DEFAULT_DAYS;
	}

	public Database.QueryLocator expiredRecords() {
		return Database.getQueryLocatorWithBinds(
			'SELECT Id FROM Payment_Event__c WHERE Status__c IN :processed AND CreatedDate < :cutoff ORDER BY CreatedDate',
			new Map<String, Object>{ 'processed' => PROCESSED, 'cutoff' => Datetime.now().addDays(-keepDays()) },
			AccessLevel.SYSTEM_MODE
		);
	}
}
