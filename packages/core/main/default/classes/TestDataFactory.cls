/**
 * Shared test data for Core and for every module package.
 *
 * Public and namespace accessible, never global, so a module package's tests can call
 * it without it becoming part of the subscriber-facing API. Test only: it is never on a code path
 * a subscriber runs.
 */
@IsTest
@NamespaceAccessible
public class TestDataFactory {
	/**
	 * The Core settings this suite starts from, put in the settings store for this transaction.
	 * A store value lasts one transaction, so a test class that needs them in every test method
	 * calls this from a static block rather than only from @TestSetup.
	 */
	@NamespaceAccessible
	public static void defaultSettings() {
		putSettings(
			new Map<String, Object>{
				'Coexistence_Mode__c' => SettingsService.COEXISTENCE_MODE_DEFAULT,
				'Household_Membership_Mode__c' => SettingsService.MEMBERSHIP_MODE_DEFAULT,
				'Auto_Create_Households__c' => true,
				'Delete_Empty_Households__c' => true,
				'Household_Name_Pattern__c' => 'The {LastName} Family',
				'Formal_Greeting_Pattern__c' => '{Salutation} {FirstName} {LastName}',
				'Informal_Greeting_Pattern__c' => '{FirstName}',
				'Include_Deceased_In_Name__c' => false,
				'Relationship_Auto_Reciprocal__c' => true
			}
		);
	}

	/**
	 * Puts Core settings in the settings store for this transaction (a null value clears one) and
	 * forgets the cached reads, so the next read sees them. A Core run-state key (such as
	 * `Error_Digest_Last_Run__c`) is saved as state instead, which lasts like any record.
	 */
	@NamespaceAccessible
	public static void putSettings(Map<String, Object> values) {
		Map<String, Object> state = new Map<String, Object>();
		for (String key : values.keySet()) {
			if (SettingsState.isStateKey(key)) {
				state.put(SettingsState.coreKey(key), values.get(key));
			} else {
				SettingsService.setForTest(key, values.get(key));
			}
		}
		SettingsState.put(state);
		SettingsState.clearCache();
		SettingsService.clearCaches();
		AutomationControl.clearCache();
	}

	/** Puts one Core setting in the settings store for this transaction. */
	@NamespaceAccessible
	public static void putSetting(String key, Object value) {
		putSettings(new Map<String, Object>{ key => value });
	}

	/**
	 * The default settings, with automation paused until the given number of hours from now (a
	 * negative number gives a pause that has already expired). Returns when the pause ends.
	 */
	@NamespaceAccessible
	public static Datetime pausedSettings(Integer hoursFromNow) {
		defaultSettings();
		Datetime pausedUntil = System.now().addHours(hoursFromNow);
		savePausedUntil(pausedUntil);
		return pausedUntil;
	}

	/** Saves when automation's pause ends (null for no pause) on the automation control setting. */
	@NamespaceAccessible
	public static void savePausedUntil(Datetime pausedUntil) {
		BarnCRM_Automation_Control__c control = BarnCRM_Automation_Control__c.getOrgDefaults();
		control.Paused_Until__c = pausedUntil;
		// Written as system, as AutomationSettingsWriter does: a test user holds no access to
		// the custom setting itself.
		upsert as system control;
		AutomationControl.clearCache();
	}

	/** When the stored pause of automation ends, or null. */
	@NamespaceAccessible
	public static Datetime pausedUntil() {
		return BarnCRM_Automation_Control__c.getOrgDefaults()?.Paused_Until__c;
	}

	@NamespaceAccessible
	public static Automation_Setting__c automationSetting(String automationName, Boolean enabled) {
		return new Automation_Setting__c(
			Name = automationName,
			Automation_Name__c = automationName,
			Description__c = 'Test automation used by the BarnCRM test suite.',
			Enabled__c = enabled,
			Handler_Class__c = automationName,
			Object_Name__c = 'Error_Log__c',
			Execution_Order__c = 10,
			Is_Package_Default__c = false
		);
	}

	@NamespaceAccessible
	public static List<Automation_Setting__c> insertAutomationSettings(Map<String, Boolean> enabledByName) {
		List<Automation_Setting__c> settings = new List<Automation_Setting__c>();
		for (String automationName : enabledByName.keySet()) {
			settings.add(automationSetting(automationName, enabledByName.get(automationName)));
		}
		insert settings;
		AutomationControl.clearCache();
		return settings;
	}

	/**
	 * A shipped registry entry, built in memory. Custom metadata cannot be inserted by a test,
	 * so tests hand these to `AutomationRegistrySelector.registryOverride`, or, from another
	 * package, to `useRegistry`.
	 */
	@NamespaceAccessible
	public static Automation_Registry__mdt registryEntry(String developerName, Boolean enabled) {
		return new Automation_Registry__mdt(
			DeveloperName = developerName,
			MasterLabel = developerName.replace('_', ' '),
			Description__c = 'Shipped test automation.',
			Handler_Class__c = developerName + 'Handler',
			Object_Name__c = 'Error_Log__c',
			Execution_Order__c = 20,
			Enabled_By_Default__c = enabled
		);
	}

