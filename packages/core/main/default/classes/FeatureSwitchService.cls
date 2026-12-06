/**
 * The Core switches of BarnCRM Settings: one place that knows what each one covers.
 *
 * Each switch is an ordinary "Turn on ..." checkbox setting, off on a new install and
 * reversible: an administrator turns it on and off in BarnCRM Settings, and Getting Started
 * turns on the ones ticked there (`turnOn`). A module is a separate package with its own on and
 * off (the Module Manager).
 *
 * Two kinds of switch:
 * - a tool (Data Manager, Duplicate Manager, Governance Hub). The tool's tabs come with the
 *   permission sets that open it; while it is off its pages say so and point to Settings
 *   (`FeatureController.isOn`). Governance Hub keeps a catalog row (`BarnCRM_Module__mdt`,
 *   folder `core`) for its access sets and seam classes; the row counts only while it is on
 *   (`catalogRowsOff`);
 * - a Core feature group, whose Automation Registry switches are turned on with it and off with
 *   it, and whose automations do not run while it is off (`automationsOff`, read by
 *   `AutomationControl`), so nothing runs before an administrator turns it on.
 *   Validations that enforce a rule belong to no group; the rollup automations belong to the
 *   BarnCRM Rollup Builder module.
 *
 * Saving a switch from the console or Getting Started runs `apply` inside the save
 * (`SettingsService`), as the administrator. While a switch is off its rows in BarnCRM Settings
 * are hidden (`hiddenSettingRows`), all but the switch itself.
 */
