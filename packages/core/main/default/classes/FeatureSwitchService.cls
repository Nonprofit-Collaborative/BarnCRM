/**
 * The Core features of BarnCRM Settings, General, Features and of first-run setup (edition gates visibility): one place that knows what each feature covers and turns it on.
 *
 * A feature comes with Core; a module is a separate package with its own on and off (the
 * Module Manager). Features are off on a new install until an administrator turns them on, and
 * turning one on is one-way. `Features_Turned_On__c` lists the keys that are on: `None` means
 * none is (a new install before first-run setup), and `NoneChosen` means none is and first-run
 * setup is finished (every feature was unticked). Post-install fills a blank list
 * (`fillBlankList`), so a blank list means no feature is on.
 *
 * Two kinds of feature:
 * - a tool (Data Manager, Duplicate Matching, Governance Hub), whose tabs `TabAccessService` gives
 *   once it is on (Org Optimizer and Health Check are a module: installing it turns them on).
 *   Governance Hub keeps a catalog row (`BarnCRM_Module__mdt`, folder `core`) for its access
 *   sets and seam classes; the row counts only while the feature is on (`catalogRowsOff`);
 * - a Core feature group, whose Automation Registry switches are turned on with it and whose
 *   automations do not run while it is off (`automationsOff`, read by `AutomationControl`).
 *   A group can also carry an access set: Household Upkeep carries `BarnCRM_Households`, which
 *   shows the Households tab.
 *   Validations that enforce a rule belong to no group; the rollup automations belong to the
 *   BarnCRM Rollup Builder module.
 *
 * While a feature is off its rows in BarnCRM Settings are hidden (`hiddenSettingRows`). The
 * list is owner-overridable: it is held here, in one place, so a change is one edit.
 */
