/**
 * Stores and reads, for the running user, the release whose What's new notes they dismissed:
 * one `BarnCRM_State__c` row with `Kind__c` Seen, Name `WhatsNew:<UserId>`, the version in
 * `Value__c`.
 *
 * DOCUMENTED EXCEPTION to the user-mode DML rule, under the package's
 * system mode rule. The row lives on an object only
 * BarnCRM Admin can read, and every BarnCRM user, Read Only included, must be able to dismiss
 * the card.
 *
 * The conditions of the package's system mode rule are met here:
 *
 * - The write is the running user's own row, reached only from their own Dismiss
 *   (`WhatsNewController.dismiss`); no row of any other user is read or written.
 * - The value is the current version `WhatsNewController` computed from the shipped Release
 *   Note records. No user-typed text reaches it, and the query binds only the user's own key.
 * - Only `Value__c` on that row is written. Nothing else is elevated.
 */
public without sharing class WhatsNewSeenWriter {
	private static final String PREFIX = 'WhatsNew:';

	public static void markSeen(String version) {
		BarnCRM_State__c row = ownRow();
		if (row == null) {
			row = new BarnCRM_State__c(Name = PREFIX + UserInfo.getUserId(), Kind__c = SettingsState.KIND_SEEN);
		}
		row.Value__c = SettingStore.toJson(version);
		Database.upsert(row, AccessLevel.SYSTEM_MODE);
	}

	/** The version the running user last dismissed, or null when they never have. */
	public static String lastSeen() {
		BarnCRM_State__c row = ownRow();
		Object version = row == null ? null : SettingStore.parse(row.Value__c);
		return version == null ? null : String.valueOf(version);
	}

	private static BarnCRM_State__c ownRow() {
		String name = PREFIX + UserInfo.getUserId();
		List<BarnCRM_State__c> rows = [
			SELECT Id, Value__c
			FROM BarnCRM_State__c
			WHERE Kind__c = :SettingsState.KIND_SEEN AND Name = :name
			WITH SYSTEM_MODE
			LIMIT 1
		];
		return rows.isEmpty() ? null : rows[0];
	}
}
