/**
 * Portal Builder's pass of the nightly Record Cleanup (owner decision P-03): sign-in sessions that are over, once more than 30 days old (a fixed period, no
 * setting). A session is over when it Ended, passed its Expires time, or never became Active
 * and its emailed code has expired (a sign-in left half way). An Active session still within
 * its Expires time is kept, whatever its age.
 *
 * The sign-in limits count only the last hour's sessions (`PortalAuth.withinLimits`), so a
 * cleanup that never touches a session under 30 days old leaves them unchanged.
 *
 * `without sharing` and system mode, like Core's `RecordRetentionBatch` that calls it: the run
 * works for the organization, not for what whoever scheduled it can see (Without Sharing
 * Register, Portal Builder). Registered in the Portal catalog row's `Extensions__c`.
 */
@NamespaceAccessible
public without sharing class PortalSessionCleanup implements RecordCleanupExtension {
	/** How long a finished session is kept, in days. */
	@TestVisible
	private static final Integer KEEP_DAYS = 30;

	@NamespaceAccessible
	public PortalSessionCleanup() {
		// Built by name from Core (ModuleExtensions), so it needs a public constructor.
	}

	public Database.QueryLocator expiredRecords() {
		Datetime now = Datetime.now();
		return Database.getQueryLocatorWithBinds(
			'SELECT Id FROM Portal_Session__c WHERE CreatedDate < :cutoff AND (Stage__c = :ended' +
				' OR Expires__c < :now OR (Stage__c != :active AND Code_Expires__c < :now))' +
				' ORDER BY CreatedDate',
			new Map<String, Object>{
				'cutoff' => now.addDays(-KEEP_DAYS),
				'now' => now,
				'ended' => PortalAuth.STAGE_ENDED,
				'active' => PortalAuth.STAGE_ACTIVE
			},
			AccessLevel.SYSTEM_MODE
		);
	}
}
