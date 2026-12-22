/**
 * The marks a saved Find query's document carries besides its query: the `backup` key that makes
 * it a Backup Set, with its schedule and destination inside. Pure JSON: nothing is read or
 * written here. Find keeps a set's mark when the query is saved again (`FindController`), and the
 * tool that runs the sets reads and writes the mark through these helpers.
 */
@NamespaceAccessible
public with sharing class SavedQueryMarks {
	/** The document key that makes a saved query a Backup Set. */
	@NamespaceAccessible
	public static final String BACKUP_KEY = 'backup';
	/** The document key that holds a saved query's archive rule (`ArchiveRules.KEY`). */
	private static final String ARCHIVE_KEY = 'archive';
	/** Inside the `backup` value: how often the set runs by itself. */
	private static final String SCHEDULE_KEY = 'schedule';

	/** Whether a query document carries the `backup` key. */
	@NamespaceAccessible
	public static Boolean isBackupSet(String queryJson) {
		try {
			return String.isNotBlank(queryJson) &&
				((Map<String, Object>) JSON.deserializeUntyped(queryJson)).containsKey(BACKUP_KEY);
		} catch (Exception notJson) {
			return false;
		}
	}

	/** The document with the `backup` key added. */
	@NamespaceAccessible
	public static String marked(String queryJson) {
		Map<String, Object> document = (Map<String, Object>) JSON.deserializeUntyped(queryJson);
		document.put(BACKUP_KEY, new Map<String, Object>{ 'version' => 1 });
		return JSON.serialize(document);
	}

	/** The document with the stored document's `backup` key kept, schedule and all. */
	@NamespaceAccessible
	public static String marked(String queryJson, String storedJson) {
		Map<String, Object> document = (Map<String, Object>) JSON.deserializeUntyped(queryJson);
		Map<String, Object> stored = (Map<String, Object>) JSON.deserializeUntyped(storedJson);
		document.put(BACKUP_KEY, backupOf(stored));
		return JSON.serialize(document);
	}

	/** The document's `backup` value, version 1, or a new one when it has none. */
	@NamespaceAccessible
	public static Map<String, Object> backupOf(Map<String, Object> document) {
		Object backup = document.get(BACKUP_KEY);
		Map<String, Object> result = backup instanceof Map<String, Object>
			? (Map<String, Object>) backup
			: new Map<String, Object>();
		result.put('version', 1);
		return result;
	}

	/**
	 * Whether writing `afterJson` over `beforeJson` (null for a new record) schedules a Backup Set
	 * or changes anything about one that is scheduled: its query, its days or where it saves.
	 * Taking the schedule off is no such change, and neither is an archive rule, which has its own
	 * permission and shares the document.
	 */
	public static Boolean changesSchedule(String beforeJson, String afterJson) {
		String after = scheduledPart(afterJson);
		// equals, because Apex != ignores letter case, which a filter value may not.
		return after != null && !after.equals(scheduledPart(beforeJson));
	}

	/** The document without its archive rule, or null when no schedule starts it. */
	private static String scheduledPart(String queryJson) {
		if (!isBackupSet(queryJson)) {
			return null;
		}
		Map<String, Object> document = (Map<String, Object>) JSON.deserializeUntyped(queryJson);
		if (backupOf(document).get(SCHEDULE_KEY) == null) {
			return null;
		}
		document.remove(ARCHIVE_KEY);
		return JSON.serialize(document);
	}
}
