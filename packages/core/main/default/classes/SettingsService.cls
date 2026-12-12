/**
 * Reads and writes the org's settings.
 *
 * Every setting lives in the settings store (`SettingStore`): the default on each Setting Definition row, a changed value in a Setting Value
 * record. Core's settings are the group `CORE_SETTINGS_OBJECT`, keyed by the names on their
 * Setting Definition rows (`Household_Name_Pattern__c`); Core code reads one with `coreValue`,
 * `coreText`, `coreFlag` or `coreNumber`, and a module with `text`, `flag`, `number` or
 * `getValue`. Core run state is not a setting: its keys are rows of `SettingsState`.
 *
 * Every module keeps its settings in the same store, in the group its Setting Definition rows name
 * (`ModuleSettings`). Every write is validated against the shipped rows and is audited as a
 * Setting Change record, once the save is deployed.
 */
@NamespaceAccessible
public with sharing class SettingsService {
	/**
	 * Core's settings group: the name Core's Setting Definition rows carry in Settings Object
	 * and its audit rows carry before each key. A name only, never an object (phase 2), so it takes no namespace prefix.
	 */
	@NamespaceAccessible
	public static final String CORE_SETTINGS_OBJECT = 'BarnCRM_Settings__c';

	private static final String PICKLIST = 'Picklist';
	private static final String NUMBER_TYPE = 'Number';
	private static final String TEXT_TYPE = 'Text';
	private static final String CHECKBOX_TYPE = 'Checkbox';
	private static final String DATETIME_TYPE = 'DateTime';
	public static final String RECORD = 'Record';
	public static final String RECORD_TYPE = 'RecordType';
	public static final String RECORD_TYPE_LIST = 'RecordTypeList';
	public static final String FIELD_LIST = 'FieldList';
	public static final String PICKLIST_FROM_FIELD = 'PicklistFromField';
	/**
	 * One of Record Object's active records, stored by its unique name (DeveloperName), such as
	 * an email template: a dropdown in the console, never a name typed by hand.
	 */
	public static final String RECORD_NAME = 'RecordName';
	/** The most records a Record Name dropdown lists; past it, the row is a text box. */
	@TestVisible
	private static Integer recordNameLimit = 500;

	/**
	 * The Core text settings that hold less than the store's 255 characters, by key in lower
	 * case: what each one's printed and matched uses take (the organization address on receipts
	 * and letters, a record type name). Every other text setting holds 255.
	 */
	private static final Map<String, Integer> TEXT_LIMITS = new Map<String, Integer>{
		'organization_city__c' => 40,
		'organization_country__c' => 80,
		'organization_postal_code__c' => 20,
		'organization_state__c' => 80,
		'organization_record_type__c' => 80
	};

	private static Map<String, Setting_Definition__mdt> cachedCoreDefinitions;
	/** Core values read in this transaction, by key in lower case. */
	private static Map<String, Object> cachedCoreValues = new Map<String, Object>();
	/** The deployment the last Core save in this transaction sent, for the console to follow. */
	private static Id lastDeployment;

	/** Raised when a setting does not exist, is not editable here, or the value cannot be read. */
	public class SettingsException extends Exception {
	}

	/**
	 * A Core setting's value: what the org saved, else its Setting Definition's default (a
	 * checkbox with none reads false), else null. A Checkbox row reads as a Boolean, a Number
	 * row as a Decimal, every other row as text. Run state is not read here (`SettingsState`).
	 * Costs no query; read once per key per transaction.
	 */
	public static Object coreValue(String key) {
		String name = String.isBlank(key) ? '' : key.trim().toLowerCase();
		if (!cachedCoreValues.containsKey(name)) {
			Object stored = coreStored(name);
			cachedCoreValues.put(name, stored != null ? stored : coreDefault(name));
		}
		return cachedCoreValues.get(name);
	}

	/** A Core text setting (`coreValue`), or null when it is blank and has no default. */
	public static String coreText(String key) {
		Object value = coreValue(key);
		return value == null ? null : asText(value);
	}

	/** A Core checkbox setting (`coreValue`): true only when it is on. */
	public static Boolean coreFlag(String key) {
		return coreValue(key) == true;
	}

	/** A Core number setting (`coreValue`), or null when it is blank and has no default. */
	public static Decimal coreNumber(String key) {
		return toNumber(coreValue(key));
	}

	/** The most characters a Core text setting holds (`TEXT_LIMITS`, else 255). */
	public static Integer textLimit(String key) {
		Integer maximum = String.isBlank(key) ? null : TEXT_LIMITS.get(key.trim().toLowerCase());
		return maximum == null ? STORE_VALUE_LIMIT : maximum;
	}

	/** The label a Core setting shows on the settings page, or the key when no row names it. */
	public static String coreLabel(String key) {
		Setting_Definition__mdt row = String.isBlank(key) ? null : coreRow(key.trim().toLowerCase());
		return row == null ? key : row.MasterLabel;
	}

	/** The Core Setting Definition rows that hold a value, by key in lower case (shipped rows). */
	private static Map<String, Setting_Definition__mdt> coreDefinitions() {
		if (cachedCoreDefinitions == null) {
			cachedCoreDefinitions = new Map<String, Setting_Definition__mdt>();
			for (Setting_Definition__mdt definition : SettingStore.definitions().values()) {
				Boolean core = objectName(definition.Settings_Object__c).equalsIgnoreCase(CORE_SETTINGS_OBJECT);
				if (core && String.isNotBlank(definition.Setting_Key__c)) {
					cachedCoreDefinitions.put(definition.Setting_Key__c.trim().toLowerCase(), definition);
				}
			}
		}
		return cachedCoreDefinitions;
	}

	/**
	 * The row of a Core key: its shipped definition, else the row the console was given (a
	 * test's stand-in, SettingDefinitionSelector), else null. The key is in lower case.
	 */
	private static Setting_Definition__mdt coreRow(String key) {
		Setting_Definition__mdt definition = coreDefinitions().get(key);
		if (definition == null) {
			// A test's stand-in rows; read without a query, which the read path must not spend.
			for (Setting_Definition__mdt row : SettingDefinitionSelector.getAllShortFields()) {
				Boolean core = objectName(row.Settings_Object__c).equalsIgnoreCase(CORE_SETTINGS_OBJECT);
				if (core && String.isNotBlank(row.Setting_Key__c) && row.Setting_Key__c.trim().equalsIgnoreCase(key)) {
					definition = row;
				}
			}
		}
		return definition;
	}

	/**
	 * What the org saved for a Core key (lower case), typed, or null when it saved nothing.
	 */
	private static Object coreStored(String key) {
		Setting_Definition__mdt row = coreRow(key);
		if (row == null || !SettingStore.has(row.DeveloperName)) {
			return null;
		}
		return typed(SettingStore.parse(SettingStore.saved(row.DeveloperName)), valueType(row));
	}

	/**
	 * The shipped default of a Core key (lower case), typed, or null (a checkbox: false). A key
	 * whose definition ships in a module that is not installed (Org Optimizer's) has none: its
	 * readers hold their own fallback (`DataJobs.wholeNumberSetting`).
	 */
	private static Object coreDefault(String key) {
		Setting_Definition__mdt shipped = coreDefinitions().get(key);
		Object value = shipped == null
			? null
			: typed(SettingStore.parse(SettingStore.defaultOf(shipped.DeveloperName)), valueType(shipped));
		Setting_Definition__mdt row = shipped != null ? shipped : coreRow(key);
		return value == null && row != null && CHECKBOX_TYPE.equalsIgnoreCase(valueType(row)) ? false : value;
	}

	/**
	 * The type a Core row's value is held in: its Data Type, or, for a Hidden row (written by
	 * BarnCRM itself, never shown), Checkbox when its default is true or false, else Text.
	 */
	private static String valueType(Setting_Definition__mdt row) {
		if (TYPE_HIDDEN.equalsIgnoreCase(row.Data_Type__c)) {
			// A row the console was given may come from a query that leaves out the long default,
			// so a shipped row's default is read from the getAll() copy.
			Setting_Definition__mdt shipped = SettingStore.definitions().get(row.DeveloperName);
			String literal = shipped != null ? shipped.Default_Value__c : row.Default_Value__c;
			return SettingStore.parse(literal) instanceof Boolean ? CHECKBOX_TYPE : TEXT_TYPE;
		}
		return row.Data_Type__c;
	}

	/**
	 * A value parsed from JSON in its row's type (a Checkbox a Boolean, a Number a Decimal, a
	 * DateTime a Datetime, anything else text), or null when it cannot be.
	 */
	private static Object typed(Object value, String dataType) {
		if (value == null || value instanceof Boolean || value instanceof Datetime) {
			return value;
		}
		String text = String.valueOf(value);
		if (CHECKBOX_TYPE.equalsIgnoreCase(dataType)) {
			return Boolean.valueOf(text);
		}
		if (NUMBER_TYPE.equalsIgnoreCase(dataType)) {
			return toNumber(text);
		}
		if (DATETIME_TYPE.equalsIgnoreCase(dataType)) {
			return toDatetime(text);
		}
		return text;
	}

	/** A stored date and time (ISO 8601, as JSON writes it) as a Datetime, or null when it is not one. */
	private static Datetime toDatetime(String text) {
		try {
			return (Datetime) JSON.deserialize(JSON.serialize(text), Datetime.class);
		} catch (Exception notADatetime) {
			return null;
		}
	}

	/**
	 * Puts a Core setting in the store for a test, as if it were deployed. Keyed by the setting's key, as readers name it.
	 */
	@NamespaceAccessible
	public static void setForTest(String key, Object value) {
		Setting_Definition__mdt definition = coreDefinitions().get(key.trim().toLowerCase());
		if (definition == null) {
			throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_UnknownKeyError'));
		}
		SettingStore.setForTest(definition.DeveloperName, value);
		clearCaches();
	}

	/** Store changes held back by `collectSaves`, sent as one deployment by `sendCollected`. */
	private static List<SettingStore.Change> collected;
	private static Boolean collectedAudit = true;
	/** Package setups to mark as run once the collected saves are deployed (`markRanWhenSaved`). */
	private static Set<String> collectedSetups = new Set<String>();
	/** How many callers are collecting: only the outermost sends, so a nested save never sends early. */
	private static Integer collectDepth = 0;

	/**
	 * Holds back every store save that follows until `sendCollected`, so one page save that
	 * touches Core and modules sends one deployment, and the page follows one outcome. A held
	 * save reads back for the rest of this transaction. Nests: a caller already collecting keeps
	 * the collection, and only its own `sendCollected` sends.
	 *
	 * A store save is a setup operation, so no ordinary DML may follow it in the same
	 * transaction (mixed DML): a caller that writes records collects first and sends last.
	 */
	public static void collectSaves() {
		if (collectDepth == 0) {
			collected = new List<SettingStore.Change>();
			collectedAudit = true;
			collectedSetups = new Set<String>();
		}
		collectDepth++;
	}

	/**
	 * Sends what `collectSaves` held back as one deployment and returns its Id (null when
	 * nothing, or when an outer caller is collecting and sends it).
	 */
	public static Id sendCollected() {
		if (collectDepth > 1) {
			return null;
		}
		List<SettingStore.Change> changes = collected;
		Boolean audit = collectedAudit;
		Set<String> setups = collectedSetups;
		collected = null;
		stopCollecting();
		if (changes == null || changes.isEmpty()) {
			return null;
		}
		try {
			sendStoreChanges(changes, audit, setups);
		} catch (Exception refused) {
			SettingStore.forget(changes);
			clearCaches();
			throw refused;
		}
		return lastDeployment;
	}

	/**
	 * Stops holding saves back, dropping anything not sent (a save that failed part way). A
	 * nested caller only leaves the collection to the outer one.
	 */
	public static void stopCollecting() {
		if (collectDepth > 1) {
			collectDepth--;
			return;
		}
		if (collected != null && !collected.isEmpty()) {
			SettingStore.forget(collected);
			clearCaches();
		}
		collected = null;
		collectedAudit = true;
		collectedSetups = new Set<String>();
		collectDepth = 0;
	}

	/**
	 * Marks a package's setup as run (`ModuleSetups.markRan`) once the settings it saved are in
	 * effect: at once when nothing is waiting to be sent, else when the collected deployment
	 * succeeds. So a refused save (a Beta install before its Setup switch is on) leaves the setup to Org Checkup's Finish Setup.
	 */
	public static void markRanWhenSaved(String moduleKey) {
		if (collected == null || collected.isEmpty()) {
			ModuleSetups.markRan(moduleKey);
		} else {
			collectedSetups.add(moduleKey);
		}
	}

	/**
	 * True when Core has the given key: a Core run-state key, or a setting (a `__c` key) that a
	 * Core Setting Definition row names. A Component row's key is not a setting.
	 */
	@NamespaceAccessible
	public static Boolean hasKey(String key) {
		if (String.isBlank(key)) {
			return false;
		}
		String name = key.trim().toLowerCase();
		return SettingsState.isStateKey(name) || (name.endsWith('__c') && coreRow(name) != null);
	}

	/** True when the named settings group has the given key. */
	@NamespaceAccessible
	public static Boolean hasKey(String settingsObject, String key) {
		if (String.isBlank(key)) {
			return false;
		}
		if (ModuleSettings.isStoreObject(settingsObject)) {
			return ModuleSettings.definitionFor(settingsObject, key) != null;
		}
		return isCore(settingsObject) && hasKey(key);
	}

	/**
	 * What the org saved for one Core setting (null when nothing), or the run state under a run
	 * state key. Throws when Core has no such key.
	 */
	@NamespaceAccessible
	public static Object getValue(String key) {
		if (!hasKey(key)) {
			throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_UnknownKeyError'));
		}
		String name = key.trim();
		return SettingsState.isStateKey(name) ? SettingsState.coreValue(name) : coreStored(name.toLowerCase());
	}

	/** What the org saved for one setting of the named settings group, or null. */
	@NamespaceAccessible
	public static Object getValue(String settingsObject, String key) {
		if (ModuleSettings.isStoreObject(settingsObject)) {
			return ModuleSettings.stored(storeName(settingsObject, key));
		}
		if (!isCore(settingsObject)) {
			throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_UnknownKeyError'));
		}
		return getValue(key);
	}

	// Typed readers: every module reads its settings through these, so the shipped
	// value is the Setting Definition's default and the range is its Min and Max, each stated
	// once. None throws: a setting that cannot be read is treated as never saved.

	/** A checkbox setting: the stored value, else the default, else false. */
	@NamespaceAccessible
	public static Boolean flag(String settingsObject, String key) {
		if (ModuleSettings.isStoreObject(settingsObject)) {
			return ModuleSettings.flag(knownStoreName(settingsObject, key));
		}
		Object value = storedValue(settingsObject, key);
		value = value == null ? declaredValue(settingsObject, key) : value;
		return value == null ? false : Boolean.valueOf(String.valueOf(value));
	}

	/**
	 * A number setting: the stored value, or the default when it is blank, not a number, or
	 * outside the Min and Max of its Setting Definition row.
	 */
	@NamespaceAccessible
	public static Decimal number(String settingsObject, String key) {
		if (ModuleSettings.isStoreObject(settingsObject)) {
			return ModuleSettings.number(knownStoreName(settingsObject, key));
		}
		Decimal value = toNumber(storedValue(settingsObject, key));
		Setting_Definition__mdt row = value == null
			? null
			: definitionsByKey(objectName(settingsObject)).get(key.trim().toLowerCase());
		Boolean outside =
			row != null &&
			((row.Min_Value__c != null && value < row.Min_Value__c) ||
			(row.Max_Value__c != null &&
			value > row.Max_Value__c));
		return value == null || outside ? toNumber(declaredValue(settingsObject, key)) : value;
	}

	/** A text setting, trimmed: the stored value, or the default when blank. */
	@NamespaceAccessible
	public static String text(String settingsObject, String key) {
		if (ModuleSettings.isStoreObject(settingsObject)) {
			return asText(ModuleSettings.text(knownStoreName(settingsObject, key)));
		}
		String value = asText(storedValue(settingsObject, key)).trim();
		return String.isBlank(value) ? asText(declaredValue(settingsObject, key)).trim() : value;
	}

	/** A Core number setting as stored, or null when it is blank, unknown or not a number. */
	public static Decimal storedNumber(String key) {
		return hasKey(key) ? toNumber(getValue(key)) : null;
	}

	/**
	 * Any value as a number, trimmed, or null when it is null, blank or not a number. The one
	 * lenient parser every package uses for setting, record and input values (`?? fallback`
	 * for a default).
	 */
	@NamespaceAccessible
	public static Decimal toNumber(Object value) {
		try {
			return value == null ? null : Decimal.valueOf(String.valueOf(value).trim());
		} catch (TypeException notANumber) {
			return null;
		}
	}

	/** The store name (definition DeveloperName) of a module key; throws when it has no definition. */
	private static String storeName(String settingsObject, String key) {
		String name = knownStoreName(settingsObject, key);
		if (name == null) {
			throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_UnknownKeyError'));
		}
		return name;
	}

	private static String knownStoreName(String settingsObject, String key) {
		Setting_Definition__mdt row = ModuleSettings.definitionFor(settingsObject, key);
		return row == null ? null : row.DeveloperName;
	}

	private static Object storedValue(String settingsObject, String key) {
		try {
			return getValue(settingsObject, key);
		} catch (Exception unreadable) {
			return null;
		}
	}

	/** The default of a Core key (the only group not in `ModuleSettings`), or null. */
	private static Object declaredValue(String settingsObject, String key) {
		return isCore(settingsObject) && hasKey(key) ? coreDefault(key.trim().toLowerCase()) : null;
	}

	/**
	 * The Core settings whose blank means "nobody has chosen yet", so they ship no default
	 * (CoexistenceService reads a blank membership mode as the only one detection may change).
	 * The membership mode is shown as stored here: `SettingsController.toSetting` shows
	 * `householdMembershipMode()` for a blank one, display only. Lower-case keys.
	 */
	private static final Set<String> SHOWN_AS_STORED = new Set<String>{ 'household_membership_mode__c' };
	/**
	 * Text settings that show the org's My Domain address while blank, as `object.field` in
	 * lower case: the address is known only at run time, so no declared default can hold it.
	 * A module's install fills the stored value too; this covers an org it never ran in.
	 */
	private static final Set<String> SHOWN_AS_MY_DOMAIN = new Set<String>{
		'projects_settings__c.invoice_return_url__c'
	};

	/**
	 * What the console should show for a setting: the stored value, or, when nothing is stored,
	 * the default the org is running on, so a setting never looks like it has no default while
	 * every reader treats a blank as that default. Nothing is written: this only changes what is
	 * displayed, and saving still stores only what the administrator changed.
	 *
	 * Picklist, Number and Text rows are filled in (a setting shows its default until changed,
	 * never an empty box; every reader treats a blank in these as the default). A checkbox is
	 * never blank (it shows its default). A row in `SHOWN_AS_STORED` is shown
	 * as stored. A SetupValue row never comes here: Setup holds its value and it has no default
	 * of BarnCRM's, so `SettingsController.toSetting` reads it first and returns.
	 */
	@NamespaceAccessible
	public static Object getEffectiveValue(String settingsObject, String key, String dataType) {
		if (ModuleSettings.isStoreObject(settingsObject)) {
			return storeEffectiveValue(settingsObject, key);
		}
		if (!isCore(settingsObject) || !hasKey(key)) {
			throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_UnknownKeyError'));
		}
		String name = key.trim().toLowerCase();
		Object stored = coreStored(name);
		Boolean blank = stored == null || (stored instanceof String && String.isBlank((String) stored));
		Boolean fillable =
			PICKLIST.equalsIgnoreCase(dataType) ||
			PICKLIST_FROM_FIELD.equalsIgnoreCase(dataType) ||
			RECORD_NAME.equalsIgnoreCase(dataType) ||
			NUMBER_TYPE.equalsIgnoreCase(dataType) ||
			TEXT_TYPE.equalsIgnoreCase(dataType);
		if (!blank) {
			return stored;
		}
		if (!fillable) {
			// A Core checkbox nothing saved shows its shipped default.
			return coreDefault(name);
		}
		if (SHOWN_AS_STORED.contains(name)) {
			return stored;
		}
		Object declared = coreDefault(name);
		return declared == null ? stored : declared;
	}

	/**
	 * `getEffectiveValue` for a module: what the org saved, else the definition's default (a
	 * checkbox with none reads false), else, for a My Domain row, the org's address.
	 */
	private static Object storeEffectiveValue(String settingsObject, String key) {
		String name = storeName(settingsObject, key);
		Object stored = ModuleSettings.stored(name);
		if (stored != null && !(stored instanceof String && String.isBlank((String) stored))) {
			return stored;
		}
		Object shipped = ModuleSettings.defaultValue(name);
		Setting_Definition__mdt row = ModuleSettings.definition(name);
		if (shipped == null && 'Checkbox'.equalsIgnoreCase(row.Data_Type__c)) {
			return false;
		}
		String qualified = (settingsObject.trim() + '.' + key.trim()).toLowerCase();
		if (shipped == null && SHOWN_AS_MY_DOMAIN.contains(qualified)) {
			return Url.getOrgDomainUrl().toExternalForm();
		}
		return shipped;
	}

	/**
	 * Saves the given Core values, keyed as their Setting Definition rows name them. Only keys
	 * a console row (not Hidden) lists are accepted. The save is one deployment
	 * and reads back for the rest of this transaction.
	 */
	public static void saveValues(Map<String, Object> values) {
		applyValues(CORE_SETTINGS_OBJECT, values, true, true);
	}

	/**
	 * Saves the given values in the named settings group: Core's, or the one a module's Setting
	 * Definition rows name. One deployment.
	 */
	@NamespaceAccessible
	public static void saveValues(String settingsObject, Map<String, Object> values) {
		applyValues(settingsObject, values, true, true);
	}

	/**
	 * Saves one value the package itself owns, such as the modules turned off, which has a
	 * Hidden Setting Definition row because it is not edited on the settings page. Audited.
	 */
	public static void saveSystemValue(String key, Object value) {
		applyValues(CORE_SETTINGS_OBJECT, new Map<String, Object>{ key => value }, false, true);
	}

	/**
	 * Saves values a module writes itself in the named settings group, audited, Hidden rows
	 * included (ModuleSettings.saveSystem). A key still needs a Setting Definition.
	 */
	@NamespaceAccessible
	public static void saveSystemValues(String settingsObject, Map<String, Object> values) {
		applyValues(settingsObject, values, false, true);
	}

	/**
	 * Saves the package's own bookkeeping, such as how far Getting Started has got, in one
	 * write and with no audit row. A checklist click is not a settings change, and
	 * auditing it pushed real changes out of the Recent changes list.
	 */
	public static void saveBookkeeping(Map<String, Object> values) {
		applyValues(CORE_SETTINGS_OBJECT, values, false, false);
	}

	/** Validates the given values, then saves only the ones that differ from what is stored. */
	private static void applyValues(
		String settingsObject,
		Map<String, Object> values,
		Boolean requireDefinition,
		Boolean audit
	) {
		if (ModuleSettings.isStoreObject(settingsObject)) {
			applyStoreValues(settingsObject.trim(), values, requireDefinition, audit);
			return;
		}
		if (!isCore(settingsObject)) {
			throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_UnknownKeyError'));
		}
		applyCoreValues(values, requireDefinition, audit);
	}

	/**
	 * Validates Core values, then saves run-state keys as state rows at once and every changed
	 * setting in one store deployment. Compared against
	 * what the org saved, so keeping a shown default saves it. The save's side effects run when
	 * the deployment succeeds (`afterSaved`).
	 */
	private static void applyCoreValues(Map<String, Object> values, Boolean requireDefinition, Boolean audit) {
		if (values == null || values.isEmpty()) {
			return;
		}
		// Compared against what is stored now, not a copy read earlier in this transaction, so
		// the audit's old value is the one really stored.
		clearCaches();
		Map<String, Setting_Definition__mdt> rows = definitionsByKey(CORE_SETTINGS_OBJECT);
		Map<String, Object> state = new Map<String, Object>();
		Map<String, Object> changed = new Map<String, Object>();
		List<SettingStore.Change> changes = new List<SettingStore.Change>();
		for (String key : values.keySet()) {
			if (!hasKey(key)) {
				throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_UnknownKeyError'));
			}
			String name = key.trim().toLowerCase();
			if (SettingsState.isStateKey(name)) {
				// Run state (how far Getting Started has got, the last Org Checkup, when the error
				// digest last covered) is BarnCRM's own bookkeeping, never a setting: a console save
				// refuses it, so nobody can mark Turn On BarnCRM done or stop the digest that way.
				// BarnCRM writes it through saveBookkeeping and saveSystemValue.
				if (requireDefinition) {
					throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_UnknownKeyError'));
				}
				state.put(SettingsState.coreKey(name), stateValue(values.get(key)));
				continue;
			}
			Setting_Definition__mdt definition = rows.get(name);
			Setting_Definition__mdt shipped = coreDefinitions().get(name);
			Setting_Definition__mdt row = definition != null ? definition : shipped;
			Boolean consoleRow = definition != null && !TYPE_HIDDEN.equalsIgnoreCase(definition.Data_Type__c);
			if (row == null || (requireDefinition && !consoleRow)) {
				throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_UnknownKeyError'));
			}
			Object oldValue = coreStored(name);
			Object shownValue = oldValue != null ? oldValue : coreDefault(name);
			Object newValue = checkedCoreValue(values.get(key), row, shownValue);
			String oldText = asText(oldValue);
			String newText = asText(newValue);
			if (oldText.equals(newText)) {
				continue;
			}
			refuseIfMembershipDataWouldBeStranded(name, oldText, newText);
			refuseIfDigestRecipientsAreNotUsers(name, newText);
			refuseIfNoRecordTypeCannotWork(name, newText);
			SettingStore.Change change = new SettingStore.Change();
			change.name = shipped != null ? shipped.DeveloperName : definition.DeveloperName;
			change.settingName = CORE_SETTINGS_OBJECT + '.' + row.Setting_Key__c.trim();
			change.oldText = stored(oldText);
			change.newText = stored(newText);
			change.json = SettingStore.toJson(newValue);
			if (change.json.length() > STORE_VALUE_LIMIT) {
				throw new SettingsException(
					String.format(
						System.Label.Core_Format_Pair,
						new List<Object>{ row.MasterLabel, BarnHelp.text('Core', 'Core_Settings_InvalidValueError') }
					)
				);
			}
			changed.put(name, newValue);
			changes.add(change);
		}
		if (!changed.isEmpty()) {
			refuseIfAddressWouldBeIncomplete(changed);
		}
		// A Core switch saved from the console or Getting Started brings its automations and
		// setup with it (`FeatureSwitchService.apply`), as the person saving. Those are record
		// writes, so the store save is held, read back, and sent after them (mixed DML).
		Map<String, Boolean> switches = requireDefinition
			? FeatureSwitchService.changing(changed)
			: new Map<String, Boolean>();
		if (switches.isEmpty()) {
			SettingsState.put(state);
			sendStoreChanges(changes, audit, null);
			return;
		}
		try {
			FeatureSwitchService.refuseIfBlocked(switches);
		} catch (FeatureSwitchService.FeatureBlockedException blocked) {
			throw new SettingsException(blocked.getMessage());
		}
		collectSaves();
		try {
			SettingsState.put(state);
			sendStoreChanges(changes, audit, null);
			FeatureSwitchService.apply(switches);
			sendCollected();
		} finally {
			stopCollecting();
		}
	}

	/**
	 * A run-state value as it is kept: blank text as nothing, other text trimmed and held to the
	 * 255 characters a state key has always held; any other value as given.
	 */
	private static Object stateValue(Object raw) {
		if (!(raw instanceof String)) {
			return raw;
		}
		String text = ((String) raw).trim();
		if (text.length() > STORE_VALUE_LIMIT) {
			throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_InvalidValueError'));
		}
		return String.isBlank(text) ? null : text;
	}

	/**
	 * A Core value read in its row's type (`storeTyped`) and checked against the row as a
	 * module's is, then held to the length its setting takes (`TEXT_LIMITS`).
	 */
	private static Object checkedCoreValue(Object rawValue, Setting_Definition__mdt row, Object oldValue) {
		Object newValue = checkedStoreValue(rawValue, row, oldValue, valueType(row));
		if (newValue instanceof String && ((String) newValue).length() > textLimit(row.Setting_Key__c)) {
			throw new SettingsException(
				String.format(
					System.Label.Core_Format_Pair,
					new List<Object>{ row.MasterLabel, BarnHelp.text('Core', 'Core_Settings_InvalidValueError') }
				)
			);
		}
		return newValue;
	}

	/**
	 * Validates a module's values as `applyCoreValues` does, from its Setting Definition rows,
	 * then saves every changed one in one store deployment. The module's run state is not saved
	 * here: it goes to `SettingsState`.
	 */
	private static void applyStoreValues(
		String settingsObject,
		Map<String, Object> values,
		Boolean requireDefinition,
		Boolean audit
	) {
		if (values == null || values.isEmpty()) {
			return;
		}
		clearCaches();
		List<SettingStore.Change> changes = new List<SettingStore.Change>();
		for (String key : values.keySet()) {
			Setting_Definition__mdt row = ModuleSettings.definitionFor(settingsObject, key);
			if (row == null || (requireDefinition && TYPE_HIDDEN.equalsIgnoreCase(row.Data_Type__c))) {
				throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_UnknownKeyError'));
			}
			Object oldValue = ModuleSettings.stored(row.DeveloperName);
			Object shownValue = oldValue != null ? oldValue : ModuleSettings.defaultValue(row.DeveloperName);
			Object newValue = checkedStoreValue(values.get(key), row, shownValue, row.Data_Type__c);
			String oldText = asText(oldValue);
			String newText = asText(newValue);
			if (oldText.equals(newText)) {
				continue;
			}
			SettingStore.Change change = new SettingStore.Change();
			change.name = row.DeveloperName;
			change.settingName = settingsObject + '.' + row.Setting_Key__c.trim();
			change.oldText = stored(oldText);
			change.newText = stored(newText);
			change.json = SettingStore.toJson(newValue);
			if (change.json.length() > STORE_VALUE_LIMIT) {
				throw new SettingsException(
					String.format(
						System.Label.Core_Format_Pair,
						new List<Object>{ row.MasterLabel, BarnHelp.text('Core', 'Core_Settings_InvalidValueError') }
					)
				);
			}
			changes.add(change);
		}
		sendStoreChanges(changes, audit, null);
	}

	/**
	 * A value read in the given type (Checkbox a Boolean, Number a Decimal, DateTime a Datetime,
	 * anything else trimmed text, blank null) and checked against its row. A value that cannot
	 * be used is refused with a message that names the setting, as the admin guide promises:
	 * with a whole section saved at once, "one of the values" is not enough.
	 */
	private static Object checkedStoreValue(
		Object rawValue,
		Setting_Definition__mdt row,
		Object oldValue,
		String dataType
	) {
		try {
			Object newValue = storeTyped(rawValue, dataType);
			checkAllowedValue(row, newValue, oldValue);
			return newValue;
		} catch (SettingsException refused) {
			if (refused.getMessage() != BarnHelp.text('Core', 'Core_Settings_InvalidValueError')) {
				throw refused;
			}
			throw new SettingsException(
				String.format(System.Label.Core_Format_Pair, new List<Object>{ row.MasterLabel, refused.getMessage() })
			);
		}
	}

	private static Object storeTyped(Object raw, String dataType) {
		String text = raw == null ? null : asText(raw).trim();
		if ('Checkbox'.equalsIgnoreCase(dataType)) {
			return raw instanceof Boolean ? (Boolean) raw : 'true'.equalsIgnoreCase(text);
		}
		if (String.isBlank(text)) {
			return null;
		}
		if (NUMBER_TYPE.equalsIgnoreCase(dataType)) {
			Decimal parsed = toNumber(text);
			if (parsed == null) {
				throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_InvalidValueError'));
			}
			return parsed;
		}
		if ('DateTime'.equalsIgnoreCase(dataType)) {
			if (raw instanceof Datetime) {
				return raw;
			}
			try {
				return (Datetime) JSON.deserialize(JSON.serialize(text), Datetime.class);
			} catch (Exception unreadable) {
				throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_InvalidValueError'));
			}
		}
		return text;
	}

	/**
	 * Sends store changes as one deployment, or holds them for `sendCollected`. Saving a setting
	 * needs Manage BarnCRM Settings, whoever calls.
	 */
	private static void sendStoreChanges(List<SettingStore.Change> changes, Boolean audit, Set<String> setups) {
		if (changes.isEmpty()) {
			return;
		}
		if (!BarnCRMPermissions.canSaveSettings()) {
			throw new SettingsWriter.PermissionException(
				BarnHelp.text('Core', 'Core_Settings_PermissionRequiredError')
			);
		}
		if (collected != null) {
			collected.addAll(changes);
			collectedAudit = collectedAudit && audit;
			SettingStore.hold(changes);
			clearCaches();
			return;
		}
		try {
			lastDeployment = SettingStore.save(changes, audit, setups);
		} catch (SettingStore.SettingStoreException refused) {
			throw new SettingsException(refused.getMessage());
		}
		clearCaches();
	}

	/**
	 * What a Core save does once its deployment has succeeded (SettingValueDeployCallback): the
	 * account tabs people see follow their setting, the seasonal job follows its switch, the rollup
	 * engine hears of every change, and organization flags follow the organization
	 * record type. A module turned on in the Module Manager, and Governance Hub, Rollup Builder or
	 * Payments turned on, give their permission sets to BarnCRM's roles, Governance Hub's admin
	 * sets also to `savedBy`; turning household upkeep on gives a household to everyone added
	 * while it was off, and turning Rollup Builder on drains its waiting queue and recalculates
	 * every rollup. These wait for the deployment because each job reads the switch it follows.
	 *
	 * @param savedBy the person who saved, or null
	 */
	public static void afterSaved(List<SettingStore.Change> changes, Id savedBy) {
		clearCaches();
		// Each change's settings group and key: `Group.Key`, or a bare name (read as Core's).
		Map<String, Set<String>> keysByObject = new Map<String, Set<String>>();
		Map<String, String> jsonByKey = new Map<String, String>();
		List<String> modulesOn = new List<String>();
		for (SettingStore.Change change : changes) {
			String settingName = change.settingName == null ? change.name : change.settingName;
			String objectName = settingName.contains('.') ? settingName.substringBefore('.') : CORE_SETTINGS_OBJECT;
			String key = settingName.contains('.') ? settingName.substringAfter('.') : settingName;
			if (!keysByObject.containsKey(objectName)) {
				keysByObject.put(objectName, new Set<String>());
			}
			keysByObject.get(objectName).add(key);
			if (objectName.equalsIgnoreCase(CORE_SETTINGS_OBJECT)) {
				jsonByKey.put(key.toLowerCase(), change.json);
				if (key.equalsIgnoreCase('Modules_Turned_Off__c')) {
					modulesOn.addAll(modulesTurnedOn(change.oldText, change.newText));
				}
			}
		}
		String installerKey = null;
		if (jsonByKey.get('governance_hub_enabled__c') == 'true') {
			installerKey = CorporateHubPostInstall.MODULE_KEY;
			modulesOn.add(installerKey);
		}
		Boolean rollupsOn = jsonByKey.get('rollup_builder_enabled__c') == 'true';
		if (rollupsOn) {
			modulesOn.add(RollupService.MODULE_NAME);
		}
		if (
			jsonByKey.get('payments_enabled__c') == 'true' && FeatureSwitchService.isOn(FeatureSwitchService.PAYMENTS)
		) {
			modulesOn.add(PaymentsPostInstall.MODULE_KEY);
		}
		// One queued job for the tabs and the modules: this transaction may not queue many.
		Boolean tabs = jsonByKey.containsKey('account_tabs__c');
		if (!modulesOn.isEmpty()) {
			ModuleAccessSyncs.requestWalk(tabs, modulesOn, installerKey, savedBy);
		} else if (tabs) {
			TabAccessService.requestSync();
		}
		if (jsonByKey.get('households_enabled__c') == 'true') {
			HouseholdCatchUpBatch.enqueue();
		}
		if (rollupsOn) {
			try {
				RollupService.catchUpAfterTurnedOn();
			} catch (Exception busy) {
				// Logged; the nightly run and Recalculate all catch up later.
				ErrorLogger.log(busy, 'RollupService.catchUpAfterTurnedOn');
			}
		}
		if (jsonByKey.containsKey('organization_record_type__c')) {
			try {
				OrganizationFlagBatch.run();
			} catch (Exception busy) {
				// Logged; the next save of an account sets its flag, and the next install re-runs it.
				ErrorLogger.log(busy, 'OrganizationFlagBatch');
			}
		}
		if (jsonByKey.containsKey('seasonal_addresses_enabled__c')) {
			SeasonalAddressScheduler.applySwitch(jsonByKey.get('seasonal_addresses_enabled__c') == 'true');
		}
		for (String objectName : keysByObject.keySet()) {
			notifyRollupEngine(objectName, keysByObject.get(objectName));
		}
	}

	/**
	 * The catalog keys of the modules with access sets that a save of Modules Turned Off took off
	 * the list: listed in the old value, not in the new one.
	 */
	private static List<String> modulesTurnedOn(String oldText, String newText) {
		String wasOff = (',' + oldText + ',').toLowerCase().deleteWhitespace();
		String isOff = (',' + newText + ',').toLowerCase().deleteWhitespace();
		List<String> keys = new List<String>();
		for (String key : ModuleExtensions.modulesWithAccess()) {
			String listed = ',' + key.toLowerCase() + ',';
			if (wasOff.contains(listed) && !isOff.contains(listed)) {
				keys.add(key);
			}
		}
		return keys;
	}

	private static final String TYPE_HIDDEN = 'Hidden';
	private static final Integer STORE_VALUE_LIMIT = 255;

	/**
	 * Tells the rollup engine, when its module is installed, which settings a save changed, so a
	 * setting that times a scheduled job (the nightly rollup run's hour) moves the job in the
	 * same save, as Seasonal Addresses does. Core cannot name the module's settings, so it hands
	 * over every change and the engine picks its own. A failure
	 * is logged and the saved setting stands. Then every module that registers
	 * `SettingsSavedExtension` hears of it the same way (Fundraising keeps each fund's Is Default
	 * in line with Default Fund).
	 */
	private static void notifyRollupEngine(String objectName, Set<String> keys) {
		RollupEngineExtension engine = RollupEngineExtensions.find();
		if (engine != null) {
			try {
				engine.afterSettingsSaved(objectName, keys);
			} catch (Exception failed) {
				ErrorLogger.log(failed, 'SettingsService.notifyRollupEngine');
			}
		}
		for (Object found : ModuleExtensions.all(SettingsSavedExtension.class)) {
			try {
				((SettingsSavedExtension) found).afterSettingsSaved(objectName, keys);
			} catch (Exception failed) {
				ErrorLogger.log(failed, 'SettingsService.notifyModules');
			}
		}
	}

	/**
	 * How people belong to a household is the one setting whose change can destroy data:
	 * there is no migration between the two ways of belonging, so the records one way keeps
	 * are invisible to the other. The guard lives here because this is the only place the
	 * value is written, whether from the console, Getting Started, or Org Checkup, and
	 * it runs before anything is saved, so a refused change leaves the org exactly as it was.
	 * CoexistenceService owns the reasoning and the wording.
	 */
	private static void refuseIfMembershipDataWouldBeStranded(String key, String oldText, String newText) {
		if (key != 'household_membership_mode__c') {
			return;
		}
		String refusal = CoexistenceService.membershipChangeRefusal(oldText, newText);
		if (refusal != null) {
			throw new SettingsException(refusal);
		}
	}

	/**
	 * The organization address is all or nothing: blank, or street, city, state and
	 * postal code all present. The check is made on the address as it would be stored after this
	 * save, the new values over the stored ones, so a save that touches one part cannot leave the
	 * rest incomplete. It lives here because this is the one place the parts are written, whether
	 * from the console, Getting Started or a direct call. Nothing is saved when it refuses.
	 */
	private static void refuseIfAddressWouldBeIncomplete(Map<String, Object> changed) {
		Boolean touched = false;
		Map<String, String> candidate = new Map<String, String>();
		for (String part : OrganizationAddress.partKeys()) {
			String name = part.toLowerCase();
			touched = touched || changed.containsKey(name);
			Object value = changed.containsKey(name) ? changed.get(name) : coreValue(name);
			candidate.put(part, value == null ? null : asText(value));
		}
		String refusal = touched ? OrganizationAddress.refusal(candidate) : null;
		if (refusal != null) {
			throw new SettingsException(refusal);
		}
	}

	/**
	 * The error digest goes only to active users of the org, so an address that is not
	 * one is refused here, where every write of the setting passes, with the addresses named.
	 */
	private static void refuseIfDigestRecipientsAreNotUsers(String key, String newText) {
		if (key != 'error_digest_recipients__c') {
			return;
		}
		String refusal = ErrorDigestRecipients.refusal(newText);
		if (refusal != null) {
			throw new SettingsException(refusal);
		}
	}

	/**
	 * "No record type" for organizations works only in an org with no Account record type of its
	 * own whose copy of Core's own is deactivated (AccountKinds.noRecordTypeAllowed), so choosing
	 * it anywhere else is refused. Checked
	 * only when the value changes, so a section saved with an older stored `Master` still saves.
	 */
	private static void refuseIfNoRecordTypeCannotWork(String key, String newText) {
		if (
			key == 'organization_record_type__c' &&
			AccountKinds.NO_RECORD_TYPE.equalsIgnoreCase(newText) &&
			!AccountKinds.noRecordTypeAllowed()
		) {
			throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_NoRecordTypeNotAllowed'));
		}
	}

	/**
	 * A picklist row may only be set to one of the choices it ships, so a direct call to the
	 * controller cannot store a value the console would never offer.
	 */
	private static void checkAllowedValue(Setting_Definition__mdt definition, Object newValue, Object oldValue) {
		if (definition == null || newValue == null) {
			return;
		}
		if (PICKLIST_FROM_FIELD.equalsIgnoreCase(definition.Data_Type__c)) {
			checkFieldPicklist(definition, String.valueOf(newValue), asText(oldValue));
			return;
		}
		if (RECORD_NAME.equalsIgnoreCase(definition.Data_Type__c)) {
			checkRecordName(definition, String.valueOf(newValue), asText(oldValue));
			return;
		}
		if (RECORD.equalsIgnoreCase(definition.Data_Type__c)) {
			checkRecord(definition, String.valueOf(newValue));
			return;
		}
		if (RECORD_TYPE.equalsIgnoreCase(definition.Data_Type__c)) {
			checkRecordType(definition, String.valueOf(newValue));
			return;
		}
		if (RECORD_TYPE_LIST.equalsIgnoreCase(definition.Data_Type__c)) {
			checkRecordTypes(definition, String.valueOf(newValue));
			return;
		}
		if (FIELD_LIST.equalsIgnoreCase(definition.Data_Type__c)) {
			checkFields(definition, String.valueOf(newValue));
			return;
		}
		if (NUMBER_TYPE.equalsIgnoreCase(definition.Data_Type__c)) {
			checkRange(definition, newValue);
			return;
		}
		if (
			!PICKLIST.equalsIgnoreCase(definition.Data_Type__c) ||
			String.isBlank(definition.Picklist_Values__c) ||
			newValue == null
		) {
			return;
		}
		String candidate = String.valueOf(newValue);
		for (String pair : definition.Picklist_Values__c.split(';')) {
			String allowed = pair.trim();
			Integer separator = allowed.indexOf(':');
			if (separator >= 0) {
				allowed = allowed.substring(0, separator).trim();
			}
			if (allowed.equals(candidate)) {
				return;
			}
		}
		throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_InvalidValueError'));
	}

	/**
	 * A number row is refused outside the range its definition ships, whoever saves it, so the
	 * console never shows a value as saved that its reader would clamp.
	 */
	private static void checkRange(Setting_Definition__mdt definition, Object newValue) {
		Decimal candidate;
		try {
			candidate = Decimal.valueOf(String.valueOf(newValue));
		} catch (TypeException notANumber) {
			throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_InvalidValueError'));
		}
		Decimal low = definition.Min_Value__c;
		Decimal high = definition.Max_Value__c;
		if ((low != null && candidate < low) || (high != null && candidate > high)) {
			throw new SettingsException(
				String.format(
					BarnHelp.text('Core', 'Core_Settings_NumberOutOfRange'),
					new List<Object>{
						definition.MasterLabel,
						low == null ? '' : low.stripTrailingZeros().toPlainString(),
						high == null ? '' : high.stripTrailingZeros().toPlainString()
					}
				)
			);
		}
	}

	/**
	 * A Picklist From Field row holds one of its field's active values, or the value already
	 * stored (kept, so a section still saves after the org retires it). While the org does not
	 * have the field, the row is a text box and any text saves.
	 */
	private static void checkFieldPicklist(Setting_Definition__mdt definition, String candidate, String stored) {
		List<Schema.PicklistEntry> active = activeFieldValues(definition);
		// Exact case: the readers compare the stored value case-sensitively.
		if (active == null || (candidate != null && candidate.equals(stored))) {
			return;
		}
		for (Schema.PicklistEntry entry : active) {
			if (entry.getValue().equals(candidate)) {
				return;
			}
		}
		throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_InvalidValueError'));
	}

	/**
	 * The active values of the picklist field a Picklist From Field row names in Record Object
	 * as `Object.Field`, or null when this org has no such object or picklist field, which is
	 * when the console falls back to a text box.
	 */
	public static List<Schema.PicklistEntry> activeFieldValues(Setting_Definition__mdt definition) {
		String source = definition?.Record_Object__c;
		Integer dot = source == null ? -1 : source.indexOf('.');
		if (dot < 1) {
			return null;
		}
		Schema.SObjectType type = typeByName(source.substring(0, dot).trim());
		if (type == null) {
			return null;
		}
		Schema.SObjectField token = type.getDescribe(SObjectDescribeOptions.DEFERRED)
			.fields.getMap()
			.get(source.substring(dot + 1).trim());
		if (token == null) {
			return null;
		}
		Schema.DescribeFieldResult field = token.getDescribe();
		if (field.getType() != Schema.DisplayType.PICKLIST) {
			return null;
		}
		List<Schema.PicklistEntry> active = new List<Schema.PicklistEntry>();
		for (Schema.PicklistEntry entry : field.getPicklistValues()) {
			if (entry.isActive()) {
				active.add(entry);
			}
		}
		return active;
	}

	/**
	 * A Record Name row holds the unique name of one of its object's active records, or the value
	 * already stored (kept, so a section still saves after that record is retired). While the
	 * row is a text box (`namedRecordChoices` is null), any text saves.
	 */
	private static void checkRecordName(Setting_Definition__mdt definition, String candidate, String stored) {
		if (candidate != null && candidate.equals(stored)) {
			return;
		}
		List<SObject> choices = namedRecordChoices(definition);
		if (choices == null) {
			return;
		}
		for (SObject choice : choices) {
			if (String.valueOf(choice.get('DeveloperName')).equals(candidate)) {
				return;
			}
		}
		throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_InvalidValueError'));
	}

	/**
	 * The records a Record Name row offers, by name: Record Object's active ones (where the
	 * object has IsActive), read as the person sees them, with `DeveloperName` and `Name`. Null,
	 * so the console shows a text box, when this org has no such object, the person cannot read
	 * it, or it has more than `recordNameLimit`, so no record is ever out of reach.
	 */
	public static List<SObject> namedRecordChoices(Setting_Definition__mdt definition) {
		Schema.SObjectType type = recordObjectType(definition);
		if (type == null) {
			return null;
		}
		Schema.DescribeSObjectResult describe = type.getDescribe(SObjectDescribeOptions.DEFERRED);
		Map<String, Schema.SObjectField> fields = describe.fields.getMap();
		if (!fields.containsKey('DeveloperName') || !fields.containsKey('Name')) {
			return null;
		}
		String query =
			'SELECT DeveloperName, Name FROM ' +
			describe.getName() +
			(fields.containsKey('IsActive') ? ' WHERE IsActive = true' : '') +
			' ORDER BY Name LIMIT :most';
		try {
			List<SObject> found = Database.queryWithBinds(
				query,
				new Map<String, Object>{ 'most' => recordNameLimit + 1 },
				AccessLevel.USER_MODE
			);
			return found.size() > recordNameLimit ? null : found;
		} catch (Exception unreadable) {
			return null;
		}
	}

	/** A Record row holds the Id of a record of its own object, and nothing else. */
	private static void checkRecord(Setting_Definition__mdt definition, String candidate) {
		Schema.SObjectType expected = recordObjectType(definition);
		Id recordId;
		try {
			recordId = Id.valueOf(candidate);
		} catch (Exception notAnId) {
			throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_InvalidValueError'));
		}
		if (expected == null || recordId.getSObjectType() != expected) {
			throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_InvalidValueError'));
		}
	}

	/**
	 * A Record Type row holds one of the record types it offers, or `Master` for "No record
	 * type". For Account that refuses a person record type and one named Household.
	 * A blank is not checked here: it means "not chosen", and the reader detects one.
	 */
	private static void checkRecordType(Setting_Definition__mdt definition, String candidate) {
		String name = candidate.trim();
		if (String.isBlank(name) || AccountKinds.NO_RECORD_TYPE.equalsIgnoreCase(name)) {
			return;
		}
		for (Schema.RecordTypeInfo info : recordTypeChoices(recordObjectType(definition))) {
			if (info.getDeveloperName() == name) {
				return;
			}
		}
		throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_InvalidValueError'));
	}

	/**
	 * The record types a Record Type row offers, besides "No record type": for Account, the
	 * organization candidates (AccountKinds, never a person or household type), with Core's own
	 * where the org has none; for any other object, its active record types.
	 */
	public static List<Schema.RecordTypeInfo> recordTypeChoices(Schema.SObjectType type) {
		if (type == Account.SObjectType) {
			return AccountKinds.organizationChoices();
		}
		return recordTypes(type);
	}

	/** A Record Type List row names only record types its object has. */
	private static void checkRecordTypes(Setting_Definition__mdt definition, String candidate) {
		Set<String> known = new Set<String>();
		for (Schema.RecordTypeInfo info : recordTypes(recordObjectType(definition))) {
			known.add(info.getDeveloperName());
		}
		for (String name : candidate.split(',')) {
			if (String.isNotBlank(name) && !known.contains(name.trim())) {
				throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_InvalidValueError'));
			}
		}
	}

	/** A Field List row names only fields its object offers. */
	private static void checkFields(Setting_Definition__mdt definition, String candidate) {
		Set<String> known = new Set<String>();
		String own = NamespaceUtil.prefix().toLowerCase();
		for (Schema.DescribeFieldResult field : fieldChoices(recordObjectType(definition))) {
			String name = field.getName().toLowerCase();
			known.add(name);
			// The package's own field may be saved without its prefix, as a shipped value is.
			if (String.isNotBlank(own) && name.startsWith(own)) {
				known.add(name.removeStart(own));
			}
		}
		for (String name : candidate.split(',')) {
			if (String.isNotBlank(name) && !known.contains(name.trim().toLowerCase())) {
				throw new SettingsException(BarnHelp.text('Core', 'Core_Settings_InvalidValueError'));
			}
		}
	}

	/**
	 * The fields a Field List row offers: the object's custom fields and its Name that the
	 * administrator can read, by label.
	 */
	public static List<Schema.DescribeFieldResult> fieldChoices(Schema.SObjectType type) {
		Map<String, Schema.DescribeFieldResult> byLabel = new Map<String, Schema.DescribeFieldResult>();
		if (type == null) {
			return byLabel.values();
		}
		for (Schema.SObjectField token : type.getDescribe(SObjectDescribeOptions.DEFERRED).fields.getMap().values()) {
			Schema.DescribeFieldResult field = token.getDescribe();
			if ((field.isCustom() || field.isNameField()) && field.isAccessible()) {
				byLabel.put(field.getLabel() + '|' + field.getName(), field);
			}
		}
		List<String> labels = new List<String>(byLabel.keySet());
		labels.sort();
		List<Schema.DescribeFieldResult> chosen = new List<Schema.DescribeFieldResult>();
		for (String label : labels) {
			chosen.add(byLabel.get(label));
		}
		return chosen;
	}

	/** The object a Record or Record Type List row is about, or null when this org lacks it. */
	public static Schema.SObjectType recordObjectType(Setting_Definition__mdt definition) {
		return definition == null ? null : typeByName(definition.Record_Object__c);
	}

	/** The active record types of an object an administrator can choose, master excluded. */
	public static List<Schema.RecordTypeInfo> recordTypes(Schema.SObjectType type) {
		List<Schema.RecordTypeInfo> chosen = new List<Schema.RecordTypeInfo>();
		if (type == null) {
			return chosen;
		}
		for (Schema.RecordTypeInfo info : type.getDescribe(SObjectDescribeOptions.DEFERRED).getRecordTypeInfos()) {
			if (info.isActive() && !info.isMaster()) {
				chosen.add(info);
			}
		}
		return chosen;
	}

	/**
	 * True when the caller named Core's settings group (or none). A caller may pass the name with
	 * the package's prefix, as describe gives an object's.
	 */
	private static Boolean isCore(String settingsObject) {
		String name = objectName(settingsObject);
		String own = NamespaceUtil.prefix();
		if (String.isNotBlank(own) && name.startsWithIgnoreCase(own)) {
			name = name.substring(own.length());
		}
		return CORE_SETTINGS_OBJECT.equalsIgnoreCase(name);
	}

	private static String objectName(String settingsObject) {
		return String.isBlank(settingsObject) ? CORE_SETTINGS_OBJECT : settingsObject.trim();
	}

	/**
	 * The object a metadata row names, BarnCRM's own before any other of the same name, cached
	 * per transaction. See `NamespaceUtil.objectType`.
	 */
	@NamespaceAccessible
	public static Schema.SObjectType typeByName(String apiName) {
		return NamespaceUtil.objectType(apiName);
	}

	/**
	 * Forgets the cached settings, so the next read in this transaction comes from the platform.
	 * Nothing is cached across transactions here: the platform's own metadata cache already
	 * serves `getAll()` without a query.
	 */
	@NamespaceAccessible
	public static void clearCaches() {
		cachedCoreValues.clear();
		SettingStore.clearCache();
		ModuleSettings.clearCache();
		cachedCoreDefinitions = null;
	}

	/** The shipped rows for one settings object, by the key each one edits. */
	private static Map<String, Setting_Definition__mdt> definitionsByKey(String objectName) {
		Map<String, Setting_Definition__mdt> rows = new Map<String, Setting_Definition__mdt>();
		for (Setting_Definition__mdt definition : SettingDefinitionSelector.getAll()) {
			Boolean sameObject = objectName(definition.Settings_Object__c).equalsIgnoreCase(objectName);
			if (sameObject && String.isNotBlank(definition.Setting_Key__c)) {
				rows.put(definition.Setting_Key__c.trim().toLowerCase(), definition);
			}
		}
		return rows;
	}

	/**
	 * What an audit row holds for a value that is not set: nothing.
	 *
	 * `asText` answers `''` so that a setting that has never been set and one that was cleared
	 * compare equal and no audit row is written for a save that changed nothing. An audit row is
	 * a different question: an unset setting is null, and the platform stores an empty text field
	 * as null anyway, so writing `''` would have claimed something the record could never say
	 * back. Old and new go through the same call, so a value cleared reads the same as a value
	 * never set, which is what happened.
	 */
	private static String stored(String text) {
		return String.isEmpty(text) ? null : text;
	}

	/** One text form for every value type, so old and new can be compared and audited. */
	public static String asText(Object value) {
		if (value == null) {
			return '';
		}
		// A Date is also `instanceof Datetime` in Apex, so test for Date first: a date setting
		// reads as YYYY-MM-DD, the form a date input takes, not as a midnight GMT date-time.
		if (value instanceof Date) {
			return String.valueOf((Date) value);
		}
		if (value instanceof Datetime) {
			return ((Datetime) value).formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\'');
		}
		return String.valueOf(value);
	}

	public static final String MEMBERSHIP_MODE_DEFAULT = 'Contact';

	@TestVisible
	private static final Set<String> MEMBERSHIP_MODES = new Set<String>{ 'Contact', 'Junction' };

	private static String storedOrDefault(String stored, Set<String> allowed, String fallback) {
		return String.isNotBlank(stored) && allowed.contains(stored) ? stored : fallback;
	}

	/**
	 * Who turned a checkbox setting on and when, as a sentence from its newest Setting Change:
	 * the note a riskier checkbox (one with a Turn On Confirmation) shows while it is on, and a
	 * run log quotes. When the newest change is not a turn on with a time, the note says it was
	 * turned on outside BarnCRM Settings. Read in system mode: the note names the administrator
	 * to whoever reads it, including a run log written for someone else.
	 */
	@NamespaceAccessible
	public static String turnedOnNote(String settingsObject, String key) {
		String settingName = settingsObject + '.' + key;
		List<Setting_Change__c> changes = [
			SELECT New_Value__c, Changed_By__r.Name, Changed_At__c
			FROM Setting_Change__c
			WHERE Setting_Name__c = :settingName
			WITH SYSTEM_MODE
			ORDER BY Changed_At__c DESC, CreatedDate DESC
			LIMIT 1
		];
		if (changes.isEmpty() || changes[0].New_Value__c != 'true' || changes[0].Changed_At__c == null) {
			return BarnHelp.text('Core', 'Core_Settings_TurnedOnUnknown');
		}
		return BarnHelp.text(
			'Core',
			'Core_Settings_TurnedOnBy',
			new List<Object>{ changes[0].Changed_By__r?.Name, changes[0].Changed_At__c.format() }
		);
	}

	/**
	 * Writes one audit row. Callers write a row only when a value actually changed.
	 */
	@NamespaceAccessible
	public static void logChange(String settingName, String oldValue, String newValue) {
		if (String.isBlank(settingName)) {
			return;
		}
		Setting_Change__c change = new Setting_Change__c(
			Setting_Name__c = settingName.left(255),
			Old_Value__c = stored(oldValue),
			New_Value__c = stored(newValue),
			Changed_By__c = UserInfo.getUserId(),
			Changed_At__c = System.now()
		);
		Database.insert(change, AccessLevel.USER_MODE);
	}

	public static String householdMembershipMode() {
		return storedOrDefault(coreText('Household_Membership_Mode__c'), MEMBERSHIP_MODES, MEMBERSHIP_MODE_DEFAULT);
	}
}
