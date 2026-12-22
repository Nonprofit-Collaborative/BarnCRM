/**
 * Keeps scheduled Backup Sets in the hands of people with Manage BarnCRM Settings. A scheduled
 * set runs as the nightly jobs' user and saves what that user can see, so anyone who could
 * schedule one, or change what a scheduled one includes, could have records copied that they
 * cannot open themselves. Run by the Core trigger dispatcher through the registry row
 * `Backup_Set_Schedule_Access`, which always runs, so the API and a data load are covered as
 * well as the panels. Taking a schedule off needs no permission, and a set run by hand is not
 * touched: it reads as the person running it.
 */
public with sharing class BackupScheduleGuard extends TriggerHandler {
	public BackupScheduleGuard() {
		return;
	}

	public override String getName() {
		return 'BackupScheduleGuard';
	}

	public override void beforeInsert() {
		check(null);
	}

	public override void beforeUpdate() {
		check(oldRecordsById());
	}

	/** A set out of the Recycle Bin would run again tonight, so it counts as scheduling it. */
	public override void afterUndelete() {
		check(null);
	}

	private void check(Map<Id, SObject> before) {
		for (Saved_Query__c query : (List<Saved_Query__c>) newRecords()) {
			String stored = before == null ? null : ((Saved_Query__c) before.get(query.Id)).Query_JSON__c;
			String refusal = refusal(stored, query.Query_JSON__c);
			if (refusal != null) {
				query.addError(refusal);
			}
		}
	}

	/**
	 * Why the running user may not write `afterJson` over `beforeJson` (null for a new query), or
	 * null when they may. Record Finder asks before it saves, so the person reads the reason.
	 */
	public static String refusal(String beforeJson, String afterJson) {
		return SavedQueryMarks.changesSchedule(beforeJson, afterJson) && !BarnCRMPermissions.canManageSettings()
			? BarnHelp.text('Core', 'Core_Find_ErrorScheduledSet')
			: null;
	}
}