	/**
	 * Makes these in-memory rows the whole registry for the rest of the test, in place of the
	 * shipped one. A module's test cannot set Core's private override itself.
	 */
	@NamespaceAccessible
	public static void useRegistry(List<Automation_Registry__mdt> rows) {
		AutomationRegistrySelector.registryOverride = rows;
		AutomationRegistrySelector.clearCache();
	}

	/**
	 * A user on the least privileged standard profile whose only BarnCRM access comes from the
	 * packaged permission sets named here, so that a test proves what those sets actually grant
	 * rather than what a system administrator profile already allows. Built by
	 * `TestUsers.standardUserWith`.
	 */
	@NamespaceAccessible
	public static User createUser(String lastName, List<String> permissionSetNames) {
		return TestUsers.grantStandardFieldAccess(TestUsers.standardUserWith(lastName, permissionSetNames));
	}

	/**
	 * A user on the running user's own profile, holding the packaged permission sets named here:
	 * the same access the running user has, without being the running user. Built by
	 * `TestUsers.onRunningProfileWith`.
	 *
	 * For a test that has nothing to prove about access, but must not share something the
	 * platform keeps per user with the other test classes running in parallel as the running
	 * user (see "The org test gate" in docs/contributor-guide/ci.md).
	 */
	@NamespaceAccessible
	public static User createUserOnTheRunningUsersProfile(String lastName, List<String> permissionSetNames) {
		return TestUsers.onRunningProfileWith(lastName, permissionSetNames);
	}

	/**
	 * Makes a packaged role assignable inside a test, and hands back the group behind it.
	 *
	 * Test.calculatePermissionSetGroup takes the group's record Id, not its DeveloperName:
	 * given a name it throws System.StringException: Invalid permission set group id. The
	 * package itself never refers to a group by Id (see PermissionSetGroupSelector), so every
	 * test that needs a role has to look the Id up first, which is what this does once for all
	 * of them.
	 *
	 * The group is recalculated only when the platform has not already finished with it, so
	 * this works both in an org where the metadata has just been deployed and in one where the
	 * groups have been settled for weeks.
	 *
	 * @param developerName the DeveloperName of a packaged permission set group
	 * @return the group, ready to be assigned
	 */
	@NamespaceAccessible
	public static PermissionSetGroup prepareRoleGroup(String developerName) {
		List<PermissionSetGroup> groups = [
			SELECT Id, DeveloperName, Status
			FROM PermissionSetGroup
			WHERE DeveloperName = :developerName
			LIMIT 1
		];
		Assert.isFalse(
			groups.isEmpty(),
			'This org does not have the packaged permission set group ' +
				developerName +
				', so no test that hands out that role can prove anything. Deploy the package ' +
				'metadata into the org before running the tests.'
		);
		if (!'Updated'.equalsIgnoreCase(groups[0].Status)) {
			Test.calculatePermissionSetGroup(groups[0].Id);
		}
		return groups[0];
	}

	/**
	 * Error Log records that already exist, so a selector or a tile has something to read.
	 */
	@NamespaceAccessible
	public static List<Error_Log__c> insertErrorLogs(Integer howMany, String status) {
		List<Error_Log__c> logs = new List<Error_Log__c>();
		for (Integer i = 0; i < howMany; i++) {
			logs.add(
				new Error_Log__c(
					Timestamp__c = System.now().addMinutes(-i),
					User__c = UserInfo.getUserId(),
					Context__c = 'Test context ' + i,
					Message__c = 'Something went wrong, number ' + i + '.',
					Technical_Detail__c = 'TestException: number ' + i,
					Severity__c = ErrorLogger.SEVERITY_ERROR,
					Status__c = status
				)
			);
		}
		insert logs;
		return logs;
	}

	/**
	 * Stops the org's own scheduled jobs with these names, inside the test only (a test's
	 * changes are rolled back), so a test that counts or expects no such job starts from none
	 * on an org where BarnCRM is already running them.
	 *
	 * @param jobNames the scheduled job names, such as `ErrorDigestScheduler.JOB_NAME`
	 */
	@NamespaceAccessible
	public static void clearScheduledJobs(List<String> jobNames) {
		for (CronTrigger job : [
			SELECT Id
			FROM CronTrigger
			WHERE CronJobDetail.Name IN :jobNames
			WITH SYSTEM_MODE
		]) {
			TestUsers.abortJob(job.Id);
		}
	}

	/**
	 * The record, saved past the org's duplicate rules when it is inserted or updated. The
	 * tests make look-alike people and organizations on purpose, and an org with a blocking
	 * Contact or Account duplicate rule would otherwise refuse them before the test begins.
	 *
	 * @param record a record a test is about to save
	 * @return the same record
	 */
	@NamespaceAccessible
	public static SObject pastDuplicateRules(SObject record) {
		Database.DMLOptions options = new Database.DMLOptions();
		options.DuplicateRuleHeader.allowSave = true;
		record.setOptions(options);
		return fillOrgRequiredFields(record);
	}

