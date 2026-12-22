/**
 * Core has to run on an org where no other BarnCRM package is installed, so detection
 * answers honestly and nothing static ever names another package's schema.
 */
@IsTest(testFor='ApexClass:ModuleDetectionService')
private class ModuleDetectionServiceTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void listsEveryPackageAndSaysWhichAreHere() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = true;
			showNonprofit(true);

			Test.startTest();
			List<ModuleDetectionService.ModuleInfo> modules = ModuleDetectionService.getModules();
			Test.stopTest();

			Assert.areEqual(
				nonprofitOffered(),
				modules.size(),
				'With the nonprofit modules shown, every module in the catalog is offered'
			);
			Assert.areEqual('Core', modules[0].name, 'Core comes first and is always here');
			Assert.isTrue(modules[0].present, 'Core is the package this code is in');
			for (Integer i = 1; i < modules.size(); i++) {
				Assert.isTrue(
					modules[i].label.startsWith('BarnCRM '),
					'Every module is shown as BarnCRM and its name: ' + modules[i].label
				);
			}
			for (ModuleDetectionService.ModuleInfo module : modules) {
				Assert.isTrue(
					module.docsUrl.endsWith('/README.md'),
					'Every module links to its own README, not to the product plan: ' + module.docsUrl
				);
			}
		}
	}

	@IsTest
	static void offersOnlyEveryEditionModulesWhileTheNonprofitModulesAreHidden() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = false;
			showNonprofit(false);

			Test.startTest();
			List<ModuleDetectionService.ModuleInfo> modules = ModuleDetectionService.getModules();
			Test.stopTest();

			List<String> names = new List<String>();
			for (ModuleDetectionService.ModuleInfo module : modules) {
				names.add(module.name);
			}
			assertListed(new List<String>{ 'Core' }, names, 'No nonprofit module is shown while they are hidden');
			Assert.isFalse(names.contains('Rollups'), 'Rollup Builder is a Core tool, not a module to list');
			Assert.isFalse(names.contains('Payments'), 'Nor is Payments');
		}
	}

	@IsTest
	static void listsAnInstalledModuleEvenWithoutGiving() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				new Setting_Definition__mdt(
					Setting_Key__c = 'Program_Setting__c',
					Settings_Object__c = 'Program_Settings__c',
					Section__c = 'Programs',
					Module__c = 'Programs',
					Data_Type__c = 'Text'
				)
			};
			ModuleDetectionService.givingPresentOverride = false;
			showNonprofit(false);

			Test.startTest();
			List<ModuleDetectionService.ModuleInfo> modules = ModuleDetectionService.getModules();
			Test.stopTest();

			Map<String, ModuleDetectionService.ModuleInfo> byName = new Map<String, ModuleDetectionService.ModuleInfo>();
			for (ModuleDetectionService.ModuleInfo module : modules) {
				byName.put(module.name, module);
			}
			Set<String> expected = standardExtras();
			expected.addAll(new Set<String>{ 'Core', 'Programs' });
			Assert.areEqual(
				expected,
				byName.keySet(),
				'Core, the announcing module, every-edition modules and any module whose probe object is here'
			);
			Assert.areEqual(expected.size(), modules.size(), 'Each module is listed once');
			Assert.isTrue(byName.containsKey('Programs'), 'An installed module is never hidden');
			Assert.isTrue(byName.get('Programs').present, 'And it is shown as here');
		}
	}

	@IsTest
	static void countsAModuleThatHasShippedConsoleRows() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				new Setting_Definition__mdt(
					Setting_Key__c = 'Shift_Reminder_Days__c',
					Settings_Object__c = 'Volunteer_Settings__c',
					Section__c = 'Volunteers',
					Module__c = 'Volunteers',
					Data_Type__c = 'Number'
				)
			};

			Test.startTest();
			List<ModuleDetectionService.ModuleInfo> modules = ModuleDetectionService.getModules();
			Test.stopTest();

			Boolean volunteersPresent = false;
			for (ModuleDetectionService.ModuleInfo module : modules) {
				if (module.name == 'Volunteers') {
					volunteersPresent = module.present;
				}
			}
			Assert.isTrue(volunteersPresent, 'A module announces itself by the settings console rows it ships');
		}
	}

	@IsTest
	static void offersEveryModuleWhileTheNonprofitModulesAreShown() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = false;
			showNonprofit(true);

			Test.startTest();
			List<ModuleDetectionService.ModuleInfo> modules = ModuleDetectionService.getModules();
			Test.stopTest();

			Assert.areEqual(
				nonprofitOffered(),
				modules.size(),
				'Any org that shows the nonprofit modules is offered every module, before Giving is here'
			);
			Assert.areEqual('Giving', modules[1].name, 'Giving follows Core');
			Assert.isFalse(modules[1].present, 'And Giving is still shown as not installed');
			Assert.isNull(modules[1].appUrl, 'A module that is not here has no app to open');
		}
	}

	@IsTest
	static void hidingTheNonprofitModulesKeepsTheModulesThatFitEveryOrg() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = false;
			showNonprofit(false);

			Test.startTest();
			List<ModuleDetectionService.ModuleInfo> modules = ModuleDetectionService.getModules();
			Boolean shown = ModuleDetectionService.showNonprofitModules();
			Test.stopTest();

			Assert.isFalse(shown, 'The saved choice is read');
			Assert.areEqual(
				1 + standardExtras().size(),
				modules.size(),
				'Core, every-edition modules, any module whose objects are here, and no other nonprofit module'
			);
		}
	}

	@IsTest
	static void givingInstalledWithTheNonprofitModulesHiddenShowsGivingAlone() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = true;
			showNonprofit(false);

			Test.startTest();
			List<String> names = new List<String>();
			for (ModuleDetectionService.ModuleInfo module : ModuleDetectionService.getModules()) {
				names.add(module.name);
			}
			Test.stopTest();

			assertListed(
				new List<String>{ 'Core', 'Giving' },
				names,
				'An installed module stays listed; the other nonprofit modules stay hidden'
			);
		}
	}

	@IsTest
	static void theNonprofitModulesShipShownAndTheChoiceIsReversible() {
		System.runAs(TestUsers.admin()) {
			Setting_Definition__mdt row = Setting_Definition__mdt.getInstance('Show_Nonprofit_Modules');
			showNonprofit(false);
			Boolean hidden = ModuleDetectionService.showNonprofitModules();

			Test.startTest();
			showNonprofit(true);
			Boolean shownAgain = ModuleDetectionService.showNonprofitModules();
			Test.stopTest();

			Assert.areEqual('true', row.Default_Value__c, 'Shown until an administrator hides them');
			Assert.isFalse(hidden, 'Unticked hides them');
			Assert.isTrue(shownAgain, 'And ticking it again shows them');
		}
	}

	@IsTest
	static void linksTheInstallerOnlyForAPublishedModuleThatIsNotHere() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = false;
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{
				catalogRow('Giving', 'Nonprofit', FakeIds.ofPrefix('04t', 1), 10),
				catalogRow('Volunteers', 'Nonprofit', 'not a version id', 20),
				catalogRow('Programs', 'Nonprofit', null, 30)
			};
			showNonprofit(true);

			Test.startTest();
			Map<String, ModuleDetectionService.ModuleInfo> byName = new Map<String, ModuleDetectionService.ModuleInfo>();
			for (ModuleDetectionService.ModuleInfo module : ModuleDetectionService.getModules()) {
				byName.put(module.name, module);
			}
			Test.stopTest();

			Assert.areEqual(
				'/packaging/installPackage.apexp?p0=04t000000000001AAA',
				byName.get('Giving').installUrl,
				'A published module that is not here links to Salesforce\'s installer'
			);
			Assert.isNull(byName.get('Volunteers').installUrl, 'Anything but a version Id is no link');
			Assert.isNull(byName.get('Programs').installUrl, 'An unpublished module has no link');
			Assert.isNull(byName.get('Core').installUrl, 'Core is here, so there is nothing to install');
		}
	}

	@IsTest
	static void anInstallVersionOnAnyRowOfAPackageLinksEveryAreaOfIt() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = false;
			BarnCRM_Module__mdt giving = catalogRow('Giving', 'Nonprofit', null, 10);
			BarnCRM_Module__mdt volunteers = catalogRow('Volunteers', 'Nonprofit', FakeIds.ofPrefix('04t', 2), 20);
			BarnCRM_Module__mdt programs = catalogRow('Programs', 'Nonprofit', null, 30);
			BarnCRM_Module__mdt events = catalogRow('Events', 'Nonprofit', null, 40);
			giving.Package_Folder__c = 'nonprofit';
			volunteers.Package_Folder__c = 'nonprofit';
			programs.Package_Folder__c = 'nonprofit';
			events.Package_Folder__c = 'events';
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{
				giving,
				volunteers,
				programs,
				events
			};
			showNonprofit(true);

			Test.startTest();
			Map<String, ModuleDetectionService.ModuleInfo> byName = byName();
			Test.stopTest();

			String expected = '/packaging/installPackage.apexp?p0=04t000000000002AAA';
			Assert.areEqual(expected, byName.get('Volunteers').installUrl, 'The row that holds the Id links');
			Assert.areEqual(
				expected,
				byName.get('Giving').installUrl,
				'A row of the same package with no Id shares it'
			);
			Assert.areEqual(expected, byName.get('Programs').installUrl, 'Every area of the package shares it');
			Assert.isNull(byName.get('Events').installUrl, 'Another package with no Id still has no link');
		}
	}

	@IsTest
	static void offersNoInstallerForAModuleThatIsHere() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = true;
			BarnCRM_Module__mdt row = catalogRow('Giving', 'Nonprofit', FakeIds.ofPrefix('04t', 1), 10);
			row.App_Name__c = 'Fundraising';
			// Fundraising ships in the Nonprofit package, whose README describes it.
			row.Package_Folder__c = 'nonprofit';
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{ row };
			String appId = FakeIds.ofPrefix('06m', 1);
			ModuleDetectionService.appIdsOverride = new Map<String, String>{ 'Fundraising' => appId };

			Test.startTest();
			ModuleDetectionService.ModuleInfo giving = byName().get('Giving');
			Test.stopTest();

			Assert.isTrue(giving.present, 'Giving is here');
			Assert.isNull(giving.installUrl, 'So no installer is offered');
			Assert.areEqual(
				'/lightning/app/' + appId,
				giving.appUrl,
				'An installed module links to its own app by Id, where its Settings tab lives'
			);
			Assert.isTrue(giving.docsUrl.endsWith('/nonprofit/README.md'), 'Its description is linked');
		}
	}

	@IsTest
	static void appLinkFallsBackToTheCustomAppFormWithNoNamespace() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = true;
			BarnCRM_Module__mdt row = catalogRow('Giving', 'Nonprofit', null, 10);
			row.App_Name__c = 'Fundraising';
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{ row };
			ModuleDetectionService.appIdsOverride = new Map<String, String>();
			NamespaceUtil.cachedPrefix = '';

			Test.startTest();
			ModuleDetectionService.ModuleInfo giving = byName().get('Giving');
			Test.stopTest();

			Assert.areEqual(
				'/lightning/app/c__Fundraising',
				giving.appUrl,
				'An app not found is addressed as an unmanaged custom app'
			);
		}
	}

	@IsTest
	static void appLinkFallsBackToTheNamespaceWhenThereIsOne() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = true;
			BarnCRM_Module__mdt row = catalogRow('Giving', 'Nonprofit', null, 10);
			row.App_Name__c = 'Fundraising';
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{ row };
			ModuleDetectionService.appIdsOverride = new Map<String, String>();
			NamespaceUtil.cachedPrefix = 'barn__';

			Test.startTest();
			ModuleDetectionService.ModuleInfo giving = byName().get('Giving');
			Test.stopTest();

			Assert.areEqual(
				'/lightning/app/barn__Fundraising',
				giving.appUrl,
				'An app not found is addressed by its namespace'
			);
		}
	}

	@IsTest
	static void appLinkUsesTheOrgsOwnAppMenuWhenNothingIsStubbed() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = true;
			BarnCRM_Module__mdt row = catalogRow('Giving', 'Nonprofit', null, 10);
			row.App_Name__c = 'NoSuchBarnCrmApp';
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{ row };
			NamespaceUtil.cachedPrefix = '';

			Test.startTest();
			ModuleDetectionService.ModuleInfo giving = byName().get('Giving');
			Test.stopTest();

			Assert.areEqual(
				'/lightning/app/c__NoSuchBarnCrmApp',
				giving.appUrl,
				'The real query finds nothing for an unknown app, so the name form is used'
			);
		}
	}

	@IsTest
	static void anInstalledModuleListsTheTabsToAddToTheBarnCrmApps() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = true;
			BarnCRM_Module__mdt here = catalogRow('Giving', 'Nonprofit', null, 10);
			here.Staff_Tabs__c = 'Gift__c; Commitment__c';
			here.Admin_Tabs__c = 'Pledge_Reminders;Donor_Levels:Donor Level Ladder';
			BarnCRM_Module__mdt notHere = catalogRow('Events', 'Standard;Nonprofit', null, 5);
			notHere.Staff_Tabs__c = 'Event__c';
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{ here, notHere };
			ModuleDetectionService.tabLabelsOverride = new Map<String, String>{ 'Gift__c' => 'Gifts' };

			Map<String, ModuleDetectionService.ModuleInfo> byName = new Map<String, ModuleDetectionService.ModuleInfo>();
			for (ModuleDetectionService.ModuleInfo info : ModuleDetectionService.getModules()) {
				byName.put(info.name, info);
			}

			ModuleDetectionService.ModuleInfo giving = byName.get('Giving');
			Assert.areEqual('Gifts, Commitment', giving.staffTabs, 'By label, else by name');
			Assert.areEqual(
				'Pledge Reminders, Donor Level Ladder',
				giving.adminTabs,
				'The admin tools too, by the label an entry carries'
			);
			Assert.isNull(byName.get('Events').staffTabs, 'A module not here lists nothing');
		}
	}

	@IsTest
	static void aTabTheOrgDoesNotHaveIsNamedWithoutError() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = true;
			BarnCRM_Module__mdt row = catalogRow('Giving', 'Nonprofit', null, 10);
			row.Admin_Tabs__c = 'No_Such_BarnCRM_Tab';
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{ row };

			Test.startTest();
			List<ModuleDetectionService.ModuleInfo> modules = ModuleDetectionService.getModules();
			Test.stopTest();

			Assert.areEqual(
				'No Such BarnCRM Tab',
				modules[modules.size() - 1].adminTabs,
				'A page tab has no object to label it, so its name stands in for the label'
			);
		}
	}

	@IsTest
	static void anAppThatIsNotInTheOrgYetFallsBackToTheNameFormWithoutError() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = true;
			BarnCRM_Module__mdt row = catalogRow('Giving', 'Nonprofit', null, 10);
			row.App_Name__c = 'BarnCRM_Volunteers';
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{ row };
			NamespaceUtil.cachedPrefix = '';

			ModuleDetectionService.ModuleInfo info = byName().get('Giving');

			Assert.areEqual(
				'/lightning/app/c__BarnCRM_Volunteers',
				info.appUrl,
				'Volunteers ships no app yet, so its link uses the name form'
			);
		}
	}

	@IsTest
	static void aModuleIsBetaWhenItsCatalogRowSaysSoAndCoreNever() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = false;
			BarnCRM_Module__mdt beta = catalogRow('Events', 'Standard;Nonprofit', null, 5);
			beta.Beta__c = true;
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{
				beta,
				catalogRow('Mailings', 'Standard;Nonprofit', null, 6)
			};
			showNonprofit(false);

			Test.startTest();
			Map<String, ModuleDetectionService.ModuleInfo> modules = byName();
			Test.stopTest();

			Assert.isFalse(modules.get('Core').beta, 'Core is not in beta');
			Assert.isTrue(modules.get('Events').beta, 'The catalog row marks it as beta');
			Assert.isFalse(modules.get('Mailings').beta, 'Clearing Beta removes the badge');
		}
	}

	@IsTest
	static void aModuleIsNonprofitOnlyWhenItsEditionsLeaveOutTheStandardEdition() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = false;
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{
				catalogRow('Giving', 'Nonprofit', null, 10),
				catalogRow('Events', 'Standard; Nonprofit', null, 5),
				catalogRow('Mailings', 'nonprofit', null, 6),
				catalogRow('Everywhere', 'Standard', null, 7)
			};
			showNonprofit(true);

			Test.startTest();
			Map<String, ModuleDetectionService.ModuleInfo> modules = byName();
			// A Standard-only module is not listed while the nonprofit modules are shown, so it is
			// checked on its row.
			Boolean standardOnly = ModuleDetectionService.isNonprofitOnly(
				catalogRow('Everywhere', 'Standard', null, 7)
			);
			Boolean blank = ModuleDetectionService.isNonprofitOnly(catalogRow('X', null, null, 1));
			Boolean missing = ModuleDetectionService.isNonprofitOnly(null);
			Test.stopTest();

			Assert.isFalse(modules.get('Core').nonprofitOnly, 'Core is offered by every edition');
			Assert.isTrue(modules.get('Giving').nonprofitOnly, 'Only the Nonprofit Edition');
			Assert.isTrue(modules.get('Mailings').nonprofitOnly, 'The edition value is not case sensitive');
			Assert.isFalse(modules.get('Events').nonprofitOnly, 'Both editions offer it');
			Assert.isFalse(modules.containsKey('Everywhere'), 'Not offered by the Nonprofit Edition');
			Assert.isFalse(standardOnly, 'The Standard Edition offers it');
			Assert.isFalse(blank, 'A row that names no edition is not nonprofit only');
			Assert.isFalse(missing, 'No row is not nonprofit only');
		}
	}

	@IsTest
	static void aModuleBothEditionsOfferNeedsOnlyACatalogRow() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = false;
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{
				catalogRow('Giving', 'Nonprofit', null, 10),
				catalogRow('Events', 'Standard; Nonprofit', null, 5)
			};
			showNonprofit(false);

			Test.startTest();
			List<String> names = new List<String>();
			for (ModuleDetectionService.ModuleInfo module : ModuleDetectionService.getModules()) {
				names.add(module.name);
			}
			Boolean eventsOffered = ModuleDetectionService.isOffered('Events');
			Boolean givingOffered = ModuleDetectionService.isOffered('Giving');
			Test.stopTest();

			Assert.areEqual(
				new List<String>{ 'Core', 'Events' },
				names,
				'The Standard Edition lists the module its row names, in Sort Order, and not Giving'
			);
			Assert.isTrue(eventsOffered, 'Offered to the Standard Edition');
			Assert.isFalse(givingOffered, 'Giving is for the Nonprofit Edition only');
		}
	}

	@IsTest
	static void shipsANonprofitOnlyRowForEveryKnownModule() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			Map<String, BarnCRM_Module__mdt> shipped = BarnCRM_Module__mdt.getAll();
			Test.stopTest();

			List<String> modules = new List<String>{ 'Giving', 'Volunteers', 'Programs', 'Funders' };
			for (String name : modules) {
				Assert.isTrue(shipped.containsKey(name), name + ' has a catalog row');
				Assert.areEqual('Nonprofit', shipped.get(name).Editions__c, name + ' is nonprofit only');
			}
			for (String coreTool : new List<String>{ 'Rollups', 'Payments' }) {
				BarnCRM_Module__mdt row = shipped.get(coreTool);
				Assert.areEqual('core', row.Package_Folder__c, coreTool + ' ships in Core');
				Assert.isFalse(
					ModuleDetectionService.offeredIn(row, ModuleDetectionService.EDITION_STANDARD) ||
					ModuleDetectionService.offeredIn(row, ModuleDetectionService.EDITION_NONPROFIT),
					coreTool + ' is a Core tool, never offered as a module'
				);
			}
			BarnCRM_Module__mdt rollups = shipped.get('Rollups');
			Assert.isNull(rollups.App_Name__c, 'No app of its own: its tool is in the admin apps');
			Assert.areEqual('Rollup_Builder', rollups.Admin_Tabs__c, 'The Rollup Builder tab');
			Assert.isNull(shipped.get('Giving').Requires__c, 'Giving needs no other module');
			BarnCRM_Module__mdt volunteers = shipped.get('Volunteers');
			Assert.isNull(volunteers.Requires__c, 'Nor does Volunteers');
			Assert.areEqual('BarnCRM_Volunteers', volunteers.App_Name__c, 'Its own app');
			Assert.areEqual(
				'Volunteer_Shift__c;Volunteer_Hours__c',
				volunteers.Staff_Tabs__c,
				'Its everyday tabs for the BarnCRM apps'
			);
			// A customer org can have its own object by a module object's name (its own Event__c or
			// Volunteer_Hours__c), so a module that ships settings rows naming itself is found by
			// those rows alone, never by an object name.
			List<String> announcingModules = new List<String>{
				'Events',
				'Volunteers',
				'Funders',
				'Programs',
				'Portal',
				'Forms',
				'LogicModels',
				'CorporateHub',
				'Scholarships',
				'Projects',
				'Migration'
			};
			for (String announcing : announcingModules) {
				Assert.isNull(
					shipped.get(announcing).Probe_Object__c,
					announcing + ' is found by its own settings rows, not by an object name'
				);
			}
		}
	}

	@IsTest
	static void saysWhichModulesToInstallFirst() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			ModuleDetectionService.givingPresentOverride = false;
			BarnCRM_Module__mdt base = catalogRow('Base', 'Standard;Nonprofit', null, 5);
			base.MasterLabel = 'BarnCRM Base';
			base.Probe_Object__c = 'No_Such_Object__c';
			BarnCRM_Module__mdt giving = catalogRow('Giving', 'Nonprofit', null, 10);
			giving.MasterLabel = 'BarnCRM Giving';
			giving.Requires__c = 'Base';
			BarnCRM_Module__mdt funders = catalogRow('Funders', 'Nonprofit', null, 40);
			funders.Requires__c = 'Base; Giving;Elsewhere';
			BarnCRM_Module__mdt programs = catalogRow('Programs', 'Nonprofit', null, 30);
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{ base, giving, funders, programs };
			showNonprofit(true);

			Test.startTest();
			Map<String, ModuleDetectionService.ModuleInfo> before = byName();
			// Core's own object stands in for the base module's, so it counts as installed.
			base.Probe_Object__c = 'Error_Log__c';
			Map<String, ModuleDetectionService.ModuleInfo> after = byName();
			Test.stopTest();

			Assert.areEqual('BarnCRM Base', before.get('Giving').installFirst, 'Giving says to install the base first');
			Assert.areEqual(
				'BarnCRM Base, BarnCRM Giving, Elsewhere',
				before.get('Funders').installFirst,
				'Every missing module, in install order, by name shown'
			);
			Assert.isNull(before.get('Programs').installFirst, 'A module needing none says none');
			Assert.isNull(after.get('Giving').installFirst, 'Once the base is installed Giving needs nothing first');
			Assert.areEqual(
				'BarnCRM Giving, Elsewhere',
				after.get('Funders').installFirst,
				'Only what is still missing'
			);
			Assert.isNull(after.get('Base').installFirst, 'An installed module needs nothing');
		}
	}

	private static Map<String, ModuleDetectionService.ModuleInfo> byName() {
		Map<String, ModuleDetectionService.ModuleInfo> modules = new Map<String, ModuleDetectionService.ModuleInfo>();
		for (ModuleDetectionService.ModuleInfo module : ModuleDetectionService.getModules()) {
			modules.put(module.name, module);
		}
		return modules;
	}

	private static BarnCRM_Module__mdt catalogRow(String name, String editions, String versionId, Integer sortOrder) {
		return new BarnCRM_Module__mdt(
			DeveloperName = name,
			Editions__c = editions,
			Package_Folder__c = name.toLowerCase(),
			Install_Version_Id__c = versionId,
			Sort_Order__c = sortOrder
		);
	}

	/**
	 * The modules other than Core's own tools and Giving whose probe object is in this org.
	 * Detection lists an installed module in any edition, so a test that expects a short list
	 * adds these to it and holds whether or not such a package is installed beside Core.
	 */
	private static Set<String> installedModules() {
		Set<String> names = new Set<String>();
		for (BarnCRM_Module__mdt row : BarnCRM_Module__mdt.getAll().values()) {
			if (
				row.Package_Folder__c != 'core' &&
				row.DeveloperName != 'Giving' &&
				String.isNotBlank(row.Probe_Object__c) &&
				ModuleDetectionService.resolveObject(row.Probe_Object__c.trim()) != null
			) {
				names.add(row.DeveloperName);
			}
		}
		return names;
	}

	/**
	 * Besides Core and Giving, what the Standard Edition lists: every module installed here
	 * and every module the catalog offers in both editions (Forms, Events and the like),
	 * read from the catalog so a new every-edition module needs no test change.
	 */
	private static Set<String> standardExtras() {
		Set<String> names = installedModules();
		for (BarnCRM_Module__mdt row : BarnCRM_Module__mdt.getAll().values()) {
			if (
				row.DeveloperName != 'Giving' &&
				ModuleDetectionService.offeredIn(row, ModuleDetectionService.EDITION_STANDARD)
			) {
				names.add(row.DeveloperName);
			}
		}
		return names;
	}

	/** Core and every catalog module the Nonprofit Edition offers, counted from the catalog. */
	private static Integer nonprofitOffered() {
		Integer count = 1;
		for (BarnCRM_Module__mdt row : BarnCRM_Module__mdt.getAll().values()) {
			if (ModuleDetectionService.offeredIn(row, ModuleDetectionService.EDITION_NONPROFIT)) {
				count++;
			}
		}
		return count;
	}

	/** The expected modules first, then exactly the other ones the Standard Edition lists. */
	private static void assertListed(List<String> expected, List<String> actual, String message) {
		Assert.areEqual(expected.size() + standardExtras().size(), actual.size(), message);
		for (Integer i = 0; i < expected.size(); i++) {
			Assert.areEqual(expected[i], actual[i], message);
		}
		Set<String> rest = new Set<String>(actual);
		rest.removeAll(new Set<String>(expected));
		Assert.areEqual(standardExtras(), rest, message);
	}

	private static void showNonprofit(Boolean show) {
		SettingsService.setForTest(ModuleDetectionService.KEY_SHOW_NONPROFIT_MODULES, show);
	}

	@IsTest
	static void answersHonestlyOnACoreOnlyOrg() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			Boolean givingPresent = ModuleDetectionService.isGivingPresent();
			Boolean givingListed = false;
			for (ModuleDetectionService.ModuleInfo module : ModuleDetectionService.getModules()) {
				if (module.name == 'Giving') {
					givingListed = module.present;
				}
			}
			Test.stopTest();

			Assert.areEqual(givingPresent, givingListed, 'The module list and the Giving check give the same answer');
		}
	}

	@IsTest
	static void anotherPackagesFundAndAppealDoNotLookLikeGiving() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			NamespaceUtil.cachedPrefix = '';
			String otherPrefix = 'other__';
			NamespaceUtil.describeOverride = new Map<String, Schema.SObjectType>{
				otherPrefix + 'fund__c' => Account.SObjectType,
				otherPrefix + 'appeal__c' => Contact.SObjectType
			};

			Test.startTest();
			Boolean foreignLooksLikeGiving = ModuleDetectionService.isGivingPresent();
			String foreignFund = ModuleDetectionService.resolveObject('Fund__c');
			NamespaceUtil.describeOverride.put('fund__c', Account.SObjectType);
			NamespaceUtil.describeOverride.put('appeal__c', Contact.SObjectType);
			Boolean ownLooksLikeGiving = ModuleDetectionService.isGivingPresent();
			Test.stopTest();

			Assert.isFalse(foreignLooksLikeGiving, 'Objects of the same name in another namespace are not Giving');
			Assert.isNull(foreignFund, 'Another package\'s Fund__c does not resolve');
			Assert.isTrue(ownLooksLikeGiving, 'The package\'s own objects are found');
			Assert.areEqual(
				'Account',
				ModuleDetectionService.resolveObject('Fund__c'),
				'The real API name of the matching object comes back'
			);
		}
	}

	@IsTest
	static void anObjectIsFoundByItsUnprefixedNameInAnyCase() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			String found = ModuleDetectionService.resolveObject('error_log__c');
			String again = ModuleDetectionService.resolveObject('Error_Log__c');
			String missing = ModuleDetectionService.resolveObject('No_Such_Object__c');
			Test.stopTest();

			Assert.areEqual(
				Error_Log__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getName(),
				found,
				'The real API name comes back, prefix and all once a namespace exists'
			);
			Assert.areEqual(found, again, 'The second ask, from the cache, gives the same answer');
			Assert.isNull(missing, 'An object this org lacks resolves to nothing');
		}
	}

	@IsTest
	static void aSwitchThatServesSomeModulesAsksOnlyForModules() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>{
				new Setting_Definition__mdt(
					Setting_Key__c = 'Event_Setting__c',
					Settings_Object__c = 'Event_Settings__c',
					Section__c = 'Events',
					Module__c = 'Events',
					Data_Type__c = 'Text'
				),
				new Setting_Definition__mdt(
					Setting_Key__c = 'Payments_Mode__c',
					Settings_Object__c = 'Payments_Settings__c',
					Section__c = 'Payments',
					Module__c = 'Payments',
					Data_Type__c = 'Text'
				)
			};

			Test.startTest();
			Boolean withEvents = ModuleDetectionService.anyModulePresent(new List<String>{ 'NoSuchModule', 'Events' });
			Boolean withoutAny = ModuleDetectionService.anyModulePresent(new List<String>{ 'NoSuchModule' });
			Boolean coreTool = ModuleDetectionService.anyModulePresent(new List<String>{ 'Payments' });
			Boolean none = ModuleDetectionService.anyModulePresent(new List<String>());
			Test.stopTest();

			Assert.isTrue(withEvents, 'Events announced itself with its settings rows');
			Assert.isFalse(
				withoutAny,
				'A module the catalog does not know and that never announced itself is not here'
			);
			Assert.isFalse(coreTool, 'A Core tool never counts as a module that is here');
			Assert.isFalse(none, 'No module named, none here');
		}
	}
}
