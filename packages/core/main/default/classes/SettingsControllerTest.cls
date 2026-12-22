/**
 * Maria opens the console and changes a setting. David opens the same page without the
 * Manage BarnCRM Settings permission and gets a read-only view that names the permission.
 */
@IsTest(critical=true)
private class SettingsControllerTest {
	private static final String TEXT_KEY = 'Household_Name_Pattern__c';
	private static final String CHECKBOX_KEY = 'Auto_Create_Households__c';
	private static final String EDIT_PERMISSION = 'Manage_BarnCRM_Settings';

	@TestSetup
	static void makeData() {
		Id adminId = TestUsers.admin().Id;
		// Users, permission sets and assignments are made as an administrator.
		System.runAs(TestUsers.setupRunner()) {
			PermissionSet permissionSet = SettingsTestPermissions.build('C03_Settings_Console_Test');
			User maria = SettingsTestPermissions.buildStandardUser('Maria', 'Alvarez', 'mariac');
			insert as system maria;
			insert as system new List<PermissionSetAssignment>{
				new PermissionSetAssignment(AssigneeId = adminId, PermissionSetId = permissionSet.Id),
				new PermissionSetAssignment(AssigneeId = maria.Id, PermissionSetId = permissionSet.Id)
			};
		}
	}

	private static void stubDefinitions() {
		SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
			new Setting_Definition__mdt(
				DeveloperName = 'Household_Name_Pattern',
				MasterLabel = 'Household name pattern',
				Setting_Key__c = TEXT_KEY,
				Section__c = SettingSections.PEOPLE_AND_HOUSEHOLDS,
				Group__c = 'People',
				Box__c = SettingSections.HOUSEHOLD_NAMES,
				Section_Icon__c = 'utility:groups',
				Section_Order__c = 10,
				Module__c = 'Core',
				Data_Type__c = 'Text',
				Description__c = 'How a household name and the greetings on your letters are built.',
				Help_Path__c = 'household-naming.md',
				Sort_Order__c = 1
			),
			new Setting_Definition__mdt(
				DeveloperName = 'Auto_Create_Households',
				MasterLabel = 'Create households automatically',
				Setting_Key__c = CHECKBOX_KEY,
				Section__c = SettingSections.PEOPLE_AND_HOUSEHOLDS,
				Group__c = 'People',
				Box__c = SettingSections.HOUSEHOLDS,
				Module__c = 'Core',
				Data_Type__c = 'Checkbox',
				Description__c = 'Whether adding a person with no household creates one.',
				Sort_Order__c = 2
			),
			new Setting_Definition__mdt(
				DeveloperName = 'Test_Fit_Choice',
				MasterLabel = 'How BarnCRM fits your org',
				Setting_Key__c = 'Test_Fit_Choice__c',
				Section__c = SettingSections.GENERAL,
				Group__c = 'Organization',
				Section_Icon__c = 'utility:settings',
				Section_Order__c = 10,
				Module__c = 'Core',
				Data_Type__c = 'Picklist',
				Picklist_Values__c = 'Standalone:On its own;NonprofitCloud:Alongside Nonprofit Cloud',
				Sort_Order__c = 1
			),
			new Setting_Definition__mdt(
				DeveloperName = 'Automation_Panel',
				MasterLabel = 'Automations',
				Section__c = SettingSections.AUTOMATION,
				Group__c = 'System',
				Section_Icon__c = 'utility:flow',
				Section_Order__c = 30,
				Module__c = 'Core',
				Data_Type__c = 'Component',
				Component__c = 'automationControl',
				Sort_Order__c = 1
			),
			// A module's Hidden row: a value the module writes itself, never shown on the page.
			// (A module's rows ship in its own package, so a module not in this org has none.)
			new Setting_Definition__mdt(
				DeveloperName = 'Written_By_The_Module',
				MasterLabel = 'Default grant program',
				Settings_Object__c = 'Grants_Settings__c',
				Setting_Key__c = 'Default_Grant_Program__c',
				Section__c = 'Fundraising',
				Group__c = 'Fundraising',
				Module__c = 'Grants',
				Data_Type__c = 'Hidden',
				Sort_Order__c = 1
			)
		};
	}

	@IsTest
	static void settingsLinkNamesTheTabAndSectionKeyThisOrgNeeds() {
		System.runAs(TestUsers.admin()) {
			SettingsController.SettingsLink link = SettingsController.getSettingsLink();

			Assert.areEqual(
				NamespaceUtil.qualify('BarnCRM_Settings'),
				link.tabApiName,
				'A page reference names the settings tab with this org\'s prefix'
			);
			Assert.areEqual(
				NamespaceUtil.stateKey('section'),
				link.sectionKey,
				'The section state key follows the namespace, as the console reads it'
			);
			Assert.isTrue(link.sectionKey.endsWith('__section'), 'The console matches the suffix');
		}
	}

	/**
	 * A row of a feature that is off arrives with the condition the console hides it by; a switch
	 * that is not shown at all is left out, and named as hidden so the rows that name it hide too.
	 */
	@IsTest
	static void theRowsOfAFeatureThatIsOffHideByTheirSwitch() {
		System.runAs(TestUsers.admin()) {
			stubDefinitions();
			SettingDefinitionSelector.stubbedRows[0].Shown_When__c = 'Payments_Enabled=true';
			SettingDefinitionSelector.stubbedRows[1].Shown_When__c = 'Households_Enabled=true';
			SettingDefinitionSelector.stubbedRows.add(
				new Setting_Definition__mdt(
					DeveloperName = 'Payments_Enabled',
					MasterLabel = 'Turn on Payments',
					Setting_Key__c = 'Payments_Enabled__c',
					Section__c = 'Payments',
					Module__c = 'Core',
					Data_Type__c = 'Checkbox',
					Sort_Order__c = 1
				)
			);
			// Payments serves only modules that charge, and none is installed here.
			FeatureSwitchService.onlyWithIsMetInTests = false;
			for (String moduleName : new List<String>{ 'Giving', 'Events', 'Memberships', 'Projects' }) {
				ModuleDetectionService.installedOverride.put(moduleName, false);
			}
			TestSettings.newInstall();

			Test.startTest();
			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();
			Test.stopTest();

			Map<String, SettingsController.SettingModel> byKey = new Map<String, SettingsController.SettingModel>();
			for (SettingsController.SectionModel section : model.sections) {
				for (SettingsController.SettingModel setting : section.settings) {
					byKey.put(setting.key, setting);
				}
			}
			Assert.areEqual(
				'Households_Enabled=true',
				byKey.get(CHECKBOX_KEY).shownWhen,
				'Household upkeep is off on a new install; its row arrives with the switch it waits for'
			);
			Assert.isFalse(byKey.containsKey('Payments_Enabled__c'), 'A switch that is not shown is left out');
			Assert.isTrue(
				model.hiddenControllers.contains('Payments_Enabled'),
				'And named, so the rows that depend on it hide with it: ' + model.hiddenControllers
			);
			Assert.isTrue(byKey.containsKey('Test_Fit_Choice__c'), 'A row of no feature still shows');
		}
	}

	/**
	 * Each row brings its help line and its Shown When for the console to evaluate, and the model
	 * names the rows a condition names that are installed but not on the page.
	 */
	@IsTest
	static void aRowCarriesItsHelpLineAndWhenItShows() {
		System.runAs(TestUsers.admin()) {
			stubDefinitions();
			SettingDefinitionSelector.stubbedRows[0].Help_Line__c = '  How household names are built.  ';
			SettingDefinitionSelector.stubbedRows[0].Shown_When__c = 'Auto_Create_Households=true';
			SettingDefinitionSelector.stubbedRows[2].Shown_When__c = 'Written_By_The_Module=Yes|Not_Shipped=true';

			Test.startTest();
			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();
			Test.stopTest();

			Map<String, SettingsController.SettingModel> byKey = new Map<String, SettingsController.SettingModel>();
			for (SettingsController.SectionModel section : model.sections) {
				for (SettingsController.SettingModel setting : section.settings) {
					byKey.put(setting.key, setting);
				}
			}
			SettingsController.SettingModel pattern = byKey.get(TEXT_KEY);
			Assert.areEqual('Household_Name_Pattern', pattern.name, 'The row names itself for other rows');
			Assert.areEqual('How household names are built.', pattern.helpLine, 'Its help line, trimmed');
			Assert.areEqual('Auto_Create_Households=true', pattern.shownWhen, 'And when it shows');
			Assert.isNull(byKey.get(CHECKBOX_KEY).helpLine, 'A row with no help line has none');
			Assert.isNull(byKey.get(CHECKBOX_KEY).shownWhen, 'A row with no Shown When always shows');
			Assert.areEqual(
				new List<String>{ 'Written_By_The_Module' },
				model.hiddenControllers,
				'A Hidden row is installed but never on the page; a row nobody ships is not listed'
			);
		}
	}

	@IsTest
	static void aShownWhenNamesTheRowsBeforeEachEquals() {
		// runs-as: deploying user (parses text only, reads no data and needs no permission)
		Assert.areEqual(
			new List<String>{ 'Tasks_Enabled', 'Emails_Enabled' },
			SettingsController.controllersOf(' Tasks_Enabled=true | Emails_Enabled=true '),
			'Each condition names one row'
		);
		Assert.isTrue(SettingsController.controllersOf(null).isEmpty(), 'Blank names none');
	}

	private static User buildDavid() {
		return SettingsTestPermissions.buildStandardUser('David', 'Okonkwo', 'david');
	}

	@IsTest
	static void showsEverySectionWithItsSettings() {
		System.runAs(TestUsers.admin()) {
			stubDefinitions();
			// An org with the Nonprofit Cloud objects, so both stubbed coexistence choices apply.
			OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
			shape.hasIndustriesNonprofit = true;
			OrgShapeDetector.overrideShape = shape;

			Test.startTest();
			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();
			Test.stopTest();

			Assert.areEqual(
				3,
				model.sections.size(),
				'Sections with something to show appear; a section of Hidden rows does not'
			);
			// The rows arrive People and Households first; sections are listed by the group their
			// rows name (Organization, People, ..., System), so the console opens on General.
			Assert.areEqual(SettingSections.GENERAL, model.sections[0].name, 'The console opens on General');
			Assert.areEqual('Organization', model.sections[0].navigationGroup, 'Its group, from its rows');
			Assert.areEqual('utility:settings', model.sections[0].iconName, 'Its icon, from its rows');
			Assert.areEqual(
				SettingSections.PEOPLE_AND_HOUSEHOLDS,
				model.sections[1].name,
				'Then People and Households'
			);
			Assert.areEqual(SettingSections.AUTOMATION, model.sections[2].name, 'Then Automation');
			Map<String, SettingsController.SectionModel> byName = new Map<String, SettingsController.SectionModel>();
			for (SettingsController.SectionModel section : model.sections) {
				byName.put(section.name, section);
			}
			Assert.isFalse(byName.containsKey(SettingSections.HOUSEHOLDS), 'A box makes no page of its own');
			Assert.areEqual(
				2,
				byName.get(SettingSections.PEOPLE_AND_HOUSEHOLDS).settings.size(),
				'Both household settings are on People and Households'
			);
			Assert.areEqual(
				SettingSections.HOUSEHOLDS,
				byName.get(SettingSections.PEOPLE_AND_HOUSEHOLDS).settings[1].box,
				'Each row says the box it shows in'
			);
			Assert.isTrue(
				byName.get(SettingSections.PEOPLE_AND_HOUSEHOLDS).settings[0].helpUrl.endsWith('household-naming.md'),
				'Learn more points at the admin guide page for that setting'
			);
			Assert.areEqual(
				2,
				byName.get(SettingSections.GENERAL).settings[0].options.size(),
				'A picklist setting arrives with its choices, labelled'
			);
			Assert.areEqual(
				'automationControl',
				byName.get(SettingSections.AUTOMATION).settings[0].component,
				'A section another feature renders arrives as a component to load'
			);
		}
	}

	@IsTest
	static void activitiesIsListedAfterProgramsAndBeforeSystem() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				pageRow('Test_System', 'Alpha', 'System'),
				pageRow('Test_Activities', 'Bravo', 'Activities'),
				pageRow('Test_Programs', 'Charlie', 'Programs')
			};

			List<SettingsController.SectionModel> sections = SettingsController.getConsoleModel().sections;

			Assert.areEqual('Charlie', sections[0].name, 'Programs comes first of the three');
			Assert.areEqual('Bravo', sections[1].name, 'Then Activities');
			Assert.areEqual('Alpha', sections[2].name, 'System is last');
		}
	}

	@IsTest
	static void paymentsIsListedUnderOrganization() {
		System.runAs(TestUsers.admin()) {
			List<Setting_Definition__mdt> rows = [
				SELECT DeveloperName, Group__c
				FROM Setting_Definition__mdt
				WHERE Section__c = 'Payments'
				WITH SYSTEM_MODE
			];

			Assert.isFalse(rows.isEmpty(), 'Core ships the Payments page');
			for (Setting_Definition__mdt row : rows) {
				Assert.areEqual('Organization', row.Group__c, row.DeveloperName);
			}
		}
	}

	private static Setting_Definition__mdt pageRow(String name, String section, String groupName) {
		return new Setting_Definition__mdt(
			DeveloperName = name,
			MasterLabel = name,
			Section__c = section,
			Group__c = groupName,
			Module__c = 'Core',
			Data_Type__c = 'Component',
			Component__c = 'automationControl',
			Sort_Order__c = 1
		);
	}

	/** The Error Log section opens the Error Log tab, and only for someone who may read the log. */
	@IsTest
	static void theErrorLogButtonShowsOnlyToSomeoneWhoCanReadTheLog() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				new Setting_Definition__mdt(
					DeveloperName = SettingsController.ERROR_LOG_ROW,
					MasterLabel = 'Error Log',
					Section__c = SettingSections.ERROR_LOG,
					Group__c = 'System',
					Module__c = 'Core',
					Data_Type__c = 'Component',
					Navigation_Target__c = 'Error_Log__c',
					Navigation_Label__c = 'Error Log',
					Sort_Order__c = 5
				)
			};

			SettingsController.canReadErrorLogOverride = true;
			List<SettingsController.SectionModel> shown = SettingsController.getConsoleModel().sections;
			SettingsController.canReadErrorLogOverride = false;
			List<SettingsController.SectionModel> hidden = SettingsController.getConsoleModel().sections;

			Assert.areEqual(1, shown.size(), 'Shown to someone who can read the log');
			Assert.areEqual(
				NamespaceUtil.qualify('Error_Log__c'),
				shown[0].settings[0].navigationTarget,
				'It opens the Error Log tab'
			);
			Assert.isTrue(hidden.isEmpty(), 'Left out for someone who cannot');
		}
	}

	/** The button for a row that opens another page names that page, so the row carries its name. */
	@IsTest
	static void aRowThatOpensAnotherPageCarriesThePageName() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				new Setting_Definition__mdt(
					DeveloperName = 'Opens_Another_Page',
					MasterLabel = 'Another page',
					Section__c = SettingSections.HOUSEHOLDS,
					Module__c = 'Core',
					Data_Type__c = 'Component',
					Navigation_Target__c = 'Org_Optimizer',
					Navigation_Label__c = 'Org Optimizer',
					Sort_Order__c = 1
				)
			};

			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();

			SettingsController.SettingModel row;
			for (SettingsController.SectionModel section : model.sections) {
				for (SettingsController.SettingModel setting : section.settings) {
					row = setting;
				}
			}
			Assert.isNotNull(row, 'The row arrives');
			Assert.areEqual(
				NamespaceUtil.qualify('Org_Optimizer'),
				row.navigationTarget,
				'It names the tab it opens, qualified'
			);
			Assert.areEqual('Org Optimizer', row.navigationLabel, 'And the name of that page');
		}
	}

	/** A module's own settings page shows only its rows, so each row says whose it is. */
	@IsTest
	static void eachRowNamesTheModuleItBelongsTo() {
		System.runAs(TestUsers.admin()) {
			stubDefinitions();
			SettingDefinitionSelector.stubbedRows[1].Module__c = null;

			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();

			Map<String, String> moduleByKey = new Map<String, String>();
			for (SettingsController.SectionModel section : model.sections) {
				for (SettingsController.SettingModel setting : section.settings) {
					moduleByKey.put(setting.key, setting.module);
				}
			}
			Assert.areEqual('Core', moduleByKey.get(TEXT_KEY), 'A row naming Core is Core');
			Assert.areEqual('Core', moduleByKey.get(CHECKBOX_KEY), 'A row naming no module is Core');
		}
	}

	@IsTest
	static void theModelLeavesOutAHiddenRowSoSearchNeverOffersIt() {
		// Settings search runs in the page over these rows (c/settingsSearch), so a row the
		// model leaves out is never a result.
		System.runAs(TestUsers.admin()) {
			stubDefinitions();

			Test.startTest();
			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();
			Test.stopTest();

			for (SettingsController.SectionModel section : model.sections) {
				for (SettingsController.SettingModel setting : section.settings) {
					Assert.areNotEqual('Default_Grant_Program__c', setting.key, 'The page hides a Hidden row');
				}
			}
		}
	}

	/** Two modules' rows on the same settings field, each in its own settings group. */
	private static void stubSharedFieldRows() {
		SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
		for (String module : new List<String>{ 'Alpha', 'Beta' }) {
			SettingDefinitionSelector.stubbedRows.add(
				new Setting_Definition__mdt(
					DeveloperName = module + '_Reminder_Note',
					MasterLabel = module + ' reminder note',
					Settings_Object__c = module + '_Settings__c',
					Setting_Key__c = 'Reminder_Note__c',
					Section__c = module,
					Module__c = module,
					Data_Type__c = 'Text',
					Sort_Order__c = 1
				)
			);
		}
	}

	@IsTest
	static void twoModulesOnTheSameFieldEachSaveToTheirOwnGroup() {
		System.runAs(TestUsers.admin()) {
			stubSharedFieldRows();

			Test.startTest();
			SettingsController.saveSettings(
				new Map<String, Object>{ 'Alpha_Reminder_Note' => 'For Alpha', 'Beta_Reminder_Note' => 'For Beta' }
			);
			Test.stopTest();

			Assert.areEqual('For Alpha', ModuleSettings.stored('Alpha_Reminder_Note'), 'Alpha keeps its own value');
			Assert.areEqual('For Beta', ModuleSettings.stored('Beta_Reminder_Note'), 'and Beta its own');
			Set<String> rows = new Set<String>();
			for (SettingsController.SectionModel section : SettingsController.getConsoleModel().sections) {
				for (SettingsController.SettingModel setting : section.settings) {
					rows.add(setting.name);
				}
			}
			Assert.isTrue(rows.containsAll(new Set<String>{ 'Alpha_Reminder_Note', 'Beta_Reminder_Note' }), '' + rows);
		}
	}

	@IsTest
	static void aSharedFieldSentWithoutItsRowIsRefusedNotGuessed() {
		System.runAs(TestUsers.admin()) {
			stubSharedFieldRows();

			Test.startTest();
			Boolean refused = false;
			try {
				SettingsController.saveSettings(new Map<String, Object>{ 'Reminder_Note__c' => 'Which one?' });
			} catch (AuraHandledException e) {
				refused = true;
			}
			Test.stopTest();

			Assert.isTrue(refused, 'A field two groups share names no one setting, so nothing is saved');
			Assert.isNull(ModuleSettings.stored('Alpha_Reminder_Note'), 'Alpha is untouched');
			Assert.isNull(ModuleSettings.stored('Beta_Reminder_Note'), 'Beta is untouched');
		}
	}

	@IsTest
	static void theConsoleSaveRefusesRunState() {
		System.runAs(TestUsers.admin()) {
			stubDefinitions();

			Test.startTest();
			Boolean refused = false;
			try {
				SettingsController.saveSettings(new Map<String, Object>{ 'Setup_Steps_Completed__c' => 'start' });
			} catch (AuraHandledException e) {
				refused = true;
			}
			Test.stopTest();

			Assert.isTrue(refused, 'Turn On BarnCRM cannot be marked done through a settings save');
			Assert.isNull(SettingsState.text('Setup_Steps_Completed__c'), 'Nothing is written');
			Assert.areEqual(0, [SELECT COUNT() FROM Setting_Change__c], 'and nothing is audited as a change');
		}
	}

	@IsTest
	static void recordTypeChoicesThatShareALabelShowTheirDeveloperNames() {
		// runs-as: deploying user (a pure function over options; no records, settings or permissions read)
		List<SettingsController.Option> options = new List<SettingsController.Option>();
		for (
			List<String> pair : new List<List<String>>{
				new List<String>{ 'Organization', 'Organization' },
				new List<String>{ 'BarnCRM_Organization', 'Organization' },
				new List<String>{ 'Business', 'Business' }
			}
		) {
			SettingsController.Option option = new SettingsController.Option();
			option.value = pair[0];
			option.label = pair[1];
			options.add(option);
		}

		Test.startTest();
		SettingsController.nameSameLabels(options);
		Test.stopTest();

		Assert.areEqual('Organization (Organization)', options[0].label, 'The org own type names itself');
		Assert.areEqual('Organization (BarnCRM_Organization)', options[1].label, 'and so does BarnCRM own');
		Assert.areEqual('Business', options[2].label, 'A label used once stays as it is');
	}

	@IsTest
	static void theHouseholdChoiceIsMarkedAsDecidedByDetection() {
		System.runAs(TestUsers.admin()) {
			stubMembershipRows();

			Test.startTest();
			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();
			Test.stopTest();

			Map<String, SettingsController.SettingModel> byName = new Map<String, SettingsController.SettingModel>();
			for (SettingsController.SectionModel section : model.sections) {
				for (SettingsController.SettingModel setting : section.settings) {
					byName.put(setting.name, setting);
				}
			}
			Assert.isTrue(
				byName.get('Household_Membership_Mode').detectionDecides,
				'Detection still decides the membership mode, so Save never keeps it in passing'
			);
			Assert.isFalse(byName.get('Household_Name_Pattern').detectionDecides, 'No other row');
		}
	}

	private static SettingsController.SettingModel templateRow(String objectName) {
		SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
			new Setting_Definition__mdt(
				DeveloperName = 'Test_Template',
				MasterLabel = 'Reminder email template name',
				Setting_Key__c = 'Test_Template__c',
				Section__c = 'Events',
				Module__c = 'Core',
				Data_Type__c = SettingsService.RECORD_NAME,
				Record_Object__c = objectName,
				Sort_Order__c = 1
			)
		};
		return SettingsController.getConsoleModel().sections[0].settings[0];
	}

	private static void insertTemplates() {
		insert as system new List<EmailTemplate>{
			new EmailTemplate(
				DeveloperName = 'Barn_Test_Active_Template',
				Name = 'Barn Test Active Template',
				TemplateType = 'text',
				FolderId = UserInfo.getUserId(),
				IsActive = true,
				Subject = 'Hello',
				Body = 'Hello'
			),
			new EmailTemplate(
				DeveloperName = 'Barn_Test_Retired_Template',
				Name = 'Barn Test Retired Template',
				TemplateType = 'text',
				FolderId = UserInfo.getUserId(),
				IsActive = false,
				Subject = 'Hello',
				Body = 'Hello'
			)
		};
	}

	@IsTest
	static void aTemplateRowOffersActiveTemplatesAndKeepsAStoredOne() {
		System.runAs(TestUsers.admin()) {
			insertTemplates();

			Test.startTest();
			SettingsController.SettingModel row = templateRow('EmailTemplate');
			Test.stopTest();

			Assert.areEqual(SettingsService.RECORD_NAME, row.dataType, 'A dropdown, not a name typed by hand');
			Set<String> offered = new Set<String>();
			for (SettingsController.Option option : row.options) {
				offered.add(option.value);
			}
			Assert.isTrue(offered.contains('Barn_Test_Active_Template'), 'An active template is offered');
			Assert.isFalse(offered.contains('Barn_Test_Retired_Template'), 'An inactive one is not');

			// The row is a stand-in, so its value goes straight into the store by its name.
			SettingStore.setForTest('Test_Template', 'Barn_Test_Retired_Template');
			SettingsService.clearCaches();
			row = templateRow('EmailTemplate');
			Assert.areEqual('Barn_Test_Retired_Template', row.value, 'The stored template is shown');
			offered.clear();
			for (SettingsController.Option option : row.options) {
				offered.add(option.value);
			}
			Assert.isTrue(offered.contains('Barn_Test_Retired_Template'), 'and kept as a choice');
		}
	}

	@IsTest
	static void aTemplateRowSavesOnlyATemplateItOffers() {
		System.runAs(TestUsers.admin()) {
			insertTemplates();
			templateRow('EmailTemplate');

			Test.startTest();
			Boolean refused = false;
			try {
				SettingsController.saveSettings(new Map<String, Object>{ 'Test_Template' => 'No_Such_Template' });
			} catch (AuraHandledException e) {
				refused = true;
			}
			SettingsController.saveSettings(new Map<String, Object>{ 'Test_Template' => 'Barn_Test_Active_Template' });
			Test.stopTest();

			Assert.isTrue(refused, 'A name that is no active template is refused');
			Assert.areEqual('Barn_Test_Active_Template', SettingsService.getValue('Test_Template__c'));
		}
	}

	@IsTest
	static void aTemplateRowIsATextBoxWhenTheListCannotBeOffered() {
		System.runAs(TestUsers.admin()) {
			insertTemplates();

			Test.startTest();
			SettingsController.SettingModel missing = templateRow('Not_An_Object__c');
			SettingsService.recordNameLimit = 0;
			SettingsController.SettingModel tooMany = templateRow('EmailTemplate');
			Test.stopTest();

			Assert.areEqual('Text', missing.dataType, 'A text box while the object is absent');
			Assert.areEqual('Text', tooMany.dataType, 'and when there are too many to list');
			Assert.isTrue(tooMany.options.isEmpty(), 'No choices');
		}
	}

	@IsTest
	static void aRowForAModulePermissionIsHiddenFromThoseWithoutIt() {
		System.runAs(TestUsers.admin()) {
			stubDefinitions();
			SettingDefinitionSelector.stubbedRows.add(
				new Setting_Definition__mdt(
					DeveloperName = 'Module_Page',
					MasterLabel = 'Programs page',
					Section__c = SettingSections.AUTOMATION,
					Module__c = 'Programs',
					Data_Type__c = 'Component',
					Component__c = 'modulePage',
					Required_Permission__c = 'Permission_Nobody_Holds',
					Sort_Order__c = 2
				)
			);
			SettingDefinitionSelector.stubbedRows.add(
				new Setting_Definition__mdt(
					DeveloperName = 'Held_Page',
					MasterLabel = 'Held page',
					Section__c = SettingSections.AUTOMATION,
					Module__c = 'Programs',
					Data_Type__c = 'Component',
					Component__c = 'heldPage',
					Required_Permission__c = EDIT_PERMISSION,
					Sort_Order__c = 3
				)
			);

			Test.startTest();
			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();
			Test.stopTest();

			Set<String> shown = new Set<String>();
			for (SettingsController.SectionModel section : model.sections) {
				for (SettingsController.SettingModel setting : section.settings) {
					shown.add(setting.key);
				}
			}
			Assert.isFalse(shown.contains('Module_Page'), 'Not shown without the permission.');
			// Search runs over these same rows in the page, so it never finds Module_Page either.
			Assert.isTrue(shown.contains('Held_Page'), 'Shown to one who holds it, named unprefixed.');
		}
	}

	private static void stubMembershipRows() {
		SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
			new Setting_Definition__mdt(
				DeveloperName = 'Household_Membership_Mode',
				MasterLabel = 'How people belong to a household',
				Setting_Key__c = CoexistenceService.KEY_MEMBERSHIP_MODE,
				Section__c = SettingSections.HOUSEHOLDS,
				Module__c = 'Core',
				Data_Type__c = 'Picklist',
				Picklist_Values__c = 'Contact:One household per person (simple);Junction:A person can belong to more than one household (flexible)',
				Sort_Order__c = 1
			),
			new Setting_Definition__mdt(
				DeveloperName = 'Household_Name_Pattern',
				MasterLabel = 'Household name pattern',
				Setting_Key__c = TEXT_KEY,
				Section__c = SettingSections.HOUSEHOLDS,
				Module__c = 'Core',
				Data_Type__c = 'Text',
				Sort_Order__c = 2
			)
		};
	}

	private static String membershipValueShown() {
		for (SettingsController.SectionModel section : SettingsController.getConsoleModel().sections) {
			for (SettingsController.SettingModel setting : section.settings) {
				if (setting.key == CoexistenceService.KEY_MEMBERSHIP_MODE) {
					return setting.value;
				}
			}
		}
		return 'not shown';
	}

	@IsTest
	static void aHouseholdChoiceNobodyHasMadeShowsOneHouseholdPerPersonSelected() {
		System.runAs(TestUsers.admin()) {
			stubMembershipRows();
			OrgShapeDetector.overrideShape = new OrgShapeDetector.OrgShape();

			Test.startTest();
			String shown = membershipValueShown();
			Test.stopTest();

			Assert.areEqual(
				CoexistenceService.MEMBERSHIP_CONTACT,
				shown,
				'A blank choice is shown as the simple way, never as an empty picklist'
			);
			Assert.isFalse(
				CoexistenceService.membershipModeChosen(),
				'Showing the default does not save it: blank still means not chosen yet'
			);
		}
	}

	@IsTest
	static void savingAnUnrelatedSettingLeavesTheHouseholdChoiceOpenForDetection() {
		System.runAs(TestUsers.admin()) {
			stubMembershipRows();
			OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
			shape.hasPersonAccounts = true;
			OrgShapeDetector.overrideShape = shape;

			Test.startTest();
			SettingsController.saveSettings(new Map<String, Object>{ TEXT_KEY => '{LastName}' });
			Test.stopTest();

			Assert.isFalse(
				CoexistenceService.membershipModeChosen(),
				'An unrelated save must not write the household choice'
			);
			CoexistenceService.applyDetectedMembershipIfUnset();
			Assert.areEqual(
				CoexistenceService.MEMBERSHIP_JUNCTION,
				CoexistenceService.getMembershipMode(),
				'Detection still proposes the flexible way for an org with Person Accounts'
			);
			Assert.areEqual(
				CoexistenceService.MEMBERSHIP_JUNCTION,
				membershipValueShown(),
				'And the console then shows the flexible way'
			);
		}
	}

	@IsTest
	static void aSavedHouseholdChoiceIsShownAsSaved() {
		System.runAs(TestUsers.admin()) {
			stubMembershipRows();
			OrgShapeDetector.overrideShape = new OrgShapeDetector.OrgShape();
			SettingsService.saveValues(
				new Map<String, Object>{
					CoexistenceService.KEY_MEMBERSHIP_MODE => CoexistenceService.MEMBERSHIP_JUNCTION
				}
			);

			Assert.areEqual(
				CoexistenceService.MEMBERSHIP_JUNCTION,
				membershipValueShown(),
				'A choice somebody made is never replaced by the default'
			);
		}
	}

	@IsTest
	static void savesWhatMariaChanged() {
		System.runAs(TestUsers.admin()) {
			stubDefinitions();
			Assert.isTrue(
				FeatureManagement.checkPermission(EDIT_PERMISSION),
				'The permission set built in setup carries Manage BarnCRM Settings'
			);

			Test.startTest();
			SettingsController.ConsoleModel model = SettingsController.saveSettings(
				new Map<String, Object>{ TEXT_KEY => 'The {LastName} Family' }
			);
			Test.stopTest();

			Assert.isTrue(model.canEdit, 'The page comes back knowing Maria may keep editing');
			Assert.areEqual(
				'The {LastName} Family',
				SettingsService.getValue(TEXT_KEY),
				'The value Maria typed is the one in force'
			);
			Assert.areEqual(
				1,
				SettingsController.getRecentChanges(10).size(),
				'Her change is on the recent changes list'
			);
		}
	}

	private static void stubAddressDefinitions() {
		TestSettings.stubAddressDefinitions();
	}

	@IsTest
	static void savesTheOrganizationAddressAndReadsItBackByPart() {
		System.runAs(TestUsers.admin()) {
			stubAddressDefinitions();

			Test.startTest();
			SettingsController.saveSettings(
				new Map<String, Object>{
					'Organization_Street__c' => '14 Bridge Street',
					'Organization_City__c' => 'Springfield',
					'Organization_State__c' => 'IL',
					'Organization_Postal_Code__c' => '62701'
				}
			);
			Map<String, String> parts = SettingsController.getOrganizationAddress();
			Test.stopTest();

			Assert.areEqual('Springfield', parts.get('Organization_City__c'), 'The city she typed');
			Assert.areEqual('', parts.get('Organization_Country__c'), 'Country stayed optional');
			Assert.areEqual(6, parts.size(), 'Every part is answered, saved or not');
		}
	}

	@IsTest
	static void refusesAHalfFilledAddressWithAFriendlyMessageAndSavesNothing() {
		System.runAs(TestUsers.admin()) {
			stubAddressDefinitions();
			String message;

			Test.startTest();
			try {
				SettingsController.saveSettings(
					new Map<String, Object>{
						'Organization_Street__c' => '14 Bridge Street',
						'Organization_City__c' => 'Springfield'
					}
				);
			} catch (AuraHandledException e) {
				message = e.getMessage();
			}
			Test.stopTest();

			Assert.isNotNull(message, 'A street and city alone are not an address');
			Assert.isTrue(
				message.contains(System.Label.Core_OrganizationAddress_PostalCode),
				'The message names the missing Zip Code'
			);
			Assert.areEqual(
				'',
				SettingsController.getOrganizationAddress().get('Organization_Street__c'),
				'Nothing was saved'
			);
		}
	}

	@IsTest
	static void letsAStandardUserWithThePermissionSave() {
		System.runAs(TestUsers.admin()) {
			User maria = [
				SELECT Id
				FROM User
				WHERE LastName = 'Alvarez' AND IsActive = TRUE
				LIMIT 1
			];
			Boolean saved = false;

			Test.startTest();
			System.runAs(maria) {
				stubDefinitions();
				SettingsController.ConsoleModel model = SettingsController.saveSettings(
					new Map<String, Object>{ TEXT_KEY => 'The {LastName} Family' }
				);
				saved = model.canEdit;
			}
			Test.stopTest();

			Assert.isTrue(saved, 'Maria is on the Standard User profile and holds only the permission, and she saves');
		}
	}

	@IsTest
	static void tellsDavidWhichPermissionHeNeeds() {
		System.runAs(TestUsers.admin()) {
			stubDefinitions();
			User david = buildDavid();
			System.runAs(TestUsers.setupRunner()) {
				insert as system david;
			}
			Boolean refused = false;

			Test.startTest();
			System.runAs(david) {
				SettingsController.ConsoleModel model = SettingsController.getConsoleModel();
				Assert.isFalse(model.canEdit, 'David may read the settings but not change them');
				try {
					SettingsController.saveSettings(new Map<String, Object>{ TEXT_KEY => 'The {LastName} Clan' });
				} catch (AuraHandledException e) {
					refused = true;
				}
			}
			Test.stopTest();

			Assert.isTrue(refused, 'Saving without the permission is refused');
		}
	}

	@IsTest
	static void savingNothingChangesNothing() {
		System.runAs(TestUsers.admin()) {
			stubDefinitions();

			Test.startTest();
			SettingsController.ConsoleModel model = SettingsController.saveSettings(new Map<String, Object>());
			Test.stopTest();

			Assert.isNotNull(model, 'An empty save still returns the page');
			Assert.areEqual(
				0,
				SettingsController.getRecentChanges(10).size(),
				'Nothing was changed, so nothing is recorded'
			);
		}
	}

	@IsTest
	static void listsRecentChangesForThePageFooter() {
		System.runAs(TestUsers.admin()) {
			insert new Setting_Change__c(
				Setting_Name__c = TEXT_KEY,
				Old_Value__c = 'The {LastName} Family',
				New_Value__c = 'The {LastName} Household',
				Changed_By__c = UserInfo.getUserId(),
				Changed_At__c = System.now()
			);

			Test.startTest();
			List<SettingsController.ChangeModel> changes = SettingsController.getRecentChanges(5);
			Test.stopTest();

			Assert.areEqual(1, changes.size(), 'The change is listed');
			Assert.areEqual(TEXT_KEY, changes[0].settingName, 'The row names the setting');
			Assert.isNotNull(changes[0].changedBy, 'The row names who changed it');
			Assert.isNotNull(changes[0].changedAt, 'The row says when');
		}
	}

	@IsTest
	static void recentChangesNameASettingByItsLabel() {
		System.runAs(TestUsers.admin()) {
			stubDefinitions();
			insert new List<Setting_Change__c>{
				new Setting_Change__c(
					Setting_Name__c = SettingsService.CORE_SETTINGS_OBJECT + '.' + TEXT_KEY,
					Changed_By__c = UserInfo.getUserId(),
					Changed_At__c = System.now()
				),
				new Setting_Change__c(
					Setting_Name__c = 'Org Checkup: Create the missing rollups',
					Changed_By__c = UserInfo.getUserId(),
					Changed_At__c = System.now().addMinutes(-1)
				)
			};

			Test.startTest();
			List<SettingsController.ChangeModel> changes = SettingsController.getRecentChanges(5);
			Test.stopTest();

			Set<String> names = new Set<String>();
			for (SettingsController.ChangeModel change : changes) {
				names.add(change.settingName);
			}
			Assert.isTrue(
				names.contains('Household name pattern'),
				'A setting reads as its label, not its API name: ' + names
			);
			Assert.isTrue(
				names.contains('Org Checkup: Create the missing rollups'),
				'A row that is not a setting reads as it was stored: ' + names
			);
		}
	}

	@IsTest
	static void recentChangesHideRowsWhoseShownValuesMatch() {
		System.runAs(TestUsers.admin()) {
			String sameName = 'Org Checkup: A fix that changed nothing shown';
			insert new List<Setting_Change__c>{
				// Both sides read the same: not a visible change.
				new Setting_Change__c(
					Setting_Name__c = sameName,
					Old_Value__c = 'Same',
					New_Value__c = 'Same',
					Changed_By__c = UserInfo.getUserId(),
					Changed_At__c = System.now()
				),
				// A real change stays.
				new Setting_Change__c(
					Setting_Name__c = SettingsService.CORE_SETTINGS_OBJECT + '.' + TEXT_KEY,
					Old_Value__c = 'The {LastName} Family',
					New_Value__c = 'The {LastName} Household',
					Changed_By__c = UserInfo.getUserId(),
					Changed_At__c = System.now().addMinutes(-1)
				)
			};

			Test.startTest();
			List<SettingsController.ChangeModel> changes = SettingsController.getRecentChanges(5);
			Test.stopTest();

			Assert.areEqual(1, changes.size(), 'Only the row that reads differently is listed');
			Assert.areNotEqual(
				sameName,
				changes[0].settingName,
				'The row with matching shown values is the one hidden'
			);
		}
	}

	@IsTest
	static void recentChangesShowARecordSettingByTheRecordsName() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				new Setting_Definition__mdt(
					DeveloperName = 'Preferred_Account',
					MasterLabel = 'Preferred account',
					Setting_Key__c = 'Preferred_Account__c',
					Section__c = SettingSections.GENERAL,
					Module__c = 'Core',
					Data_Type__c = SettingsService.RECORD,
					Record_Object__c = 'Account',
					Sort_Order__c = 1
				)
			};
			Account account = TestDataFactory.organization(new Account(Name = 'Riverside Test Trust'));
			insert account;
			// A well formed Account Id that no record has (the local `account` shadows the Account type).
			String gone = String.valueOf(account.Id).left(3) + '000000000001';
			String stored = SettingsService.CORE_SETTINGS_OBJECT + '.Preferred_Account__c';
			insert new List<Setting_Change__c>{
				new Setting_Change__c(
					Setting_Name__c = stored,
					Old_Value__c = gone,
					New_Value__c = String.valueOf(account.Id),
					Changed_By__c = UserInfo.getUserId(),
					Changed_At__c = System.now()
				)
			};

			Test.startTest();
			List<SettingsController.ChangeModel> changes = SettingsController.getRecentChanges(5);
			Test.stopTest();

			Assert.areEqual(1, changes.size(), 'The change is listed');
			Assert.areEqual('Riverside Test Trust', changes[0].newValue, 'The record reads by name');
			Assert.areEqual(
				System.Label.Core_Settings_RecordUnavailable,
				changes[0].oldValue,
				'A record that is gone or unreadable reads as a plain fallback, never an Id'
			);
		}
	}

	@IsTest
	static void recentChangesShowARecordTypeByItsLabel() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				new Setting_Definition__mdt(
					DeveloperName = 'Picked_Type',
					MasterLabel = 'Picked type',
					Setting_Key__c = 'Picked_Type__c',
					Section__c = SettingSections.GENERAL,
					Module__c = 'Core',
					Data_Type__c = SettingsService.RECORD_TYPE,
					Record_Object__c = 'Account',
					Sort_Order__c = 1
				)
			};
			insert new Setting_Change__c(
				Setting_Name__c = SettingsService.CORE_SETTINGS_OBJECT + '.Picked_Type__c',
				Old_Value__c = AccountKinds.NO_RECORD_TYPE,
				New_Value__c = 'Not_A_Real_Type',
				Changed_By__c = UserInfo.getUserId(),
				Changed_At__c = System.now()
			);

			Test.startTest();
			List<SettingsController.ChangeModel> changes = SettingsController.getRecentChanges(5);
			Test.stopTest();

			Assert.areEqual(
				System.Label.Core_Settings_NoRecordType,
				changes[0].oldValue,
				'No record type reads as its label'
			);
			Assert.areEqual('Not_A_Real_Type', changes[0].newValue, 'A value no record type names reads as stored');
		}
	}

	@IsTest
	static void recentChangesShowAChoiceByItsLabel() {
		System.runAs(TestUsers.admin()) {
			stubDefinitions();
			Datetime now = System.now();
			insert new List<Setting_Change__c>{
				new Setting_Change__c(
					Setting_Name__c = SettingsService.CORE_SETTINGS_OBJECT + '.Test_Fit_Choice__c',
					Old_Value__c = 'Standalone',
					New_Value__c = 'Retired',
					Changed_By__c = UserInfo.getUserId(),
					Changed_At__c = now
				)
			};

			Test.startTest();
			List<SettingsController.ChangeModel> changes = SettingsController.getRecentChanges(5);
			Test.stopTest();

			Assert.areEqual(1, changes.size(), 'The change is listed');
			Assert.areEqual('On its own', changes[0].oldValue, 'A choice reads as its label');
			Assert.areEqual('Retired', changes[0].newValue, 'A value no choice names reads as stored');
		}
	}

	@IsTest
	static void aRecordRowNamesItsObjectAndARecordTypeRowListsItsChoices() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				new Setting_Definition__mdt(
					DeveloperName = 'Picked_Account',
					MasterLabel = 'Picked account',
					Setting_Key__c = 'Organization_Legal_Name__c',
					Section__c = SettingSections.GENERAL,
					Module__c = 'Core',
					Data_Type__c = SettingsService.RECORD,
					Record_Object__c = 'Account',
					Sort_Order__c = 1
				),
				new Setting_Definition__mdt(
					DeveloperName = 'Picked_Record_Types',
					MasterLabel = 'Picked record types',
					Setting_Key__c = 'Formal_Greeting_Pattern__c',
					Section__c = SettingSections.GENERAL,
					Module__c = 'Core',
					Data_Type__c = SettingsService.RECORD_TYPE_LIST,
					Record_Object__c = 'Account',
					Sort_Order__c = 2
				),
				new Setting_Definition__mdt(
					DeveloperName = 'Picked_From_Nowhere',
					MasterLabel = 'Picked from an object this org lacks',
					Setting_Key__c = 'Informal_Greeting_Pattern__c',
					Section__c = SettingSections.GENERAL,
					Module__c = 'Core',
					Data_Type__c = SettingsService.RECORD,
					Record_Object__c = 'Not_An_Object_Here__c',
					Sort_Order__c = 3
				)
			};

			Test.startTest();
			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();
			Test.stopTest();

			List<SettingsController.SettingModel> rows = model.sections[0].settings;
			Assert.areEqual(2, rows.size(), 'A row about an object this org lacks is left out');
			Assert.areEqual('Account', rows[0].objectApiName, 'The picker is told its object');
			Assert.areEqual(
				SettingsService.recordTypes(Account.SObjectType).size(),
				rows[1].options.size(),
				'Every active record type is offered'
			);
			Assert.isNotNull(rows[1].options[0].label, 'Each choice carries the label Setup shows');
			Assert.isNotNull(rows[1].options[0].value, 'Each choice stores its developer name');
		}
	}

	@IsTest
	static void theOrganizationRecordTypeRowIsOneChoiceNeverBlank() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();
			Test.stopTest();

			SettingsController.SettingModel row = rowWithKey(
				model,
				SettingSections.GENERAL,
				AccountKinds.KEY_ORGANIZATION_RECORD_TYPE
			);
			Assert.isNotNull(row, 'General always shows the record type for organizations');
			Assert.areEqual(SettingsService.RECORD_TYPE, row.dataType, 'One record type');
			// The candidates, or with none Core's own record type when it is active.
			Integer choices = AccountKinds.organizationChoices().size();
			SettingsController.Option last = row.options[row.options.size() - 1];
			if (AccountKinds.noRecordTypeAllowed()) {
				Assert.areEqual(choices + 1, row.options.size(), 'Where it works: then No record type');
				Assert.areEqual(AccountKinds.NO_RECORD_TYPE, last.value, 'Stored as Master');
				Assert.areEqual(System.Label.Core_Settings_NoRecordType, last.label, 'Shown by name');
			} else {
				Assert.areEqual(
					choices,
					row.options.size(),
					'The candidates, or Core\'s own: No record type would not work here'
				);
				Assert.areNotEqual(AccountKinds.NO_RECORD_TYPE, last.value, 'Never offered');
				if (AccountKinds.candidateRecordTypes().isEmpty()) {
					Assert.areEqual(
						AccountKinds.SHIPPED_RECORD_TYPE,
						last.value,
						'No candidate: Core\'s own is offered'
					);
				}
			}
			Assert.areEqual(
				AccountKinds.detectOrganizationRecordType(),
				row.value,
				'Nothing stored: the detected record type is shown, never a blank'
			);
			Assert.isTrue(row.unsavedDefault, 'Shown, not saved, until somebody keeps it');
			for (SettingsController.Option option : row.options) {
				Assert.isFalse(
					option.label.toLowerCase().contains('household'),
					'A household record type is never offered'
				);
			}
		}
	}

	/** In the one shape where No record type works, injected so it holds in any org, it is offered and in force. */
	@IsTest
	static void theOrganizationRecordTypeRowOffersNoRecordTypeWhereItWorks() {
		System.runAs(TestUsers.admin()) {
			AccountKindsTestData.useNoRecordType();

			Test.startTest();
			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();
			Test.stopTest();

			SettingsController.SettingModel row = rowWithKey(
				model,
				SettingSections.GENERAL,
				AccountKinds.KEY_ORGANIZATION_RECORD_TYPE
			);
			SettingsController.Option last = row.options[row.options.size() - 1];
			Assert.areEqual(AccountKinds.NO_RECORD_TYPE, last.value, 'Offered last');
			Assert.areEqual(AccountKinds.NO_RECORD_TYPE, row.value, 'And shown as the value in force');
		}
	}

	@IsTest
	static void aFieldListRowOffersTheObjectsCustomFieldsAndName() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				new Setting_Definition__mdt(
					DeveloperName = 'Address_Card_Fields',
					MasterLabel = 'Address Card Fields',
					Setting_Key__c = 'Address_Card_Fields__c',
					Section__c = 'Addresses',
					Module__c = 'Core',
					Data_Type__c = SettingsService.FIELD_LIST,
					Record_Object__c = 'Address__c',
					Sort_Order__c = 1
				)
			};

			Test.startTest();
			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();
			Test.stopTest();

			SettingsController.SettingModel row = model.sections[0].settings[0];
			Set<String> offered = new Set<String>();
			for (SettingsController.Option option : row.options) {
				offered.add(option.value);
			}
			String verification = Address__c.Verification_Status__c.getDescribe().getName();
			Assert.isTrue(offered.contains(verification), 'A custom field is offered: ' + offered);
			Assert.isTrue(offered.contains('Name'), 'The address number is offered');
			Assert.isFalse(offered.contains('CreatedById'), 'A system field is not');
			Assert.isTrue(String.isBlank(row.value), 'Nothing is ticked until an admin ticks it');
			// RM1 with AH1: none ticked is not a shown default, so there is nothing to keep.
			Assert.isFalse(row.unsavedDefault, 'No Keep this setting for a list with none ticked');
			Assert.isFalse(row.detectionMayChange, 'Detection never writes this row');
		}
	}

	private static SettingsController.SettingModel fieldPicklistRow(String source) {
		SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
			new Setting_Definition__mdt(
				DeveloperName = 'Address_Card_Fields',
				MasterLabel = 'Address Card Fields',
				Setting_Key__c = 'Address_Card_Fields__c',
				Section__c = 'Addresses',
				Module__c = 'Core',
				Data_Type__c = SettingsService.PICKLIST_FROM_FIELD,
				Record_Object__c = source,
				Sort_Order__c = 1
			)
		};
		return SettingsController.getConsoleModel().sections[0].settings[0];
	}

	@IsTest
	static void aPicklistFromFieldRowOffersActiveValuesAndShowsAnInactiveStoredOne() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			SettingsController.SettingModel row = fieldPicklistRow('Account.Industry');
			Test.stopTest();

			Integer activeCount = 0;
			for (Schema.PicklistEntry entry : Account.Industry.getDescribe().getPicklistValues()) {
				activeCount += entry.isActive() ? 1 : 0;
			}
			Assert.areEqual(SettingsService.PICKLIST_FROM_FIELD, row.dataType);
			Assert.areEqual(activeCount, row.options.size(), 'Only active values are offered');

			TestDataFactory.putSetting('Address_Card_Fields__c', 'Retired Value');
			row = fieldPicklistRow('Account.Industry');
			Assert.areEqual('Retired Value', row.value, 'The stored value is shown');
			Assert.areEqual(activeCount + 1, row.options.size(), 'and kept as a choice');
		}
	}

	@IsTest
	static void aPicklistFromFieldRowTheOrgLacksFallsBackToText() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			SettingsController.SettingModel row = fieldPicklistRow('Not_An_Object__c.Status__c');
			Test.stopTest();

			Assert.areEqual('Text', row.dataType, 'A text box while the field is absent');
			Assert.isTrue(row.options.isEmpty(), 'No choices');
		}
	}

	@IsTest
	static void setupChecksSayWhetherEachPrerequisiteIsMet() {
		System.runAs(TestUsers.admin()) {
			SettingsController.emailAllowedOverride = true;
			Map<String, Boolean> met = SettingsController.getSetupChecks();

			SettingsController.emailAllowedOverride = false;
			Map<String, Boolean> unmet = SettingsController.getSetupChecks();

			Assert.isTrue(met.get(SettingsController.CHECK_EMAIL), 'Email allowed is done');
			Assert.isFalse(unmet.get(SettingsController.CHECK_EMAIL), 'Email blocked');
			Assert.isFalse(
				met.containsKey('fiscalYear'),
				'BarnCRM keeps no fiscal year of its own, so there is nothing to ' +
				'compare with Setup and no fiscal year check'
			);
		}
	}

	@IsTest
	static void theConsoleShowsSetupValuesReadOnlyWhereTheyBelong() {
		System.runAs(TestUsers.admin()) {
			FiscalYearSelector.setTestStartMonth(7);
			SetupValueSelector.organizationNameOverride = 'Barn Rescue';

			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();

			SettingsController.SettingModel fiscal = rowWithKey(model, 'General', 'FiscalYearStartMonth');
			Assert.isNotNull(fiscal, 'General shows the fiscal year start from Setup');
			Assert.areEqual('SetupValue', fiscal.dataType, 'Shown read only, never edited here');
			Assert.areEqual(FiscalYearSelector.monthName(7), fiscal.value, 'The org month by name');
			Assert.areEqual('Organization', fiscal.settingsObject, 'It names Setup, not a setting');

			List<SettingsController.SettingModel> organization = rowsOf(model, 'Organization');
			Assert.areEqual('Name', organization[0].key, 'Organization name heads its section');
			Assert.areEqual('SetupValue', organization[0].dataType, 'Read only, from Setup');
			Assert.areEqual('Barn Rescue', organization[0].value, 'The name Setup holds');
			Assert.areEqual('Organization_Legal_Name__c', organization[1].key, 'The legal name sits directly below it');
		}
	}

	@IsTest
	static void aSetupValueRowNamingAnUnknownValueIsLeftOut() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				new Setting_Definition__mdt(
					DeveloperName = 'Unknown_Setup_Value',
					MasterLabel = 'Unknown',
					Setting_Key__c = 'Phone',
					Settings_Object__c = 'Organization',
					Section__c = 'General',
					Module__c = 'Core',
					Data_Type__c = 'SetupValue',
					Sort_Order__c = 1
				)
			};

			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();

			Assert.isNull(
				rowWithKey(model, 'General', 'Phone'),
				'Only the values SetupValueSelector lists can be shown, so a row cannot be ' +
				'pointed at an arbitrary field'
			);
		}
	}

	@IsTest
	static void aBlankAddressUpdatesSettingShowsTheShippedChoice() {
		System.runAs(TestUsers.admin()) {
			// A row name of its own, so the Addresses feature switch does not hide it.
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				new Setting_Definition__mdt(
					DeveloperName = 'Address_Updates_Row',
					MasterLabel = 'Address Updates',
					Setting_Key__c = 'Contact_Address_Change_Behavior__c',
					Section__c = SettingSections.ADDRESSES,
					Module__c = 'Core',
					Data_Type__c = 'Picklist',
					Picklist_Values__c = 'Update household:Everyone in the household moves together;Create personal address:Only that person moves;Manual:Nobody moves until you choose',
					Sort_Order__c = 1
				)
			};
			// Saved once, then emptied.
			TestDataFactory.putSetting('Contact_Address_Change_Behavior__c', 'Manual');
			TestDataFactory.putSetting('Contact_Address_Change_Behavior__c', null);

			Test.startTest();
			String shown;
			for (SettingsController.SectionModel section : SettingsController.getConsoleModel().sections) {
				for (SettingsController.SettingModel setting : section.settings) {
					if (setting.key == 'Contact_Address_Change_Behavior__c') {
						shown = setting.value;
					}
				}
			}
			Test.stopTest();

			Assert.areEqual(
				'Update household',
				shown,
				'A blank Address Updates reads as everyone moving together, so it shows that choice, never an empty box'
			);
		}
	}

	private static List<SettingsController.SettingModel> rowsOf(
		SettingsController.ConsoleModel model,
		String sectionName
	) {
		for (SettingsController.SectionModel section : model.sections) {
			if (section.name == sectionName) {
				return section.settings;
			}
		}
		return new List<SettingsController.SettingModel>();
	}

	private static SettingsController.SettingModel rowWithKey(
		SettingsController.ConsoleModel model,
		String sectionName,
		String key
	) {
		for (SettingsController.SettingModel setting : rowsOf(model, sectionName)) {
			if (setting.key == key) {
				return setting;
			}
		}
		return null;
	}

	// Owner QA 2026-10-31 and 2026-11-05: the Custom Metadata note stayed after the Apex setting
	// was turned on, and BarnCRM Admin alone should be enough to save entries.
	@IsTest
	static void theMetadataCheckIsMetByBarnCrmAdminOrMetadataAdminAlone() {
		Map<String, Boolean> withoutPermission;
		System.runAs(TestUsers.standardUser('NoMetadata')) {
			withoutPermission = SettingsController.getSetupChecks();
		}
		Map<String, Boolean> admin;
		System.runAs(TestUsers.admin()) {
			admin = SettingsController.getSetupChecks();
		}
		Map<String, Boolean> metadataAdmin;
		System.runAs(TestUsers.withPermissionSets(new List<String>{ 'BarnCRM_Metadata_Admin' })) {
			metadataAdmin = SettingsController.getSetupChecks();
		}

		Assert.isFalse(
			withoutPermission.get(SettingsController.CHECK_METADATA),
			'Without Manage BarnCRM Metadata the note is not done'
		);
		Assert.isTrue(
			admin.get(SettingsController.CHECK_METADATA),
			'BarnCRM Admin carries Manage BarnCRM Metadata, before any save'
		);
		Assert.isTrue(
			metadataAdmin.get(SettingsController.CHECK_METADATA),
			'BarnCRM Metadata Admin still carries it on its own'
		);
	}

	@IsTest
	static void aSetupCheckThatCannotBeReadIsLeftOut() {
		System.runAs(TestUsers.admin()) {
			SettingsController.emailAllowedOverride = true;
			Map<String, Boolean> checks = SettingsController.getSetupChecks();

			Assert.isTrue(checks.containsKey(SettingsController.CHECK_EMAIL), 'The email check answers');

			SettingsController.emailAllowedOverride = null;
			Assert.isNotNull(
				SettingsController.getSetupChecks(),
				'Asking this org itself whether it may send email never fails the page'
			);
		}
	}

	@IsTest
	static void aSettingNobodyHasSavedShowsItsDefaultNotAnEmptyBox() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				effectiveDefaultRow('Test_Digest', 'Error_Digest_Frequency__c', 'Picklist'),
				effectiveDefaultRow('Test_Retention', 'Error_Log_Retention_Days__c', 'Number'),
				effectiveDefaultRow('Test_Membership', 'Household_Membership_Mode__c', 'Picklist'),
				effectiveDefaultRow('Test_Pattern', 'Household_Name_Pattern__c', 'Text'),
				setupValueRow()
			};
			OrgShapeDetector.overrideShape = new OrgShapeDetector.OrgShape();
			SetupValueSelector.organizationNameOverride = 'Barn Rescue';
			Assert.isNull(SettingStore.dmlAtLastSend, 'Nothing has been saved.');

			SettingsController.ConsoleModel model = SettingsController.getConsoleModel();

			Map<String, String> valueByKey = new Map<String, String>();
			for (SettingsController.SectionModel section : model.sections) {
				for (SettingsController.SettingModel setting : section.settings) {
					valueByKey.put(setting.key, setting.value);
				}
			}
			Assert.areEqual('Daily', valueByKey.get('Error_Digest_Frequency__c'), 'Default shown');
			Assert.areEqual('180', valueByKey.get('Error_Log_Retention_Days__c'), 'Number default shown');
			Assert.areEqual(
				CoexistenceService.MEMBERSHIP_CONTACT,
				valueByKey.get('Household_Membership_Mode__c'),
				'A blank household choice shows one household per person selected, ' +
				'not the empty value the effective default leaves it as'
			);
			Assert.isTrue(
				String.isBlank(SettingsService.coreText('Household_Membership_Mode__c')),
				'Showing it stores nothing, so detection may still propose the flexible way'
			);
			Assert.areEqual(
				'The {LastName} Family',
				valueByKey.get('Household_Name_Pattern__c'),
				'A text setting shows its shipped pattern'
			);
			Assert.areEqual(
				'Barn Rescue',
				valueByKey.get('Name'),
				'A value from Setup is read from Setup, never given a default of BarnCRM'
			);
			Assert.isNull(SettingStore.dmlAtLastSend, 'Opening the page saved nothing');
		}
	}

	private static Map<String, SettingsController.SettingModel> rowsByKey(SettingsController.ConsoleModel model) {
		Map<String, SettingsController.SettingModel> rows = new Map<String, SettingsController.SettingModel>();
		for (SettingsController.SectionModel section : model.sections) {
			for (SettingsController.SettingModel setting : section.settings) {
				rows.put(setting.key, setting);
			}
		}
		return rows;
	}

	@IsTest
	static void anUnsavedDefaultIsMarkedAndKeepingItSavesExactlyThatValue() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				effectiveDefaultRow('Test_Digest', 'Error_Digest_Frequency__c', 'Picklist'),
				effectiveDefaultRow('Test_Membership', 'Household_Membership_Mode__c', 'Picklist'),
				effectiveDefaultRow('Test_Auto_Create', CHECKBOX_KEY, 'Checkbox')
			};
			OrgShapeDetector.overrideShape = new OrgShapeDetector.OrgShape();
			Map<String, SettingsController.SettingModel> before = rowsByKey(SettingsController.getConsoleModel());
			Assert.isTrue(before.get('Household_Membership_Mode__c').unsavedDefault, 'Membership not saved');
			Assert.isTrue(before.get('Error_Digest_Frequency__c').unsavedDefault, 'Not saved');
			Assert.isFalse(before.get(CHECKBOX_KEY).unsavedDefault, 'A checkbox is never an unsaved default');
			Assert.isFalse(
				before.get('Household_Membership_Mode__c').detectionMayChange,
				'Without Person Accounts detection keeps the simple way, so it may be kept'
			);

			Test.startTest();
			Map<String, SettingsController.SettingModel> after = rowsByKey(
				SettingsController.saveSettings(
					new Map<String, Object>{
						'Household_Membership_Mode__c' => before.get('Household_Membership_Mode__c').value
					}
				)
			);
			Test.stopTest();

			Assert.areEqual(
				CoexistenceService.MEMBERSHIP_CONTACT,
				SettingsService.coreText('Household_Membership_Mode__c'),
				'Keeping the shown household choice stores exactly that choice'
			);
			Assert.areEqual(
				1,
				SettingsController.getRecentChanges(10).size(),
				'A kept default is in the change history, as a choice by hand would be'
			);
			Assert.isFalse(after.get('Household_Membership_Mode__c').unsavedDefault, 'Saved');
			Assert.isTrue(
				after.get('Error_Digest_Frequency__c').unsavedDefault,
				'A default nobody kept is still offered'
			);
		}
	}

	@IsTest
	static void aHouseholdDefaultDetectionWouldReplaceIsNotOfferedForKeeping() {
		System.runAs(TestUsers.admin()) {
			stubMembershipRows();
			OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
			shape.hasPersonAccounts = true;
			OrgShapeDetector.overrideShape = shape;

			Test.startTest();
			Map<String, SettingsController.SettingModel> rows = rowsByKey(SettingsController.getConsoleModel());
			Test.stopTest();

			SettingsController.SettingModel membership = rows.get(CoexistenceService.KEY_MEMBERSHIP_MODE);
			Assert.areEqual(CoexistenceService.MEMBERSHIP_CONTACT, membership.value, 'Shown');
			Assert.isTrue(membership.unsavedDefault, 'Still a default nobody saved');
			Assert.isTrue(
				membership.detectionMayChange,
				'Detection would choose the flexible way on a Person Account org, so no keep'
			);
			Assert.areEqual(
				CoexistenceService.MEMBERSHIP_JUNCTION,
				CoexistenceService.membershipDetectionWouldChoose(),
				'What detection would write'
			);
		}
	}

	private static Setting_Definition__mdt setupValueRow() {
		return new Setting_Definition__mdt(
			DeveloperName = 'Test_Organization_Name',
			MasterLabel = 'Organization name',
			Setting_Key__c = 'Name',
			Settings_Object__c = 'Organization',
			Section__c = SettingSections.ORGANIZATION,
			Module__c = 'Core',
			Data_Type__c = 'SetupValue',
			Sort_Order__c = 1
		);
	}

	@IsTest
	static void aBlankTextRowSaysWhatItMeansAndOffersCompanyInformation() {
		System.runAs(TestUsers.admin()) {
			Setting_Definition__mdt legalName = effectiveDefaultRow(
				'Test_Legal_Name',
				'Organization_Legal_Name__c',
				'Text'
			);
			legalName.Section__c = SettingSections.ORGANIZATION;
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				legalName,
				effectiveDefaultRow('Test_Recipients', 'Error_Digest_Recipients__c', 'Text'),
				effectiveDefaultRow('Test_Pattern', 'Household_Name_Pattern__c', 'Text')
			};
			CompanyInformation.companyOverride = (Organization) JSON.deserialize(
				'{"Name":"Barn Rescue Inc"}',
				Organization.class
			);
			Map<String, SettingsController.SettingModel> blank = rowsByKey(SettingsController.getConsoleModel());

			SettingsController.SettingModel name = blank.get('Organization_Legal_Name__c');
			Assert.isTrue(String.isBlank(name.value), 'Nothing is filled in for the admin');
			Assert.areEqual(System.Label.Core_Settings_NotSet, name.defaultText, 'Says Not set');
			Assert.isTrue(name.unsavedDefault, 'Marked Default, as every blank row is');
			Assert.areEqual('Barn Rescue Inc', name.suggestedValue, 'Company Information offered');
			SettingsController.SettingModel recipients = blank.get('Error_Digest_Recipients__c');
			Assert.areEqual(
				System.Label.Core_Settings_DigestRecipientsDefault,
				recipients.defaultText,
				'A blank list sends the digest to every settings administrator, and says so'
			);
			Assert.isNull(recipients.suggestedValue, 'Nothing to suggest for recipients');
			SettingsController.SettingModel pattern = blank.get('Household_Name_Pattern__c');
			Assert.isNull(pattern.defaultText, 'A row with a default value shows that value');

			SettingsService.saveValues(
				new Map<String, Object>{ 'Organization_Legal_Name__c' => 'Barn Rescue Society' }
			);
			SettingsController.SettingModel saved = rowsByKey(SettingsController.getConsoleModel())
				.get('Organization_Legal_Name__c');
			Assert.isNull(saved.defaultText, 'A saved name is shown as itself');
			Assert.isNull(saved.suggestedValue, 'And nothing is offered over it');
			Assert.isFalse(saved.unsavedDefault, 'No longer a default');
		}
	}

	/** A row that declares what its blank does shows that sentence in the empty box. */
	@IsTest
	static void aRowThatDeclaresWhatBlankMeansShowsIt() {
		System.runAs(TestUsers.admin()) {
			Setting_Definition__mdt recipients = effectiveDefaultRow(
				'Test_Recipients_Declared',
				'Error_Digest_Recipients__c',
				'Text'
			);
			recipients.Blank_Means__c = 'Blank means the test sentence.';
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{ recipients };
			SettingsController.SettingModel row = rowsByKey(SettingsController.getConsoleModel())
				.get('Error_Digest_Recipients__c');

			Assert.areEqual('Blank means the test sentence.', row.defaultText, 'The row own sentence is shown');
			Assert.isTrue(row.unsavedDefault, 'Marked Default, with nothing to keep');
		}
	}

	private static Setting_Definition__mdt effectiveDefaultRow(String developerName, String key, String dataType) {
		return new Setting_Definition__mdt(
			DeveloperName = developerName,
			MasterLabel = developerName,
			Setting_Key__c = key,
			Section__c = SettingSections.GENERAL,
			Module__c = 'Core',
			Data_Type__c = dataType,
			Picklist_Values__c = dataType == 'Picklist'
				? 'Daily:Daily;Weekly:Weekly;Contact:Contact;Junction:Junction;Standalone:Standalone'
				: null,
			Sort_Order__c = 1
		);
	}
}