	/**
	 * A person the test is about to save, past duplicate rules with the org's required custom
	 * fields filled (scripts/ci/check-test-data-factory.py). Tests build every
	 * Contact through this, with the field values the test relies on set as usual:
	 * `TestDataFactory.person(new Contact(FirstName = 'Ana', LastName = 'Ortiz'))`.
	 *
	 * @param record the Contact, unsaved
	 * @return the same Contact
	 */
	@NamespaceAccessible
	public static Contact person(Contact record) {
		return (Contact) pastDuplicateRules(record);
	}

	/**
	 * An organization (or any non-household Account) the test is about to save, handled as
	 * person() does.
	 *
	 * @param record the Account, unsaved
	 * @return the same Account
	 */
	@NamespaceAccessible
	public static Account organization(Account record) {
		return (Account) pastDuplicateRules(record);
	}

	/**
	 * A household Account the test is about to save, handled as person() does. The record type
	 * and the other values stay the test's own (HouseholdTestDataFactory.newHousehold builds a
	 * ready household).
	 *
	 * @param record the Account, unsaved
	 * @return the same Account
	 */
	@NamespaceAccessible
	public static Account household(Account record) {
		return (Account) pastDuplicateRules(record);
	}

	private static Map<Schema.SObjectType, List<Schema.DescribeFieldResult>> requiredByType = new Map<Schema.SObjectType, List<Schema.DescribeFieldResult>>();

	/**
	 * Fills every custom field the org requires on this kind of record that the test left
	 * empty, so an organization's own required field (a "Region" every Contact must have) does
	 * not fail BarnCRM's tests during a production install (Admin
	 * Guide, Installing BarnCRM, If a Test Fails). A field is required when the platform needs
	 * a value on insert: not nillable, createable, and with no default. Text, number, date,
	 * email, phone, URL and picklist fields get a plain sample value; a required lookup cannot
	 * be filled and is left alone (the install pre-check reports it). A value the test set is
	 * never changed, and standard fields are the test's own business.
	 *
	 * @param record a record a test is about to save
	 * @return the same record
	 */
	@NamespaceAccessible
	public static SObject fillOrgRequiredFields(SObject record) {
		for (Schema.DescribeFieldResult field : requiredCustomFields(record.getSObjectType())) {
			if (record.get(field.getName()) != null) {
				continue;
			}
			Object value = sampleValue(field.getType(), field.getLength(), firstActiveValue(field.getPicklistValues()));
			if (value != null) {
				record.put(field.getName(), value);
			}
		}
		return record;
	}

	private static List<Schema.DescribeFieldResult> requiredCustomFields(Schema.SObjectType kind) {
		List<Schema.DescribeFieldResult> required = requiredByType.get(kind);
		if (required == null) {
			required = new List<Schema.DescribeFieldResult>();
			for (Schema.SObjectField token : kind.getDescribe().fields.getMap().values()) {
				Schema.DescribeFieldResult field = token.getDescribe();
				// A person account field (__pc) belongs to the Contact side and is refused on a
				// business account, so it is left to the test.
				if (
					field.isCustom() &&
					!field.getName().endsWithIgnoreCase('__pc') &&
					!field.isNillable() &&
					field.isCreateable() &&
					!field.isDefaultedOnCreate()
				) {
					required.add(field);
				}
			}
			requiredByType.put(kind, required);
		}
		return required;
	}

	/** The default active picklist value, else the first active one, else null. */
	@TestVisible
	private static String firstActiveValue(List<Schema.PicklistEntry> entries) {
		String first;
		for (Schema.PicklistEntry entry : entries) {
			if (entry.isActive() && entry.isDefaultValue()) {
				return entry.getValue();
			}
			if (entry.isActive() && first == null) {
				first = entry.getValue();
			}
		}
		return first;
	}

	/**
	 * A plain value for a required field of this type, or null when no sample value would be
	 * right (a lookup, a compound or binary field).
	 */
	@TestVisible
	private static Object sampleValue(Schema.DisplayType type, Integer length, String picklistValue) {
		switch on type {
			when STRING, TEXTAREA, ENCRYPTEDSTRING {
				return length != null && length > 0 && length < 4 ? 'Test'.left(length) : 'Test';
			}
			when EMAIL {
				return 'barncrm.test@example.com';
			}
			when PHONE {
				return '555-0100';
			}
			when URL {
				return 'https://example.com';
			}
			when INTEGER {
				return 0;
			}
			when DOUBLE, CURRENCY, PERCENT {
				return 0.0;
			}
			when LONG {
				return 0L;
			}
			when DATE {
				return Date.today();
			}
			when DATETIME {
				return System.now();
			}
			when TIME {
				return Time.newInstance(9, 0, 0, 0);
			}
			when PICKLIST, MULTIPICKLIST {
				return picklistValue;
			}
			when else {
				return null;
			}
		}
	}
}
