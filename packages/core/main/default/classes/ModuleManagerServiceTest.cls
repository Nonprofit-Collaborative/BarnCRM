/**
 * Maria turns a module off and on in the Module Manager and checks what removing it would
 * delete. No real module is needed: Volunteers is made present by the console row it
 * would ship, and its automation is a test handler on Contact.
 */
@IsTest(testFor='ApexClass:ModuleManagerService')
private class ModuleManagerServiceTest {
	private static final String MODULE = 'Volunteers';

	@TestSetup
	static void grantPermission() {
		System.runAs(TestUsers.admin()) {
			SettingsTestPermissions.grantTo('C24_Module_Manager_Test', UserInfo.getUserId());
		}
	}

	private static void volunteersInstalled() {
		SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
			new Setting_Definition__mdt(
				DeveloperName = 'Volunteers_Shift_Reminder_Days',
				Setting_Key__c = 'Shift_Reminder_Days__c',
				Settings_Object__c = 'Example_Settings__c',
				Section__c = 'Volunteers',
				Module__c = MODULE,
				Data_Type__c = 'Number'
			)
		};
		ModuleDetectionService.givingPresentOverride = false;
	}

	private static Automation_Registry__mdt volunteerAutomation(Boolean alwaysRuns) {
		Automation_Registry__mdt entry = TestDataFactory.registryEntry('Volunteer_Test', true);
		entry.Handler_Class__c = 'TestRegisteredHandler';
		entry.Object_Name__c = 'Contact';
		entry.Module__c = MODULE;
		entry.Always_Runs__c = alwaysRuns;
		AutomationRegistrySelector.registryOverride = new List<Automation_Registry__mdt>{ entry };
		return entry;
	}

	private static List<Contact> people(Integer howMany, String batch) {
		List<Contact> rows = new List<Contact>();
		for (Integer i = 0; i < howMany; i++) {
			rows.add(TestDataFactory.person(new Contact(FirstName = batch, LastName = 'Volunteer ' + i)));
		}
		return rows;
	}

	private static ModuleManagerService.ModuleStatus row(String name) {
		for (ModuleManagerService.ModuleStatus status : ModuleManagerService.getModules()) {
			if (status.name == name) {
				return status;
			}
		}
		return null;
	}

	@IsTest
	static void saysWhatEachModuleIsDoing() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			SettingsService.saveSystemValue(ModuleDetectionService.KEY_SHOW_NONPROFIT_MODULES, false);

			Test.startTest();
			ModuleManagerService.ModuleStatus before = row(MODULE);
			ModuleManagerService.turnOff(MODULE);
			ModuleManagerService.ModuleStatus after = row(MODULE);
			ModuleManagerService.ModuleStatus core = row('Core');
			Test.stopTest();

			Assert.areEqual(ModuleManagerService.STATUS_ON, before.status, 'Installed means on');
			Assert.areEqual(ModuleManagerService.STATUS_OFF, after.status, 'Turned off is shown');
			Assert.isTrue(after.canSwitch, 'An installed module can be switched');
			Assert.areEqual(ModuleManagerService.STATUS_ON, core.status, 'Core is always on');
			Assert.isFalse(core.canSwitch, 'And cannot be switched');
			Assert.isNull(row('Giving'), 'With the nonprofit modules hidden, Giving, not installed, is not offered');
		}
	}

	@IsTest
	static void turningAModuleOffStopsItsAutomationForABulkSave() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			volunteerAutomation(false);
			ModuleManagerService.turnOff(MODULE);
			TestRegisteredHandler.reset();

			Test.startTest();
			insert people(200, 'Off');
			Test.stopTest();

			Assert.areEqual(0, TestRegisteredHandler.runCount, 'Nothing of the module ran for 200 people');
			Assert.isFalse(AutomationControl.isEnabled('Volunteer_Test'), 'Its automation reads as off');
		}
	}

	@IsTest
	static void turningItBackOnRestoresItsAutomation() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			volunteerAutomation(false);
			ModuleManagerService.turnOff(MODULE);
			SettingStore.dmlAtLastSend = null;
			ModuleManagerService.turnOn(MODULE);
			Integer dmlAfterTurnOn = Limits.getDmlStatements();
			TestRegisteredHandler.reset();

			Test.startTest();
			insert people(200, 'On');
			Test.stopTest();

			// The switch row is written before the settings save is sent, never after it (mixed DML).
			Assert.areEqual(SettingStore.dmlAtLastSend, dmlAfterTurnOn, 'No record is written after the save is sent');
			Assert.areEqual(200, TestRegisteredHandler.handledIds.size(), 'All 200 were handled');
			Assert.areEqual(
				1,
				[
					SELECT COUNT()
					FROM Automation_Setting__c
					WHERE Automation_Name__c = 'Volunteer_Test'
				],
				'Turning on creates the switch row a module needs'
			);
			Assert.areEqual(ModuleManagerService.STATUS_ON, row(MODULE).status, 'And it reads as on');
		}
	}

	/**
	 * An engine recording the modules it is told are on again, that also
	 * stands in for the module's access sync.
	 */
	private class TurnOnEngine implements RollupEngineExtension {
		public void afterSettingsSaved(String settingsObject, Set<String> changedKeys) {
		}
		public List<String> turnedOn = new List<String>();
		public void afterModuleTurnedOn(String moduleName) {
			turnedOn.add(moduleName);
		}
		public void afterMerge(String targetObject, List<SObject> mergedRecords) {
		}
		public void forSurvivors(String targetObject, Set<Id> survivorIds) {
		}
		public void startQueuedRecalculation() {
		}
		public void processPending() {
		}
		public Datetime lastCalculated() {
			return null;
		}
		public Boolean isStale() {
			return false;
		}
		public Map<String, Set<String>> targetFieldsByObject() {
			return new Map<String, Set<String>>();
		}
	}

	@IsTest
	static void turningOnTellsTheRollupEngine() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			TurnOnEngine engine = new TurnOnEngine();
			RollupEngineExtensions.extensionOverride = engine;
			ModuleExtensions.catalogOverride = new List<BarnCRM_Module__mdt>{
				new BarnCRM_Module__mdt(DeveloperName = MODULE, Access_By_Role__c = 'Volunteers_Staff=Program_Staff')
			};
			ModuleManagerService.turnOff(MODULE);

			Test.startTest();
			ModuleManagerService.turnOn(MODULE);
			Test.stopTest();

			Assert.areEqual(
				new List<String>{ MODULE },
				engine.turnedOn,
				'Turn on tells the engine which module is on again, so it can catch up'
			);
			Assert.areEqual(
				new List<String>{ MODULE },
				ModuleAccessSyncs.requested,
				'And asks the module to give its sets'
			);
			Assert.isTrue(ModuleManagerService.turnedOff().isEmpty(), 'And the module is on');
		}
	}

	@IsTest
	static void anAutomationThatAlwaysRunsIgnoresTurningOff() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			volunteerAutomation(true);

			Test.startTest();
			ModuleManagerService.turnOff(MODULE);
			Boolean enabled = AutomationControl.isEnabled('Volunteer_Test');
			Test.stopTest();

			Assert.isTrue(enabled, 'A rule the module enforces keeps running');
		}
	}

	@IsTest
	static void refusesCoreAndModulesThatAreNotHere() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			Integer refused = 0;

			Test.startTest();
			// Every catalog row now has a package, so a name with no row stands in for a module
			// that is not here.
			for (String name : new List<String>{ 'Core', 'Not_A_Module', null }) {
				try {
					ModuleManagerService.turnOff(name);
				} catch (ModuleManagerService.ModuleManagerException e) {
					Assert.areEqual(BarnHelp.text('Core', 'Core_ModuleManager_UnknownModuleError'), e.getMessage());
					refused++;
				}
			}
			Test.stopTest();

			Assert.areEqual(3, refused, 'Core, a missing module and no module are all refused');
			Assert.isTrue(ModuleManagerService.turnedOff().isEmpty(), 'And nothing was saved');
		}
	}

	@IsTest
	static void countsWhatAnUninstallWouldDelete() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			ModuleManagerService.ownedObjects = new Map<String, List<String>>{
				MODULE => new List<String>{ 'Error_Log__c', 'No_Such_Object__c' }
			};
			TestDataFactory.insertErrorLogs(200, ErrorLogger.STATUS_NEW);
			Integer stored = [SELECT COUNT() FROM Error_Log__c];

			Test.startTest();
			List<ModuleManagerService.RecordCount> report = ModuleManagerService.uninstallReport(MODULE);
			ModuleManagerService.countCap = 150;
			List<ModuleManagerService.RecordCount> capped = ModuleManagerService.uninstallReport(MODULE);
			Test.stopTest();

			Assert.areEqual(1, report.size(), 'An object this org does not have is left out');
			Assert.areEqual(stored, report[0].count, 'Every record is counted');
			Assert.isFalse(report[0].capped, 'Under the cap the count is exact');
			Assert.isNotNull(report[0].objectLabel, 'The kind of record is named as Maria knows it');
			Assert.areEqual(150, capped[0].count, 'A count stops at the cap');
			Assert.isTrue(capped[0].capped, 'And says it stopped');
		}
	}

	@IsTest
	static void theReportCountsEveryAreaOfThePackageThatUninstallsTogether() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			// Volunteers and Giving ship in one package, Events in its own.
			ModuleManagerService.ownedObjects = new Map<String, List<String>>{
				'Giving' => new List<String>{ 'Setting_Change__c' },
				MODULE => new List<String>{ 'Error_Log__c' },
				'Events' => new List<String>{ 'Merge_Journal__c' }
			};

			Test.startTest();
			List<ModuleManagerService.RecordCount> report = ModuleManagerService.uninstallReport(MODULE);
			Test.stopTest();

			Assert.areEqual(2, report.size(), 'The other area of the same package is counted, another package is not');
			Assert.areEqual(
				Schema.SObjectType.Error_Log__c.getLabelPlural(),
				report[0].objectLabel,
				'The module\'s own records come first'
			);
			Assert.areEqual(Schema.SObjectType.Setting_Change__c.getLabelPlural(), report[1].objectLabel);
			Assert.areEqual(
				new List<String>{ 'CorporateHub' },
				ModuleDetectionService.samePackage('CorporateHub'),
				'A Core feature stands alone'
			);
		}
	}

	@IsTest
	static void countsShareTheQueryRowLimitSoTheReportAlwaysOpens() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			ModuleManagerService.ownedObjects = new Map<String, List<String>>{
				MODULE => new List<String>{ 'Error_Log__c', 'Setting_Change__c', 'Error_Log__c' }
			};
			TestDataFactory.insertErrorLogs(200, ErrorLogger.STATUS_NEW);

			Test.startTest();
			// Together the counts would need 400 rows; the transaction may read only 300.
			ModuleManagerService.rowLimit = 300;
			ModuleManagerService.rowMargin = 0;
			List<ModuleManagerService.RecordCount> report = ModuleManagerService.uninstallReport(MODULE);
			Integer rowsRead = Limits.getQueryRows();
			Test.stopTest();

			Assert.isTrue(rowsRead <= 300, 'The counts stay inside the row limit: ' + rowsRead);
			Assert.areEqual(3, report.size(), 'Every object is still reported');
			Assert.isTrue(report[0].capped, 'A count that ran out of room says so');
			Assert.isFalse(report[1].capped, 'A small object is counted exactly');
			Assert.isTrue(
				report[2].count > report[0].count,
				'The room a small object leaves passes to the next one: ' + report[2].count
			);
		}
	}

	@IsTest
	static void givesThePersonWhoTurnedItOnTheModuleAdminSet() {
		// The set is given in user mode, as the Access page gives one, so the person also holds
		// BarnCRM Access Manager for Assign Permission Sets.
		System.runAs(TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Access_Manager' })) {
			volunteersInstalled();
			ModuleManagerService.adminSetsOverride = new Map<String, List<String>>{
				MODULE => new List<String>{ 'BarnCRM_Read_Only' }
			};

			Test.startTest();
			Boolean first = ModuleManagerService.grantAdminAccess(MODULE);
			Boolean second = ModuleManagerService.grantAdminAccess(MODULE);
			Test.stopTest();

			Assert.isTrue(first && second, 'The set is given, and giving it again changes nothing');
			Assert.areEqual(
				1,
				[
					SELECT COUNT()
					FROM PermissionSetAssignment
					WHERE AssigneeId = :UserInfo.getUserId() AND PermissionSet.Name = 'BarnCRM_Read_Only'
				],
				'Held once'
			);
		}
	}

	@IsTest
	static void namesTheShippedAdminSetOfEachModuleThatHasOne() {
		System.runAs(TestUsers.admin()) {
			Assert.isTrue(
				ModuleAccessSyncs.adminSets('Volunteers').contains('Volunteers_Admin'),
				'Turning Volunteers on gives the admin set its catalog row names'
			);
		}
	}

	@IsTest
	static void givesNothingForAModuleWithNoAdminSet() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			ModuleManagerService.adminSetsOverride = new Map<String, List<String>>();

			Test.startTest();
			Boolean given = ModuleManagerService.grantAdminAccess(MODULE);
			Test.stopTest();

			Assert.isFalse(given, 'A module that ships no admin set gets none');
		}
	}
}
