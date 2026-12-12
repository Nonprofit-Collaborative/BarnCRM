/**
 * Core switches are ordinary "Turn on ..." checkboxes: most off on a new install, Rollup Builder
 * and Payments on, turned on and off again in BarnCRM Settings, a feature group's automations
 * following its switch both ways. Payments shows only once a module that charges is installed.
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
	static void rollupBuilderAndPaymentsShipOn() {
		System.runAs(TestUsers.admin()) {
			FeatureSwitchService.unsavedIsOnInTests = false;

			Test.startTest();
			Boolean rollupsOn = FeatureSwitchService.isOn(FeatureSwitchService.ROLLUP_BUILDER);
			Boolean paymentsOn = FeatureSwitchService.isOn(FeatureSwitchService.PAYMENTS);
			Test.stopTest();

			Assert.isTrue(rollupsOn, 'A new install keeps its totals: Rollup Builder ships on');
			Assert.isTrue(paymentsOn, 'Payments ships on too');
			Assert.isFalse(RollupService.isTurnedOff(), 'So the engine runs');
		}
	}

	@IsTest
	static void paymentsShowsOnlyOnceAModuleThatChargesIsInstalled() {
		System.runAs(TestUsers.admin()) {
			FeatureSwitchService.onlyWithIsMetInTests = false;
			for (String moduleName : new List<String>{ 'Giving', 'Events', 'Memberships', 'Projects' }) {
				ModuleDetectionService.installedOverride.put(moduleName, false);
			}

			Test.startTest();
			Boolean shownAlone = FeatureSwitchService.isShown(FeatureSwitchService.PAYMENTS);
			Boolean onAlone = FeatureSwitchService.isOn(FeatureSwitchService.PAYMENTS);
			Set<String> hiddenAlone = FeatureSwitchService.hiddenSettingRows();
			Set<String> rowsOffAlone = FeatureSwitchService.catalogRowsOff();
			Set<String> listedAlone = keysOf(FeatureController.rows());
			ModuleDetectionService.installedOverride.put('Events', true);
			Boolean shownWithEvents = FeatureSwitchService.isShown(FeatureSwitchService.PAYMENTS);
			Boolean onWithEvents = FeatureSwitchService.isOn(FeatureSwitchService.PAYMENTS);
			Set<String> hiddenWithEvents = FeatureSwitchService.hiddenSettingRows();
			Test.stopTest();

			Assert.isFalse(shownAlone, 'With no module that charges, Payments is not shown');
			Assert.isFalse(onAlone, 'And counts as off, though its switch ships on');
			Assert.isTrue(hiddenAlone.contains('Payments_Enabled'), 'Its switch is hidden from Settings');
			Assert.areEqual(
				'Payments_Enabled=true',
				shownWhen('Payments_Setup_Page'),
				'And Payments Setup with it, since it shows only while that switch is on'
			);
			Assert.isTrue(rowsOffAlone.contains('payments'), 'Its access sets and seams do not count');
			Assert.isFalse(listedAlone.contains(FeatureSwitchService.PAYMENTS), 'Getting Started leaves it out');
			Assert.isTrue(listedAlone.contains(FeatureSwitchService.ROLLUP_BUILDER), 'Rollup Builder always shows');
			Assert.isTrue(shownWithEvents, 'Installing Events shows it');
			Assert.isTrue(onWithEvents, 'On, as shipped');
			Assert.isFalse(hiddenWithEvents.contains('Payments_Enabled'), 'Its switch shows');
			Assert.isTrue(hiddenWithEvents.isEmpty(), 'And no other switch row is left out');
			Assert.areEqual(
				new List<String>{ 'Payments' },
				FeatureSwitchService.catalogRowsServing('Events'),
				'Events brings the Payments sets with its own access sync'
			);
			Assert.isTrue(
				FeatureSwitchService.catalogRowsServing('Programs').isEmpty(),
				'A module that never charges does not'
			);
		}
	}

	@IsTest
	static void turningRollupBuilderOffStopsItsAutomationsAndHidesItsSettings() {
		System.runAs(TestUsers.admin()) {
			TestDataFactory.putSetting('Rollup_Builder_Enabled__c', false);
			TestDataFactory.putSetting('Payments_Enabled__c', false);
			AutomationControl.clearCache();

			Test.startTest();
			Boolean contactTotals = AutomationControl.isEnabled('Core_Rollups_Contact');
			Boolean paymentQueueKey = AutomationControl.isEnabled('Payment_Event_Queue_Key');
			Set<String> hidden = FeatureSwitchService.hiddenSettingRows();
			Test.stopTest();

			Assert.isTrue(RollupService.isTurnedOff(), 'The engine is off');
			Assert.isFalse(contactTotals, 'Its automations stop');
			Assert.isTrue(paymentQueueKey, 'An automation that always runs keeps running while Payments is off');
			Assert.areEqual(
				'Rollup_Builder_Enabled=true',
				shownWhen('Rollup_Processing'),
				'Its settings show only while it is on'
			);
			Assert.isFalse(hidden.contains('Rollup_Builder_Enabled'), 'But its switch always shows');
			Assert.isTrue(FeatureSwitchService.catalogRowsOff().contains('rollups'), 'Its access sets and seams stop');
		}
	}

	/** A shipped row's Shown When, the switch it shows for. */
	private static String shownWhen(String rowName) {
		Setting_Definition__mdt definition = Setting_Definition__mdt.getInstance(rowName);
		Assert.isNotNull(definition, 'A shipped row: ' + rowName);
		return definition.Shown_When__c;
	}

	private static Set<String> keysOf(List<FeatureController.FeatureRow> rows) {
		Set<String> keys = new Set<String>();
		for (FeatureController.FeatureRow row : rows) {
			keys.add(row.key);
		}
		return keys;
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
			// A switch's rows show only while it is on: each names it in its Shown When, which the
			// console reads, so on a new install with every switch off they are hidden.
			Assert.areEqual('Duplicate_Manager_Enabled=true', shownWhen('Duplicate_Review'), 'Switch rows');
			for (
				String pattern : new List<String>{
					'Household_Name_Pattern',
					'Formal_Greeting_Pattern',
					'Informal_Greeting_Pattern'
				}
			) {
				Assert.areEqual('Households_Enabled=true', shownWhen(pattern), pattern + ' shows with households');
			}
			Assert.isFalse(hidden.contains('Households_Enabled'), 'The switch itself always shows');
			Assert.isFalse(relationshipsRun, 'A feature that is off runs no automation');
			Assert.isTrue(
				FeatureSwitchService.catalogRowsOff().contains('corporatehub'),
				'Governance Hub catalog row counts only once it is on'
			);
			Assert.areEqual(
				'Governance_Hub_Enabled=true',
				shownWhen('CorporateHub_Reminder_Days'),
				'Governance Hub rows'
			);
			Assert.areEqual('Rollup_Builder_Enabled=true', shownWhen('Rollup_Nightly_Run_Hour'), 'Rollup Builder rows');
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
			Assert.areEqual(
				'Relationships_Enabled=true',
				shownWhen('Relationship_Auto_Reciprocal'),
				'Its settings row shows while it is on'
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
			Assert.isFalse(
				FeatureSwitchService.hiddenSettingRows().contains('Relationships_Enabled'),
				'Its switch still shows, so it can be turned on again'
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
				FeatureSwitchService.turnOn('Giving');
			} catch (FeatureSwitchService.FeatureSwitchException e) {
				refused = e;
			}
			Test.stopTest();

			Assert.isNotNull(refused, 'Giving is a module, not a Core switch');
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
			}
			// Every Core row that shows only when another row holds a value names a shipped row,
			// so a misspelt switch never leaves its rows showing for good.
			for (Setting_Definition__mdt row : Setting_Definition__mdt.getAll().values()) {
				Boolean core = String.isBlank(row.Module__c) || row.Module__c == 'Core';
				if (!core || String.isBlank(row.Shown_When__c)) {
					continue;
				}
				for (String condition : row.Shown_When__c.split('\\|')) {
					String controller = condition.substringBefore('=').trim();
					Assert.isNotNull(
						Setting_Definition__mdt.getInstance(controller),
						row.DeveloperName + ' names a shipped row: ' + controller
					);
				}
			}
			Test.stopTest();

			Assert.areEqual(5, FeatureSwitchService.tools().size(), 'Five tools');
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