public with sharing class FeatureSwitchService {
	public static final String DATA_MANAGER = 'DataManager';
	public static final String DUPLICATE_REVIEW = 'DuplicateReview';
	public static final String HOUSEHOLD_UPKEEP = 'HouseholdUpkeep';
	public static final String ADDRESSES = 'Addresses';
	public static final String RELATIONSHIPS = 'Relationships';
	public static final String AFFILIATIONS = 'Affiliations';
	public static final String PREFERRED_EMAIL = 'PreferredEmail';
	public static final String GOVERNANCE_HUB = 'GovernanceHub';

	/** Raised for a key that is not a Core switch. */
	public virtual class FeatureSwitchException extends Exception {
	}

	/** Raised for a switch that cannot be turned on yet; its message says why. */
	public class FeatureBlockedException extends FeatureSwitchException {
	}

	/** One switch: its setting and what it covers. */
	public class Item {
		public String key;
		/** The checkbox setting's key on its Setting Definition row (`Households_Enabled__c`). */
		public String settingKey;
		/** The Automation Registry names a feature group runs. */
		public List<String> automations = new List<String>();
		/** The Setting Definition DeveloperNames hidden while the switch is off. */
		public List<String> settingRows = new List<String>();
		/** The module catalog row that counts only while the switch is on, or null. */
		public String catalogRow;

		Item(String key, String settingKey) {
			this.key = key;
			this.settingKey = settingKey;
		}

		/** The Setting Definition DeveloperName of the switch: its key without `__c`. */
		public String rowName() {
			return settingKey.removeEndIgnoreCase('__c');
		}

		Item runs(List<String> names) {
			this.automations = names;
			return this;
		}

		Item rows(List<String> names) {
			this.settingRows = names;
			return this;
		}

		Item catalog(String rowName) {
			this.catalogRow = rowName;
			return this;
		}
	}

	/** The three tools, in the order Getting Started lists them. */
	public static List<Item> tools() {
		return new List<Item>{
			new Item(DATA_MANAGER, 'Data_Manager_Enabled__c')
				.rows(
					new List<String>{
						'Import_Wizard',
						'Import_Chunk_Size',
						'Import_Trial_Rows',
						'Import_Row_Deletion',
						'Import_Undo_Retention_Days',
						'Import_History_Retention_Days',
						'Bulk_Chunk_Size',
						'Bulk_Update_Run_Limit',
						'Bulk_Delete_Run_Limit',
						'Find_Export_Row_Limit'
					}
				),
			new Item(DUPLICATE_REVIEW, 'Duplicate_Manager_Enabled__c').rows(new List<String>{ 'Duplicate_Review' }),
			new Item(GOVERNANCE_HUB, 'Governance_Hub_Enabled__c')
				.catalog('CorporateHub')
				.runs(new List<String>{ 'Data_Breach_Bell', 'Data_Subject_Request_Due' })
				.rows(
					new List<String>{
						'CorporateHub_Reminders_Enabled',
						'CorporateHub_Reminder_Days',
						'CorporateHub_Acknowledgment_Days'
					}
				)
		};
	}

	/** The five Core feature groups, in the order Getting Started lists them. */
	public static List<Item> featureGroups() {
		return new List<Item>{
			new Item(HOUSEHOLD_UPKEEP, 'Households_Enabled__c')
				.runs(
					new List<String>{
						'AccountTriggerHandler',
						'ContactTriggerHandler',
						'HouseholdMemberTriggerHandler'
					}
				)
				.rows(
					new List<String>{
						'Auto_Create_Households',
						'Delete_Empty_Households',
						'Include_Deceased_In_Name',
						'Keep_Households_Of_Deleted_People',
						'Household_Naming_Preview',
						'Household_Name_Pattern',
						'Formal_Greeting_Pattern',
						'Informal_Greeting_Pattern'
					}
				),
			new Item(ADDRESSES, 'Addresses_Enabled__c')
				.runs(
					new List<String>{
						'Account_Address_Capture',
						'Account_Address_Delete',
						'Address_Default_Propagation',
						'Contact_Address_Capture',
						'Contact_Address_Delete'
					}
				)
				.rows(
					new List<String>{
						'Contact_Address_Change_Behavior',
						'Address_Delete_Behavior',
						'Seasonal_Addresses',
						'Seasonal_Address_Job'
					}
				),
			new Item(RELATIONSHIPS, 'Relationships_Enabled__c')
				.runs(new List<String>{ 'Relationship_Reciprocal' })
				.rows(new List<String>{ 'Relationship_Auto_Reciprocal' }),
			new Item(AFFILIATIONS, 'Affiliations_Enabled__c').runs(new List<String>{ 'Affiliation_Primary' }),
			new Item(PREFERRED_EMAIL, 'Preferred_Email_Enabled__c')
				.runs(
					new List<String>{
						'Preferred_Email_Contact',
						'Preferred_Email_Person_Account',
						'Preferred_Phone_Contact'
					}
				)
		};
	}

	/** Every switch: the tools, then the groups. */
	public static List<Item> all() {
		List<Item> features = tools();
		features.addAll(featureGroups());
		return features;
	}

	/** The switch with this key, or null when there is none. */
	public static Item item(String key) {
		if (String.isBlank(key)) {
			return null;
		}
		for (Item candidate : all()) {
			if (candidate.key.equalsIgnoreCase(key)) {
				return candidate;
			}
		}
		return null;
	}

	/** The switch whose setting has this key (any case), or null when there is none. */
	private static Item itemForSetting(String settingKey) {
		for (Item candidate : all()) {
			if (candidate.settingKey.equalsIgnoreCase(settingKey)) {
				return candidate;
			}
		}
		return null;
	}

	/**
	 * Test seam: a test runs in an org that saved no settings, so a switch with no saved value
	 * reads as on there, unless a test of the shipped default turns this off.
	 */
	@TestVisible
	private static Boolean unsavedIsOnInTests = true;

	/** Whether the switch is on: its saved value, else its shipped default (off). */
	public static Boolean isOn(String key) {
		Item feature = item(key);
		if (feature == null) {
			return false;
		}
		if (Test.isRunningTest() && unsavedIsOnInTests && !SettingStore.has(feature.rowName())) {
			return true;
		}
		return SettingsService.coreFlag(feature.settingKey);
	}

	/** The keys of the switches that are on, lower case. */
	public static Set<String> featuresOn() {
		Set<String> keys = new Set<String>();
		for (Item feature : all()) {
			if (isOn(feature.key)) {
				keys.add(feature.key.toLowerCase());
			}
		}
		return keys;
	}

	/**
	 * Why the switch cannot be turned on now, or null. Household Upkeep waits while NPSP
	 * households are in use, so NPSP and BarnCRM never both make a household for the same person.
	 */
	public static String blockedReason(String key) {
		if (String.isNotBlank(key) && key.equalsIgnoreCase(HOUSEHOLD_UPKEEP) && NpspHouseholdSource.householdsInUse()) {
			return BarnHelp.text('Core', 'Core_Feature_HouseholdUpkeep_NpspBlocked');
		}
		return null;
	}

	/** Turns one switch on. Callers check Manage BarnCRM Settings first. */
	public static void turnOn(String key) {
		turnOn(new Set<String>{ key });
	}

	/**
	 * Turns switches on: saves each checkbox on, which runs `apply` inside the save. One
	 * already on changes nothing. Used by Start BarnCRM in Getting Started.
	 */
	public static void turnOn(Set<String> keys) {
		Map<String, Object> values = new Map<String, Object>();
		for (String key : keys == null ? new Set<String>() : keys) {
			Item feature = item(key);
			if (feature == null) {
				throw new FeatureSwitchException(BarnHelp.text('Core', 'Core_Feature_UnknownKeyError'));
			}
			values.put(feature.settingKey, true);
		}
		if (!values.isEmpty()) {
			SettingsService.saveValues(values);
		}
	}

	/**
	 * The switches a save changes, by key, with the value each takes: only those whose value
	 * really changes, read against the value in force now. `values` is keyed by setting key.
	 */
	public static Map<String, Boolean> changing(Map<String, Object> values) {
		Map<String, Boolean> changes = new Map<String, Boolean>();
		if (values == null || values.isEmpty()) {
			return changes;
		}
		for (String settingKey : values.keySet()) {
			Item feature = itemForSetting(settingKey);
			if (feature == null) {
				continue;
			}
			Boolean target = values.get(settingKey) == true;
			if (target != isOn(feature.key)) {
				changes.put(feature.key, target);
			}
		}
		return changes;
	}

	/**
	 * Refuses a save that turns on a switch that cannot be turned on yet (`blockedReason`),
	 * before anything is written.
	 */
	public static void refuseIfBlocked(Map<String, Boolean> changes) {
		for (String key : changes.keySet()) {
			String blocked = changes.get(key) == true ? blockedReason(key) : null;
			if (blocked != null) {
				throw new FeatureBlockedException(blocked);
			}
		}
	}

	/**
	 * What a switch change does, run inside the save once the new values read back: a group's
	 * Automation Registry switches follow it on and off; turning household upkeep on gives a
	 * household to everyone added while it was off; turning Governance Hub on runs its setup.
	 * Writes records, so the caller sends the store save after it (mixed DML).
	 */
	public static void apply(Map<String, Boolean> changes) {
		if (changes == null || changes.isEmpty()) {
			return;
		}
		AutomationControl.clearCache();
		Boolean defaultsEnsured = false;
		for (String key : changes.keySet()) {
			Item feature = item(key);
			if (feature == null || feature.automations.isEmpty()) {
				continue;
			}
			if (!defaultsEnsured) {
				AutomationControl.ensureDefaults();
				defaultsEnsured = true;
			}
			for (String automation : feature.automations) {
				AutomationControl.setEnabled(automation, changes.get(key));
			}
		}
		// People added while household upkeep was off have no household: one batch gives them
		// one, as the trigger would have (it never throws).
		if (changes.get(HOUSEHOLD_UPKEEP) == true) {
			HouseholdCatchUpBatch.enqueue();
		}
		// Governance Hub's setup: its templates, and its sets for the person turning it on and
		// for BarnCRM's roles (queued). It never throws.
		if (changes.get(GOVERNANCE_HUB) == true) {
			new CorporateHubPostInstall().runSetup(UserInfo.getUserId());
		}
	}

	/**
	 * The module catalog rows, lower case, of the switches that are off: the module seams and
	 * the access sync skip them (`ModuleExtensions`), and the module list leaves them out.
	 */
	public static Set<String> catalogRowsOff() {
		Set<String> names = new Set<String>();
		for (Item feature : all()) {
			if (feature.catalogRow != null && !isOn(feature.key)) {
				names.add(feature.catalogRow.toLowerCase());
			}
		}
		return names;
	}

	/** The automations, lower case, of the switches that are off. */
	public static Set<String> automationsOff() {
		Set<String> names = new Set<String>();
		for (Item feature : all()) {
			if (!isOn(feature.key)) {
				for (String automation : feature.automations) {
					names.add(automation.toLowerCase());
				}
			}
		}
		return names;
	}

	/** The Setting Definition DeveloperNames hidden because their switch is off. */
	public static Set<String> hiddenSettingRows() {
		Set<String> hidden = new Set<String>();
		for (Item feature : all()) {
			if (!isOn(feature.key)) {
				hidden.addAll(feature.settingRows);
			}
		}
		return hidden;
	}

	/**
	 * Refuses, with the words the tool's off panel shows, while the switch is off: called first
	 * by a tool's entry points that change records, so turning the tool off stops them and not
	 * only its pages. Reads stay open.
	 */
	public static void requireOn(String key) {
		if (!isOn(key)) {
			throw new FeatureSwitchException(
				BarnHelp.text('Core', 'Core_Feature_ToolOff', new List<Object>{ FeatureController.nameOf(key) })
			);
		}
	}
}
