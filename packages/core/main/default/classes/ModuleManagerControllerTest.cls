/**
 * The Module Manager's Apex surface: Maria reads and switches, David only reads.
 */
@IsTest(testFor='ApexClass:ModuleManagerController')
private class ModuleManagerControllerTest {
	@TestSetup
	static void grantPermission() {
		System.runAs(TestUsers.admin()) {
			SettingsTestPermissions.grantTo('C24_Module_Controller_Test', UserInfo.getUserId());
		}
	}

	private static void volunteersInstalled() {
		SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
			new Setting_Definition__mdt(
				DeveloperName = 'Volunteers_Shift_Reminder_Days',
				Setting_Key__c = 'Shift_Reminder_Days__c',
				Settings_Object__c = 'Example_Settings__c',
				Section__c = 'Volunteers',
				Module__c = 'Volunteers',
				Data_Type__c = 'Number'
			)
		};
		ModuleDetectionService.givingPresentOverride = false;
		AutomationRegistrySelector.registryOverride = new List<Automation_Registry__mdt>();
		ModuleManagerService.ownedObjects = new Map<String, List<String>>{
			'Volunteers' => new List<String>{ 'Error_Log__c' }
		};
		ModuleManagerService.adminSetsOverride = new Map<String, List<String>>();
	}

	/** The module's row, wherever the modules this org has put it in the list. */
	private static ModuleManagerService.ModuleStatus named(ModuleManagerController.ManagerState state, String name) {
		for (ModuleManagerService.ModuleStatus module : state.modules) {
			if (module.name == name) {
				return module;
			}
		}
		Assert.fail(name + ' should be listed');
		return null;
	}

	@IsTest
	static void mariaTurnsAModuleOffAndOn() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();

			Test.startTest();
			ModuleManagerController.ManagerState opened = ModuleManagerController.getState();
			ModuleManagerController.ManagerState off = ModuleManagerController.turnOff('Volunteers');
			ModuleManagerController.ManagerState backOn = ModuleManagerController.turnOn('Volunteers');
			Boolean granted = ModuleManagerController.grantAdminAccess('Volunteers');
			List<ModuleManagerService.RecordCount> report = ModuleManagerController.uninstallReport('Volunteers');
			Test.stopTest();

			Assert.isTrue(opened.canEdit, 'Maria may switch modules');
			Assert.areEqual(ModuleManagerService.STATUS_OFF, named(off, 'Volunteers').status, 'Off is shown');
			Assert.areEqual(ModuleManagerService.STATUS_ON, named(backOn, 'Volunteers').status, 'On again');
			Assert.isFalse(granted, 'No admin set to give for this module');
			Assert.areEqual(1, report.size(), 'The report has a line per object the module owns');
		}
	}

	@IsTest
	static void aModuleThatIsNotHereIsRefusedWithAMessage() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			String message;

			Test.startTest();
			try {
				ModuleManagerController.turnOff('Not_A_Module');
			} catch (AuraHandledException e) {
				message = e.getMessage();
			}
			Test.stopTest();

			Assert.areEqual(BarnHelp.text('Core', 'Core_ModuleManager_UnknownModuleError'), message);
		}
	}

	@IsTest
	static void davidReadsTheListAndCannotSwitch() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			User david = TestUsers.standardUser('Okonkwo');
			Integer refused = 0;

			Test.startTest();
			System.runAs(david) {
				Assert.isFalse(ModuleManagerController.getState().canEdit, 'David may only read');
				try {
					ModuleManagerController.turnOff('Volunteers');
				} catch (AuraHandledException e) {
					refused++;
				}
				try {
					ModuleManagerController.uninstallReport('Volunteers');
				} catch (AuraHandledException e) {
					refused++;
				}
				try {
					ModuleManagerController.saveShowNonprofitModules(false);
				} catch (AuraHandledException e) {
					refused++;
				}
			}
			Test.stopTest();

			Assert.areEqual(3, refused, 'Switching, counting and hiding the nonprofit modules all need the permission');
			Assert.isTrue(
				ModuleManagerService.showNonprofitModules(),
				'Nothing was saved, so the nonprofit modules still show'
			);
		}
	}

	@IsTest
	static void nonprofitModulesShowUntilMariaClearsTheCheckboxAndTheChoiceIsSaved() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{
				new BarnCRM_Module__mdt(
					DeveloperName = 'Volunteers',
					Editions__c = 'Nonprofit',
					Package_Folder__c = 'volunteers',
					Sort_Order__c = 20
				),
				new BarnCRM_Module__mdt(
					DeveloperName = 'Events',
					Editions__c = 'Standard;Nonprofit',
					Package_Folder__c = 'events',
					Sort_Order__c = 10
				)
			};

			Test.startTest();
			ModuleManagerController.ManagerState fresh = ModuleManagerController.getState();
			ModuleManagerController.ManagerState cleared = ModuleManagerController.saveShowNonprofitModules(false);
			SettingsService.clearCaches();
			Boolean stored = SettingsService.coreFlag(ModuleDetectionService.KEY_SHOW_NONPROFIT_MODULES);
			ModuleManagerController.ManagerState shown = ModuleManagerController.saveShowNonprofitModules(true);
			Test.stopTest();

			Assert.isTrue(fresh.showNonprofitModules, 'Shown until someone clears it');
			Assert.isFalse(cleared.showNonprofitModules, 'Cleared is returned');
			Assert.isFalse(stored, 'Cleared is stored for the whole org as Show Nonprofit Modules');
			Assert.isTrue(shown.showNonprofitModules, 'Ticked again is returned');
			Map<String, Boolean> nonprofit = new Map<String, Boolean>();
			for (ModuleManagerService.ModuleStatus module : cleared.modules) {
				nonprofit.put(module.name, module.nonprofitOnly);
			}
			Assert.isTrue(nonprofit.get('Volunteers'), 'A module only the Nonprofit Edition offers');
			Assert.isFalse(nonprofit.get('Events'), 'A module both editions offer');
			Assert.isFalse(nonprofit.get('Core'), 'Core is never nonprofit only');
			Assert.areEqual(
				2,
				[
					SELECT COUNT()
					FROM Setting_Change__c
					WHERE Setting_Name__c LIKE '%Show_Nonprofit_Modules__c'
				],
				'Each change is audited like any other setting'
			);
		}
	}

	@IsTest
	static void anExistingSettingsRowThatNeverSetTheFieldShowsTheNonprofitModules() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			// An org that saved other settings and nothing about the nonprofit modules.
			SettingsService.setForTest('Household_Name_Pattern__c', 'The {LastName} Household');

			Test.startTest();
			ModuleManagerController.ManagerState state = ModuleManagerController.getState();
			Test.stopTest();

			Assert.isTrue(state.showNonprofitModules, 'A saved row that never hid them shows them');
			Assert.isTrue(ModuleManagerService.showNonprofitModules(), 'The service agrees');
			Assert.isTrue(
				SettingsService.coreFlag(ModuleDetectionService.KEY_SHOW_NONPROFIT_MODULES),
				'The shipped default shows them'
			);
		}
	}

	@IsTest
	static void dlrsIsMentionedOnlyWhenAModuleThatTotalsIsInstalled() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			OtherRollupTools.overrideForTest(new Set<String>{ OtherRollupTools.DLRS_NAMESPACE });
			TestDataFactory.putSetting('Rollup_Builder_Enabled__c', false);
			ModuleDetectionService.givingPresentOverride = false;

			ModuleManagerController.ManagerState volunteersOnly = ModuleManagerController.getState();
			ModuleDetectionService.givingPresentOverride = true;
			ModuleManagerController.ManagerState withGiving = ModuleManagerController.getState();
			ModuleDetectionService.givingPresentOverride = false;
			TestDataFactory.putSetting('Rollup_Builder_Enabled__c', true);
			ModuleManagerController.ManagerState withRollupBuilder = ModuleManagerController.getState();

			List<String> dlrs = new List<String>{ BarnHelp.text('Core', 'Core_OtherRollupTools_Dlrs') };
			Assert.isTrue(
				volunteersOnly.otherRollupTools.isEmpty(),
				'Volunteers calculates no totals and Rollup Builder is off, so DLRS is not mentioned'
			);
			Assert.areEqual(
				dlrs,
				withGiving.otherRollupTools,
				'With Giving installed, the page says DLRS is a separate tool'
			);
			Assert.areEqual(dlrs, withRollupBuilder.otherRollupTools, 'And with Rollup Builder on');
		}
	}

	@IsTest
	static void noOtherToolMeansNoNotice() {
		System.runAs(TestUsers.admin()) {
			volunteersInstalled();
			ModuleDetectionService.givingPresentOverride = true;
			OtherRollupTools.overrideForTest(new Set<String>());

			ModuleManagerController.ManagerState state = ModuleManagerController.getState();

			Assert.isTrue(state.otherRollupTools.isEmpty(), 'Nothing to say without DLRS');
		}
	}
}
