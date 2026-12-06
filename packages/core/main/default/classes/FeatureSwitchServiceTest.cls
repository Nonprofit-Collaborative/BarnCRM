/**
 * Core switches are ordinary "Turn on ..." checkboxes: off on a new install, turned on and off
 * again in BarnCRM Settings, a feature group's automations following its switch both ways.
 */
@IsTest(testFor='ApexClass:FeatureSwitchService')
private class FeatureSwitchServiceTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void anUnsavedSwitchIsOffByDefault() {
		System.runAs(TestUsers.admin()) {
			FeatureSwitchService.unsavedIsOnInTests = false;

			Test.startTest();
			Boolean dataManagerOn = FeatureSwitchService.isOn(FeatureSwitchService.DATA_MANAGER);
			Test.stopTest();

			Assert.isFalse(dataManagerOn, 'The shipped default is off');
		}
	}

	@IsTest
	static void aNewInstallHidesEverythingUntilASwitchIsOn() {
		System.runAs(TestUsers.admin()) {
			TestSettings.newInstall();

			Test.startTest();
			Boolean dataManagerOn = FeatureSwitchService.isOn(FeatureSwitchService.DATA_MANAGER);
			Set<String> hidden = FeatureSwitchService.hiddenSettingRows();
			Boolean relationshipsRun = AutomationControl.isEnabled('Relationship_Reciprocal');
			Test.stopTest();

			Assert.isFalse(dataManagerOn, 'Data Manager is off');
			Assert.isTrue(FeatureSwitchService.featuresOn().isEmpty(), 'No switch is on');
			Assert.isTrue(hidden.contains('Duplicate_Review'), 'Switch rows are hidden');
			Assert.isTrue(hidden.contains('Household_Name_Pattern'), 'Name pattern is hidden');
			Assert.isTrue(hidden.contains('Formal_Greeting_Pattern'), 'Formal greeting is hidden');
			Assert.isTrue(hidden.contains('Informal_Greeting_Pattern'), 'Informal greeting is hidden');
			Assert.isFalse(hidden.contains('Households_Enabled'), 'The switch itself always shows');
			Assert.isFalse(relationshipsRun, 'A feature that is off runs no automation');
			Assert.isTrue(
				FeatureSwitchService.catalogRowsOff().contains('corporatehub'),
				'Governance Hub catalog row counts only once it is on'
			);
			Assert.isTrue(hidden.contains('CorporateHub_Reminder_Days'), 'Governance Hub rows are hidden');
			Assert.isTrue(
				FeatureSwitchService.automationsOff().contains('data_breach_bell'),
				'Governance Hub automations are stopped'
			);
		}
	}

	@IsTest
	static void mariaTurnsRelationshipsOnFromSettings() {
		System.runAs(TestUsers.admin()) {
			TestSettings.newInstall();
			SettingStore.dmlAtLastSend = null;

			Test.startTest();
			SettingsService.saveValues(new Map<String, Object>{ 'Relationships_Enabled__c' => true });
			Integer dmlAfterSave = Limits.getDmlStatements();
			Test.stopTest();

			// The store save is sent after the switch records, never before them (mixed DML).
			Assert.areEqual(SettingStore.dmlAtLastSend, dmlAfterSave, 'No record is written after the save is sent');
			Assert.isTrue(FeatureSwitchService.isOn(FeatureSwitchService.RELATIONSHIPS), 'Relationships is on');
			Assert.isTrue(AutomationControl.isEnabled('Relationship_Reciprocal'), 'Its automation runs');
			Assert.isFalse(
				FeatureSwitchService.hiddenSettingRows().contains('Relationship_Auto_Reciprocal'),
				'Its settings row shows'
			);
			Assert.isFalse(FeatureSwitchService.isOn(FeatureSwitchService.ADDRESSES), 'Other switches stay off');
		}
	}

	private static SettingStore.Change turnedOn(String settingKey) {
		SettingStore.Change change = new SettingStore.Change();
		change.name = settingKey.removeEnd('__c');
		change.settingName = SettingsService.CORE_SETTINGS_OBJECT + '.' + settingKey;
		change.oldText = 'false';
		change.newText = 'true';
		change.json = 'true';
		return change;
	}

	private static Integer catchUpJobs() {
		return [
			SELECT COUNT()
			FROM AsyncApexJob
			WHERE JobType = 'BatchApex' AND ApexClass.Name = 'HouseholdCatchUpBatch'
			WITH SYSTEM_MODE
		];
	}

	@IsTest
	static void jobsThatReadASwitchWaitUntilItsSaveIsInEffect() {
		System.runAs(TestUsers.admin()) {
			// Inside the save, before the switch's deployment has landed: nothing that reads it.
			FeatureSwitchService.apply(
				new Map<String, Boolean>{
					FeatureSwitchService.HOUSEHOLD_UPKEEP => true,
					FeatureSwitchService.GOVERNANCE_HUB => true
				}
			);
			Assert.isTrue(ModuleAccessSyncs.requested.isEmpty(), 'No access job is queued inside the save');
			Assert.areEqual(0, catchUpJobs(), 'No household catch-up is queued inside the save');

			Test.startTest();
			// Once the deployment has succeeded (SettingValueDeployCallback).
			SettingsService.afterSaved(
				new List<SettingStore.Change>{
					turnedOn('Households_Enabled__c'),
					turnedOn('Governance_Hub_Enabled__c')
				},
				UserInfo.getUserId()
			);
			Test.stopTest();

			Assert.areEqual(
				new List<String>{ CorporateHubPostInstall.MODULE_KEY },
				ModuleAccessSyncs.requested,
				'Governance Hub gives its sets once its switch reads as on'
			);
			Assert.areEqual(1, ModuleAccessSyncs.walksQueued, 'As one queued job');
			Assert.isTrue(catchUpJobs() >= 1, 'The household catch-up is queued once the switch reads as on');
		}
	}

	@IsTest
	static void turningAFeatureOffSwitchesItsAutomationsOff() {
		System.runAs(TestUsers.admin()) {
			TestSettings.newInstall();
			FeatureSwitchService.turnOn(FeatureSwitchService.RELATIONSHIPS);

			Test.startTest();
			SettingsService.saveValues(new Map<String, Object>{ 'Relationships_Enabled__c' => false });
			Test.stopTest();

			AutomationControl.clearCache();
			Assert.isFalse(FeatureSwitchService.isOn(FeatureSwitchService.RELATIONSHIPS), 'Relationships is off again');
			Assert.isFalse(AutomationControl.isEnabled('Relationship_Reciprocal'), 'Its automation is switched off');
			Assert.isTrue(
				FeatureSwitchService.hiddenSettingRows().contains('Relationship_Auto_Reciprocal'),
				'Its settings row is hidden again'
			);
		}
	}

	@IsTest
	static void onlyARealChangeCounts() {
		System.runAs(TestUsers.admin()) {
			TestSettings.newInstall();

			Test.startTest();
			Map<String, Boolean> changes = FeatureSwitchService.changing(
				new Map<String, Object>{
					'Addresses_Enabled__c' => true,
					'Relationships_Enabled__c' => false,
					'Fiscal_Year_Start_Month__c' => '7'
				}
			);
			Test.stopTest();

			Assert.areEqual(
				new Map<String, Boolean>{ FeatureSwitchService.ADDRESSES => true },
				changes,
				'Only the switch whose value changes, and no other setting'
			);
		}
	}

	@IsTest
	static void startBarnCrmTurnsOnTheTickedSwitches() {
		System.runAs(TestUsers.admin()) {
			TestSettings.newInstall();

			Test.startTest();
			FeatureSwitchService.turnOn(
				new Set<String>{ FeatureSwitchService.DATA_MANAGER, FeatureSwitchService.HOUSEHOLD_UPKEEP }
			);
			Test.stopTest();

			Assert.areEqual(
				new Set<String>{ 'datamanager', 'householdupkeep' },
				FeatureSwitchService.featuresOn(),
				'The two ticked switches are on'
			);
		}
	}

	@IsTest
	static void refusesAKeyThatIsNotASwitch() {
		System.runAs(TestUsers.admin()) {
			Exception refused;

			Test.startTest();
			try {
				FeatureSwitchService.turnOn('Rollups');
			} catch (FeatureSwitchService.FeatureSwitchException e) {
				refused = e;
			}
			Test.stopTest();

			Assert.isNotNull(refused, 'Rollup Builder is a module, not a Core switch');
			Assert.areEqual(
				BarnHelp.text('Core', 'Core_Feature_UnknownKeyError'),
				refused.getMessage(),
				'The message names a switch, not a setting'
			);
		}
	}

	@IsTest
	static void everySettingAutomationAndRowItNamesShips() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			for (FeatureSwitchService.Item item : FeatureSwitchService.all()) {
				Setting_Definition__mdt definition = Setting_Definition__mdt.getInstance(item.rowName());
				Assert.isNotNull(definition, item.key + ' has a shipped switch row: ' + item.rowName());
				Assert.areEqual('Checkbox', definition.Data_Type__c, item.key + ' switch is a checkbox');
				for (String automation : item.automations) {
					Assert.isNotNull(
						Automation_Registry__mdt.getInstance(automation),
						item.key + ' names a shipped automation: ' + automation
					);
				}
				for (String row : item.settingRows) {
					Assert.isNotNull(
						Setting_Definition__mdt.getInstance(row),
						item.key + ' names a shipped settings row: ' + row
					);
				}
			}
			Test.stopTest();

			Assert.areEqual(3, FeatureSwitchService.tools().size(), 'Three tools');
			Assert.areEqual(5, FeatureSwitchService.featureGroups().size(), 'Five groups');
		}
	}

	@IsTest
	static void requireOnRefusesInTheOffPanelsWordsOnlyWhileOff() {
		System.runAs(TestUsers.admin()) {
			TestDataFactory.putSetting('Data_Manager_Enabled__c', false);
			String expectedText = BarnHelp.text(
				'Core',
				'Core_Feature_ToolOff',
				new List<Object>{ FeatureController.nameOf(FeatureSwitchService.DATA_MANAGER) }
			);
			try {
				FeatureSwitchService.requireOn(FeatureSwitchService.DATA_MANAGER);
				Assert.fail('Refused while Data Manager is off');
			} catch (FeatureSwitchService.FeatureSwitchException expected) {
				Assert.areEqual(expectedText, expected.getMessage(), 'The words the off panel shows');
			}

			TestDataFactory.putSetting('Data_Manager_Enabled__c', true);
			FeatureSwitchService.requireOn(FeatureSwitchService.DATA_MANAGER);
			Assert.isTrue(FeatureSwitchService.isOn(FeatureSwitchService.DATA_MANAGER), 'Passes while it is on');
		}
	}
}