@NamespaceAccessible
public with sharing class FeatureSwitchService {
	public static final String KIND_TOOL = 'Tool';
	public static final String KIND_FEATURE = 'Feature';

	public static final String DATA_MANAGER = 'DataManager';
	public static final String DUPLICATE_REVIEW = 'DuplicateReview';
	@NamespaceAccessible
	public static final String HOUSEHOLD_UPKEEP = 'HouseholdUpkeep';
	public static final String ADDRESSES = 'Addresses';
	@NamespaceAccessible
	public static final String RELATIONSHIPS = 'Relationships';
	public static final String AFFILIATIONS = 'Affiliations';
	public static final String PREFERRED_EMAIL = 'PreferredEmail';
	public static final String GOVERNANCE_HUB = 'GovernanceHub';

	/** What a new install stores until first-run setup: no feature is on. */
	public static final String NONE_ON = 'None';

	/**
	 * What first-run setup stores when the administrator finished it with every feature
	 * unticked: still no feature on, but setup is done, so the window does not come back.
	 * Turning any feature on later replaces it with that feature's key.
	 */
	public static final String NONE_CHOSEN = 'NoneChosen';

	private static final String ON_KEY = 'Features_Turned_On__c';

	/** Raised for a key that is not a Core feature. */
	public virtual class FeatureSwitchException extends Exception {
	}

	/** Raised for a feature that cannot be turned on yet; its message says why. */
	public class FeatureBlockedException extends FeatureSwitchException {
	}

	/** One feature: what it covers. */
	public class Item {
		public String key;
		public String kind;
		/**
		 * The access sets a feature carries: the BarnCRM Tab sets of a tool,
		 * or the Households set of Household Upkeep. Given while the feature is on.
		 */
		public List<String> tabSets = new List<String>();
		/** The Automation Registry names a feature group runs. */
		public List<String> automations = new List<String>();
		/** The Setting Definition DeveloperNames hidden while the feature is off. */
		public List<String> settingRows = new List<String>();
		/** The module catalog row that counts only while the feature is on, or null. */
		public String catalogRow;

		Item(String key, String kind) {
			this.key = key;
			this.kind = kind;
		}

		Item tabs(List<String> names) {
			this.tabSets = names;
			return this;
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

	/** The three tools, in the order General lists them. */
	public static List<Item> tools() {
		return new List<Item>{
			new Item(DATA_MANAGER, KIND_TOOL)
				.tabs(
					new List<String>{
						TabAccessService.DATA_MANAGER_TAB,
						TabAccessService.IMPORT_TAB,
						TabAccessService.FIND_TAB,
						TabAccessService.BULK_UPDATE_TAB
					}
				)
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
						'Find_Export_Row_Limit',
						'Backup_Runs_Kept',
						'Backup_Remove_Sent_Files',
						'Skip_Backup_Before_Archive'
					}
				),
			new Item(DUPLICATE_REVIEW, KIND_TOOL)
				.tabs(new List<String>{ TabAccessService.DUPLICATE_MATCHING_TAB })
				.rows(new List<String>{ 'Duplicate_Review' }),
			new Item(GOVERNANCE_HUB, KIND_TOOL)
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

	/** The five Core feature groups, in the order General lists them. */
	public static List<Item> featureGroups() {
		return new List<Item>{
			new Item(HOUSEHOLD_UPKEEP, KIND_FEATURE)
				.tabs(new List<String>{ TabAccessService.HOUSEHOLDS_SET })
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
			new Item(ADDRESSES, KIND_FEATURE)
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
			new Item(RELATIONSHIPS, KIND_FEATURE)
				.runs(new List<String>{ 'Relationship_Reciprocal' })
				.rows(new List<String>{ 'Relationship_Auto_Reciprocal' }),
			new Item(AFFILIATIONS, KIND_FEATURE).runs(new List<String>{ 'Affiliation_Primary' }),
			new Item(PREFERRED_EMAIL, KIND_FEATURE)
				.runs(
					new List<String>{
						'Preferred_Email_Contact',
						'Preferred_Email_Person_Account',
						'Preferred_Phone_Contact'
					}
				)
		};
	}

	/** Every feature: the tools, then the groups. */
	public static List<Item> all() {
		List<Item> features = tools();
		features.addAll(featureGroups());
		return features;
	}

	/** The feature with this key, or null when there is none. */
	public static Item item(String key) {
		for (Item candidate : all()) {
			if (candidate.key.equalsIgnoreCase(key)) {
				return candidate;
			}
		}
		return null;
	}

	/**
	 * Test seam: a test runs in an org whose list post-install never filled, so a blank list
	 * reads as every feature on there unless a test of the blank list turns this off.
	 */
	@TestVisible
	private static Boolean blankIsAllOnInTests = true;

	/** The keys of the features that are on, lower case. */
	public static Set<String> featuresOn() {
		Set<String> keys = new Set<String>();
		String stored = SettingsService.coreText('Features_Turned_On__c');
		if (String.isBlank(stored)) {
			if (Test.isRunningTest() && blankIsAllOnInTests) {
				stored = String.join(allKeys(), ',');
			} else {
				return keys;
			}
		}
		for (String part : stored.split(',')) {
			String key = part.trim();
			if (String.isNotBlank(key) && key != NONE_ON && key != NONE_CHOSEN) {
				keys.add(key.toLowerCase());
			}
		}
		return keys;
	}

	/**
	 * Whether first-run setup is still to be finished as far as features go: the list holds
	 * `None`, which only a new install stores.
	 */
	public static Boolean awaitingFirstRun() {
		String stored = SettingsService.coreText('Features_Turned_On__c');
		return stored != null && stored.trim() == NONE_ON;
	}

	/**
	 * First-run setup's save: turns the ticked features on and always leaves the list saying
	 * setup is done, as `NoneChosen` when nothing was ticked, so the window cannot loop.
	 */
	public static void finishFirstRun(Set<String> keys) {
		Set<String> allowed = new Set<String>();
		for (String key : keys == null ? new Set<String>() : keys) {
			// A feature that cannot be turned on yet is left out rather than failing the save;
			// its row says why.
			if (blockedReason(key) == null) {
				allowed.add(key);
			}
		}
		if (!allowed.isEmpty()) {
			turnOn(allowed);
		}
		if (awaitingFirstRun()) {
			SettingsService.saveSystemValue(ON_KEY, NONE_CHOSEN);
		}
	}

	/** Whether the feature is on. */
	@NamespaceAccessible
	public static Boolean isOn(String key) {
		return String.isNotBlank(key) && featuresOn().contains(key.toLowerCase());
	}

	/**
	 * Why the feature cannot be turned on now, or null. Household Upkeep waits while NPSP
	 * households are in use, so NPSP and BarnCRM never both make
	 * a household for the same person.
	 */
	public static String blockedReason(String key) {
		if (String.isNotBlank(key) && key.equalsIgnoreCase(HOUSEHOLD_UPKEEP) && NpspHouseholdSource.householdsInUse()) {
			return BarnHelp.text('Core', 'Core_Feature_HouseholdUpkeep_NpspBlocked');
		}
		return null;
	}

	/** Turns one feature on, for good. Callers check Manage BarnCRM Settings first. */
	@NamespaceAccessible
	public static void turnOn(String key) {
		turnOn(new Set<String>{ key });
	}

	/**
	 * Turns features on, for good: lists them, switches on their automations and queues their
	 * tabs. One already on changes nothing. Used by General and by first-run setup.
	 */
	@NamespaceAccessible
	public static void turnOn(Set<String> keys) {
		Set<String> current = featuresOn();
		List<Item> newlyOn = new List<Item>();
		Set<String> newKeys = new Set<String>();
		for (String key : keys) {
			Item feature = item(key);
			if (feature == null) {
				throw new FeatureSwitchException(BarnHelp.text('Core', 'Core_Feature_UnknownKeyError'));
			}
			String lower = feature.key.toLowerCase();
			if (!current.contains(lower) && !newKeys.contains(lower)) {
				String blocked = blockedReason(feature.key);
				if (blocked != null) {
					throw new FeatureBlockedException(blocked);
				}
				newlyOn.add(feature);
				newKeys.add(lower);
			}
		}
		if (newlyOn.isEmpty()) {
			return;
		}
		List<String> stored = new List<String>();
		Boolean tabsChange = false;
		for (Item feature : all()) {
			String lower = feature.key.toLowerCase();
			if (current.contains(lower) || newKeys.contains(lower)) {
				stored.add(feature.key);
			}
		}
		// The list is a store save, a setup operation: held back and sent after the switch
		// records below, which the platform would refuse after it (mixed DML). It reads back at
		// once. A caller already collecting (first-run setup) sends it with its own saves.
		SettingsService.collectSaves();
		try {
			SettingsService.saveSystemValue(ON_KEY, String.join(stored, ','));
			AutomationControl.clearCache();
			Boolean defaultsEnsured = false;
			for (Item feature : newlyOn) {
				tabsChange = tabsChange || !feature.tabSets.isEmpty();
				if (feature.automations.isEmpty()) {
					continue;
				}
				if (!defaultsEnsured) {
					AutomationControl.ensureDefaults();
					defaultsEnsured = true;
				}
				for (String automation : feature.automations) {
					AutomationControl.setEnabled(automation, true);
				}
			}
			if (tabsChange) {
				TabAccessService.requestSync();
			}
			// People added while household upkeep was off have no household: one batch gives
			// them one, as the trigger would have (it never throws).
			if (newKeys.contains(HOUSEHOLD_UPKEEP.toLowerCase())) {
				HouseholdCatchUpBatch.enqueue();
			}
			// Governance Hub's setup: its templates, and its sets for the person turning it on and
			// for BarnCRM's roles (queued). It never throws.
			if (newKeys.contains(GOVERNANCE_HUB.toLowerCase())) {
				new CorporateHubPostInstall().runSetup(UserInfo.getUserId());
			}
			SettingsService.sendCollected();
		} finally {
			SettingsService.stopCollecting();
		}
	}

	/** Marks a new install: no feature on until first-run setup (`fillBlankList`). */
	public static void markNewInstall() {
		fillBlankList(true);
	}

	/**
	 * Post-install's fill of a blank list: a new install stores `None`, no feature on until
	 * first-run setup; an org already in use stores every feature's key, as it has run with them
	 * on. A list that has a value is left as it is.
	 */
	public static void fillBlankList(Boolean isNewInstall) {
		if (String.isBlank(SettingsService.coreText('Features_Turned_On__c'))) {
			SettingsService.saveBookkeeping(
				new Map<String, Object>{ ON_KEY => isNewInstall ? NONE_ON : String.join(allKeys(), ',') }
			);
		}
	}

	private static List<String> allKeys() {
		List<String> keys = new List<String>();
		for (Item feature : all()) {
			keys.add(feature.key);
		}
		return keys;
	}

	/** The access sets (tab sets and the Households set) whose feature is on. */
	public static Set<String> tabSetsOn() {
		Set<String> names = new Set<String>();
		Set<String> turnedOn = featuresOn();
		for (Item feature : all()) {
			if (turnedOn.contains(feature.key.toLowerCase())) {
				names.addAll(feature.tabSets);
			}
		}
		return names;
	}

	/**
	 * The module catalog rows, lower case, of the features that are off: the module seams and
	 * the access sync skip them (`ModuleExtensions`), and the module list leaves them out.
	 */
	public static Set<String> catalogRowsOff() {
		Set<String> names = new Set<String>();
		Set<String> turnedOn = featuresOn();
		for (Item feature : all()) {
			if (feature.catalogRow != null && !turnedOn.contains(feature.key.toLowerCase())) {
				names.add(feature.catalogRow.toLowerCase());
			}
		}
		return names;
	}

	/** The automations, lower case, of the features that are off. */
	public static Set<String> automationsOff() {
		Set<String> names = new Set<String>();
		Set<String> turnedOn = featuresOn();
		for (Item feature : all()) {
			if (!turnedOn.contains(feature.key.toLowerCase())) {
				for (String automation : feature.automations) {
					names.add(automation.toLowerCase());
				}
			}
		}
		return names;
	}

	/** The Setting Definition DeveloperNames hidden because their feature is off. */
	public static Set<String> hiddenSettingRows() {
		Set<String> hidden = new Set<String>();
		Set<String> turnedOn = featuresOn();
		for (Item feature : all()) {
			if (!turnedOn.contains(feature.key.toLowerCase())) {
				hidden.addAll(feature.settingRows);
			}
		}
		return hidden;
	}
}
