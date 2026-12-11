/**
 * The org's run state: last runs, summaries, watermarks and setup markers. Not settings: nobody chooses them and they describe only this
 * org, so they are rows of `BarnCRM_State__c` with `Kind__c` State, Name the key, and the value in
 * `Value__c` as a JSON literal, written synchronously in system mode by BarnCRM code.
 *
 * A key's row is read the first time the key is asked for, once per transaction, and a key with
 * no row is remembered as such: only the keys a transaction uses are read, never every row with
 * its long value (P-06). A key that has no row reads as null.
 *
 * A module's keys are `Prefix.Name` (`moduleKey`), the prefix being its
 * catalog name (`BarnCRM_Module__mdt`). `lockOrCreate` gives a module a run lock on one row.
 */
@NamespaceAccessible
public without sharing class SettingsState {
	public static final String KIND_STATE = 'State';
	public static final String KIND_SEEN = 'Seen';
	private static final Integer NAME_LIMIT = 80;

	/**
	 * The Core run-state keys. A key here is saved as state, never as a setting, whoever saves
	 * it (SettingsService.saveBookkeeping).
	 */
	public static final Set<String> CORE_KEYS = new Set<String>{
		'Archived_Record_Count__c',
		'Error_Digest_Covered_Until__c',
		'Error_Digest_Last_Run__c',
		'Error_Digest_Last_Run_Summary__c',
		'Health_Check_Last_Result__c',
		'Health_Check_Last_Run__c',
		'Match_Keys_Filled__c',
		'Modules_Setup_Run__c',
		'Seasonal_Address_Last_Run__c',
		'Seasonal_Address_Last_Run_Summary__c',
		'Setup_Started_At__c',
		'Setup_Steps_Completed__c',
		'Setup_Steps_Skipped__c'
	};

	/** The Core keys that hold a date and time, in lower case (`coreValue`). */
	private static final Set<String> CORE_MOMENTS = new Set<String>{
		'error_digest_covered_until__c',
		'error_digest_last_run__c',
		'health_check_last_run__c',
		'seasonal_address_last_run__c',
		'setup_started_at__c'
	};
	private static final String CORE_COUNT = 'archived_record_count__c';
	private static final String CORE_FLAG = 'match_keys_filled__c';

	/** The rows read so far, by normalized key. */
	private static Map<String, BarnCRM_State__c> rowsByKey = new Map<String, BarnCRM_State__c>();
	/** Every normalized key already looked for, found or not, so a miss is not read again. */
	private static Set<String> looked = new Set<String>();

	/**
	 * A module's state key: its catalog name, a dot, and the name (such as
	 * `Rollups.Last_Run_Started__c`), so no two modules share a row.
	 */
	@NamespaceAccessible
	public static String moduleKey(String prefix, String name) {
		return prefix.trim() + '.' + name.trim();
	}

	/** True when the key is Core run state rather than a setting. */
	public static Boolean isStateKey(String key) {
		return String.isNotBlank(key) && lowerKeys().contains(key.trim().toLowerCase());
	}

	/** A Core key as `CORE_KEYS` spells it, or the key as given when it is not one. */
	public static String coreKey(String key) {
		for (String known : CORE_KEYS) {
			if (known.equalsIgnoreCase(key?.trim())) {
				return known;
			}
		}
		return key;
	}

	/**
	 * A Core key's value in the type it holds: a date and time, the archived record count as a
	 * number, the match keys marker as a checkbox, anything else as text; null when it has none.
	 */
	public static Object coreValue(String key) {
		String name = normalized(key);
		if (CORE_MOMENTS.contains(name)) {
			return moment(key);
		}
		if (name == CORE_COUNT) {
			return number(key);
		}
		Object value = get(key);
		if (value == null || value instanceof Boolean) {
			return value;
		}
		if (name == CORE_FLAG) {
			return Boolean.valueOf(String.valueOf(value));
		}
		return String.valueOf(value);
	}

	/** The value stored under the key (Boolean, Decimal, String...), or null. */
	@NamespaceAccessible
	public static Object get(String key) {
		BarnCRM_State__c row = row(key);
		return row == null ? null : SettingStore.parse(row.Value__c);
	}

	@NamespaceAccessible
	public static String text(String key) {
		Object value = get(key);
		return value == null ? null : String.valueOf(value);
	}

	@NamespaceAccessible
	public static Boolean flag(String key) {
		return get(key) == true;
	}

	@NamespaceAccessible
	public static Decimal number(String key) {
		return SettingsService.toNumber(get(key));
	}

	@NamespaceAccessible
	public static Datetime moment(String key) {
		Object value = get(key);
		if (value == null || value instanceof Datetime) {
			return (Datetime) value;
		}
		try {
			return (Datetime) JSON.deserialize(JSON.serialize(String.valueOf(value)), Datetime.class);
		} catch (Exception unreadable) {
			return null;
		}
	}

	/** Saves the values, by key, in one write: a null value is kept as a blank row. */
	@NamespaceAccessible
	public static void put(Map<String, Object> values) {
		if (values == null || values.isEmpty()) {
			return;
		}
		read(values.keySet());
		List<BarnCRM_State__c> changed = new List<BarnCRM_State__c>();
		for (String key : values.keySet()) {
			BarnCRM_State__c row = rowsByKey.get(normalized(key));
			if (row == null) {
				row = new BarnCRM_State__c(Name = key.trim().left(NAME_LIMIT), Kind__c = KIND_STATE);
			}
			row.Value__c = SettingStore.toJson(values.get(key));
			rowsByKey.put(normalized(key), row);
			changed.add(row);
		}
		Database.upsert(changed, AccessLevel.SYSTEM_MODE);
	}

	/**
	 * Reads the rows of these keys under a lock that holds until this transaction ends, so two
	 * runs that each read a watermark and then move it cannot both act on the old one.
	 */
	@NamespaceAccessible
	public static void lock(Set<String> keys) {
		Set<String> names = new Set<String>();
		for (String key : keys) {
			names.add(key.trim());
		}
		// A locking query cannot be ordered, so of two rows for one key the newer is kept here.
		Map<String, BarnCRM_State__c> locked = new Map<String, BarnCRM_State__c>();
		for (BarnCRM_State__c row : [
			SELECT Id, Name, Value__c, LastModifiedDate
			FROM BarnCRM_State__c
			WHERE Kind__c = :KIND_STATE AND Name IN :names
			WITH SYSTEM_MODE
			FOR UPDATE
		]) {
			BarnCRM_State__c kept = locked.get(normalized(row.Name));
			Boolean newer =
				kept == null ||
				row.LastModifiedDate > kept.LastModifiedDate ||
				(row.LastModifiedDate == kept.LastModifiedDate &&
				String.valueOf(row.Id) > String.valueOf(kept.Id));
			if (newer) {
				locked.put(normalized(row.Name), row);
			}
		}
		for (String name : names) {
			looked.add(normalized(name));
		}
		rowsByKey.putAll(locked);
	}

	/**
	 * Takes a lock on one key's row until this transaction ends and returns its value, creating
	 * the row (empty) when it has none: a run lock,
	 * such as the rollup engine's, where a second run waits for the first to commit and then sees
	 * what it wrote. Two runs that both find no row can each create one, so a module creates its
	 * lock row at install (`put`), and this only covers an org where it is missing. A wait that
	 * times out throws the platform's QueryException, for the caller to treat as busy.
	 */
	@NamespaceAccessible
	public static Object lockOrCreate(String key) {
		String name = key.trim();
		lock(new Set<String>{ name });
		if (rowsByKey.get(normalized(name))?.Id == null) {
			put(new Map<String, Object>{ name => get(name) });
		}
		return get(name);
	}

	/** Forgets the rows read, so the next read comes from the database. */
	@NamespaceAccessible
	public static void clearCache() {
		rowsByKey = new Map<String, BarnCRM_State__c>();
		looked = new Set<String>();
	}

	/** The key's row, read on the first ask in this transaction, or null when it has none. */
	private static BarnCRM_State__c row(String key) {
		read(new Set<String>{ key });
		return rowsByKey.get(normalized(key));
	}

	/**
	 * Reads the rows of the keys not looked for yet, in one query, newest first and keeping the
	 * first row per key, so a duplicate's newest copy wins. A key with no row is remembered.
	 */
	private static void read(Set<String> keys) {
		Set<String> names = new Set<String>();
		for (String key : keys) {
			if (String.isNotBlank(key) && !looked.contains(normalized(key))) {
				names.add(key.trim());
			}
		}
		if (names.isEmpty()) {
			return;
		}
		for (BarnCRM_State__c found : [
			SELECT Id, Name, Value__c
			FROM BarnCRM_State__c
			WHERE Kind__c = :KIND_STATE AND Name IN :names
			WITH SYSTEM_MODE
			ORDER BY LastModifiedDate DESC, Id DESC
		]) {
			String key = normalized(found.Name);
			if (!rowsByKey.containsKey(key)) {
				rowsByKey.put(key, found);
			}
		}
		for (String name : names) {
			looked.add(normalized(name));
		}
	}

	private static Set<String> lowerKeys;

	private static Set<String> lowerKeys() {
		if (lowerKeys == null) {
			lowerKeys = new Set<String>();
			for (String key : CORE_KEYS) {
				lowerKeys.add(key.toLowerCase());
			}
		}
		return lowerKeys;
	}

	private static String normalized(String key) {
		return key == null ? '' : key.trim().toLowerCase();
	}
}
