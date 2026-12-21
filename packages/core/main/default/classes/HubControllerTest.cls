/**
 * Maria lands on the Hub home page and is told what to do next. David, without the
 * Manage BarnCRM Settings permission, sees the same page and cannot change anything.
 * Finishing a step belongs to Getting Started's own controller.
 */
@IsTest(testFor='ApexClass:HubController, ApexClass:HealthCheckResult')
private class HubControllerTest {
	@TestSetup
	static void grantPermission() {
		System.runAs(TestUsers.admin()) {
			SettingsTestPermissions.grantTo('C03_Hub_Home_Test', UserInfo.getUserId());
		}
	}

	private static User buildDavid() {
		return SettingsTestPermissions.buildStandardUser('David', 'Okonkwo', 'davidh');
	}

	/**
	 * New household: a staff member whose access comes only from BarnCRM Staff is offered the
	 * button and gets an empty household, named with the placeholder, of the Household record
	 * type, created in system mode.
	 */
	@IsTest
	static void newHouseholdCreatesAnEmptyHouseholdForStaff() {
		System.runAs(TestUsers.admin()) {
			User staff = TestUsers.minimumAccessUserWith('Hubstaff', new List<String>{ 'BarnCRM_Staff' });
			Boolean offered;
			Id householdId;

			Test.startTest();
			System.runAs(staff) {
				offered = HubController.getHomeModel().canCreateHousehold;
				householdId = HubController.createHousehold();
			}
			Test.stopTest();

			Assert.isTrue(offered, 'The button is offered');
			Account household = [
				SELECT Name, RecordTypeId, Member_Count__c
				FROM Account
				WHERE Id = :householdId
				WITH SYSTEM_MODE
			];
			Assert.areEqual(HouseholdService.householdRecordTypeId(), household.RecordTypeId, 'A household');
			Assert.areEqual(Label.Core_Households_NamePlaceholder, household.Name, 'Placeholder');
			Assert.areEqual(0, household.Member_Count__c, 'Nobody in it yet');
		}
	}

	/** Someone who cannot create accounts is not offered the button and is refused plainly. */
	@IsTest
	static void newHouseholdIsRefusedToSomeoneWhoCannotCreateAccounts() {
		System.runAs(TestUsers.admin()) {
			User reader = TestUsers.peopleReaderWith('Hubreader', new List<String>());
			Integer before = [SELECT COUNT() FROM Account WITH SYSTEM_MODE];
			Boolean offered;
			String message;

			Test.startTest();
			System.runAs(reader) {
				offered = HubController.getHomeModel().canCreateHousehold;
				try {
					HubController.createHousehold();
				} catch (AuraHandledException refused) {
					message = refused.getMessage();
				}
			}
			Test.stopTest();

			Assert.isFalse(offered, 'No button');
			Assert.areEqual(BarnHelp.text('Core', 'Core_Households_ErrorCreateNoAccess'), message, 'Refused');
			Assert.areEqual(before, [SELECT COUNT() FROM Account WITH SYSTEM_MODE], 'Nothing was created');
		}
	}

	@IsTest
	static void tellsMariaWhatToDoNext() {
		System.runAs(TestUsers.admin()) {
			SetupAssistantTestExtension.useNone();

			Test.startTest();
			HubController.HomeModel model = HubController.getHomeModel();
			Test.stopTest();

			Assert.areEqual(5, model.stepsTotal, 'On Core alone the checklist has five steps');
			Assert.isNotNull(model.stepsCompleted, 'The page says how many are done');
			Assert.isFalse(model.automationPaused, 'Nothing is paused on a fresh org');
			Assert.areEqual(0, model.newErrorCount, 'A fresh org has nothing to review');
			Assert.isFalse(model.newErrorCountCapped, 'Zero is an exact count');
		}
	}

	@IsTest
	static void aFloodedErrorLogShowsTheCapAndSaysThereAreMore() {
		System.runAs(TestUsers.admin()) {
			SetupAssistantTestExtension.useNone();
			List<Error_Log__c> errors = new List<Error_Log__c>();
			for (Integer i = 0; i < 3; i++) {
				errors.add(
					new Error_Log__c(
						Timestamp__c = System.now(),
						Context__c = 'Hub test',
						Message__c = 'Something went wrong.',
						Severity__c = 'Error',
						Status__c = 'New'
					)
				);
			}
			insert errors;
			HubController.errorCountCap = 2;
			User maria = HealthCheckTestHelper.mariaWithManageSettings();

			System.runAs(maria) {
				HubController.HomeModel model = HubController.getHomeModel();
				Assert.areEqual(2, model.newErrorCount, 'The tile shows the cap');
				Assert.isTrue(model.newErrorCountCapped, 'and says there are more than that');
				Assert.areEqual(
					0,
					model.installProblemCount,
					'Errors from elsewhere are not install problems, and the count arrives in the same model'
				);
			}

		}
	}

	@IsTest
	static void letsDavidReadTheHomePageWithoutChangingAnything() {
		System.runAs(TestUsers.admin()) {
			SetupAssistantTestExtension.useNone();
			User david = buildDavid();
			System.runAs(TestUsers.setupRunner()) {
				insert as system david;
			}

			Test.startTest();
			System.runAs(david) {
				HubController.HomeModel model = HubController.getHomeModel();
				Assert.isFalse(model.canEdit, 'David may not change anything');
				Assert.areEqual(
					0,
					model.stepsTotal,
					'The checklist is hidden from David, so its steps are not worked out for him'
				);
				Assert.areEqual(0, model.newErrorCount, 'Nor is the administrator error count');
				Assert.isNull(model.installProblemCount, 'Nor the install problem count');
				Assert.isFalse(model.rollupsStale, 'The admin tiles read as quiet, not broken');
				Assert.isFalse(model.seasonalAddressStale, 'Both of them');
				Assert.isNotNull(model.recurringSources, 'What staff do see still arrives');
			}
			Test.stopTest();
		}
	}

	/**
	 * Home (people-giving-7): New Person for someone who can create contacts, and
	 * Quick Links from the catalog rows of the modules that are here, nothing for one that
	 * is not.
	 */
	@IsTest
	static void offersNewPersonAndQuickLinksOnlyFromModulesThatAreHere() {
		System.runAs(TestUsers.admin()) {
			SetupAssistantTestExtension.useNone();
			HubController.visibleTabsOverride = new Set<String>{ 'Some_Tab' };
			ModuleDetectionService.catalogOverride = new List<BarnCRM_Module__mdt>{
				// Core's own object stands in for a module's probe object, so the row is here.
				new BarnCRM_Module__mdt(
					DeveloperName = 'Here',
					Probe_Object__c = 'Data_Job__c',
					Quick_Links__c = 'Some_Tab:Do It:One line.;Data_Job__c.new:Start One;' +
						'Hidden_Tab:Not Theirs:A tab this person cannot see.'
				),
				new BarnCRM_Module__mdt(
					DeveloperName = 'Absent',
					Probe_Object__c = 'No_Such_Object__c',
					Quick_Links__c = 'Other_Tab:Never Shown:No.'
				)
			};
			Test.startTest();
			HubController.HomeModel model = HubController.getHomeModel();
			Test.stopTest();

			Assert.isTrue(model.canCreatePerson, 'The admin can create people');
			Assert.areEqual(2, model.quickLinks.size(), 'Only the module that is here: ' + model.quickLinks);
			Assert.areEqual('Some_Tab', model.quickLinks[0].tab, 'A tab link keeps its name');
			Assert.areEqual('Do It', model.quickLinks[0].label, 'With its label');
			Assert.areEqual('One line.', model.quickLinks[0].line, 'And its line');
			Assert.areEqual(
				Schema.SObjectType.Data_Job__c.getName(),
				model.quickLinks[1].objectApiName,
				'A .new link opens the qualified object'
			);
			Assert.isNull(model.quickLinks[1].line, 'A line is optional');
		}
	}

	/**
	 * The words of a shipped quick link live in Core's BarnHelp catalog; the model carries the
	 * key and the home page's tile reads it in the browser, so the call parses no catalog.
	 */
	@IsTest
	static void aQuickLinkLineIsCarriedAsItsBarnHelpKey() {
		System.runAs(TestUsers.admin()) {
			HubController.visibleTabsOverride = new Set<String>{ 'Some_Tab' };
			HubController.QuickLink link = HubController.quickLink(
				'Some_Tab:Enter a Gift:Core_HubHome_QuickLinkEnterGiftLine'
			);

			Assert.areEqual('Core_HubHome_QuickLinkEnterGiftLine', link.line, 'The tile gets the key');
			Assert.areEqual(
				'Record a gift in a few keystrokes.',
				BarnHelp.text('Core', 'Core_HubHome_QuickLinkEnterGiftLine'),
				'Which names these words'
			);
			Assert.isTrue(
				String.isNotBlank(BarnHelp.text('Core', 'Core_HubHome_QuickLinkLogHoursLine')) &&
					String.isNotBlank(BarnHelp.text('Core', 'Core_HubHome_QuickLinkEnrollLine')) &&
					String.isNotBlank(BarnHelp.text('Core', 'Core_HubHome_QuickLinkLogServiceLine')),
				'The other keys have words too'
			);

			Integer shipped = 0;
			for (BarnCRM_Module__mdt row : BarnCRM_Module__mdt.getAll().values()) {
				String quickLinks = row.Quick_Links__c == null ? '' : row.Quick_Links__c;
				for (String entry : quickLinks.split(';')) {
					List<String> parts = entry.split(':', 3);
					if (parts.size() > 2) {
						shipped++;
						String key = parts[2].trim();
						Assert.isTrue(
							key.startsWith('Core_HubHome_QuickLink'),
							'Every shipped line is a BarnHelp key, never words: ' + entry
						);
						HubController.QuickLink shown = HubController.quickLink('Some_Tab:Title:' + key);
						Assert.areEqual(key, shown.line, 'And the model carries it as it is: ' + key);
					}
				}
			}
			Assert.isTrue(shipped > 0, 'The shipped catalog has quick links with lines');
		}
	}

	@IsTest
	static void aBlankOrUncreatableEntryIsNoLink() {
		System.runAs(TestUsers.admin()) {
			Assert.isNull(HubController.quickLink(''), 'Blank');
			Assert.isNull(HubController.quickLink('Only_A_Target'), 'No label');
			Assert.isNull(HubController.quickLink('No_Such_Object__c.new:New'), 'No such object');
			Assert.isNull(HubController.quickLink('No_Such_Tab_Anywhere:Open'), 'A tab the person cannot see');
		}
	}

	@IsTest
	static void listsTheFilesThatArriveRegularly() {
		System.runAs(TestUsers.admin()) {
			TestDataFactory.defaultSettings();
			Import_Template__c template = ImportTestDataFactory.template(
				ImportTestDataFactory.donorMapping(),
				ImportTemplateService.RULE_EMAIL
			);
			ImportTemplateService.saveRecurring(template.Id, true, 'Monthly processor export');

			Test.startTest();
			HubController.HomeModel model = HubController.getHomeModel();
			Test.stopTest();

			Assert.areEqual(1, model.recurringSources.size(), 'The recurring source is listed.');
			Assert.areEqual(
				'Monthly processor export',
				model.recurringSources[0].sourceName,
				'By the name Maria gave it.'
			);
			Assert.isNull(model.recurringSources[0].lastImportDate, 'Never imported yet.');
		}
	}

	@IsTest
	static void showsTheLastSeasonalSwapAndTheRollupFreshness() {
		System.runAs(TestUsers.admin()) {
			TestDataFactory.defaultSettings();
			Datetime finished = Datetime.now().addHours(-2);
			SeasonalAddressWriter.recordRun(finished, '3 moved in, 1 moved back, 0 failed.');
			RollupEngineExtensions.extensionOverride = new StubEngine();

			Test.startTest();
			HubController.HomeModel model = HubController.getHomeModel();
			Test.stopTest();

			Assert.areEqual(finished, model.seasonalAddressLastRun, 'When the swap last ran');
			Assert.areEqual(
				'3 moved in, 1 moved back, 0 failed.',
				model.seasonalAddressLastRunSummary,
				'and what it did'
			);
			Assert.areEqual(
				SeasonalAddressScheduler.isScheduled(),
				model.seasonalAddressScheduled,
				'Whether the nightly swap is scheduled'
			);
			Assert.areEqual(
				SeasonalAddressScheduler.isEnabled(),
				model.seasonalAddressEnabled,
				'Whether seasonal addresses are on'
			);
			Assert.isFalse(model.seasonalAddressStale, 'A run two hours ago is not stale');
			Assert.isTrue(model.rollupsInstalled, 'The Rollup Builder module answers');
			Assert.areEqual(STUB_LAST_CALCULATED, model.rollupsLastCalculated, 'When the rollups last completed');
			Assert.isTrue(model.rollupsStale, 'and whether that is too long ago');
		}
	}

	@IsTest
	static void withoutTheRollupBuilderModuleThereIsNoRollupTile() {
		System.runAs(TestUsers.admin()) {
			SetupAssistantTestExtension.useNone();
			RollupEngineExtensions.noneForTest = true;

			Test.startTest();
			HubController.HomeModel model = HubController.getHomeModel();
			Test.stopTest();

			Assert.isFalse(model.rollupsInstalled, 'No module, no tile');
			Assert.isNull(model.rollupsLastCalculated, 'and nothing to show');
			Assert.isFalse(model.rollupsStale, 'and no false alarm');
		}
	}

	private static final Datetime STUB_LAST_CALCULATED = Datetime.newInstanceGmt(2026, 10, 1, 2, 0, 0);

	/** Stands in for the Rollup Builder module's engine, which Core cannot name. */
	private class StubEngine implements RollupEngineExtension {
		public void afterModuleTurnedOn(String moduleName) {
		}
		public void afterSettingsSaved(String settingsObject, Set<String> changedKeys) {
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
			return STUB_LAST_CALCULATED;
		}
		public Boolean isStale() {
			return true;
		}
		public Map<String, Set<String>> targetFieldsByObject() {
			return new Map<String, Set<String>>();
		}
	}

	@IsTest
	static void aTileThatCannotAnswerIsLostNotThePage() {
		System.runAs(TestUsers.admin()) {
			SetupAssistantTestExtension.useNone();
			TestDataFactory.defaultSettings();
			SeasonalAddressWriter.recordRun(Datetime.now(), 'Nothing to swap.');
			HubController.failingPartsForTest = new Set<String>{
				HubController.PART_ROLLUPS,
				HubController.PART_SEASONAL
			};

			Test.startTest();
			HubController.HomeModel model = HubController.getHomeModel();
			Test.stopTest();

			Assert.isNotNull(model, 'The page still loads');
			Assert.areEqual(5, model.stepsTotal, 'with its checklist');
			Assert.isNull(model.rollupsLastCalculated, 'The rollup tile has nothing to show');
			Assert.isFalse(model.rollupsStale, 'and raises no false alarm');
			Assert.isNull(model.seasonalAddressLastRun, 'Nor does the seasonal tile');
			Assert.isFalse(model.seasonalAddressEnabled, 'It does not claim the swap is on');
			Assert.isFalse(model.seasonalAddressScheduled, 'It does not claim a schedule');
			Assert.isFalse(model.seasonalAddressStale, 'or a missed run');
		}
	}

	/** The Needs Attention card's report link: the packaged report, or null when it cannot be seen. */
	@IsTest
	static void findsTheErrorReportWithoutFailing() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			Id reportId = HubController.getErrorReportId();
			Test.stopTest();

			// A test sees reports only with all org data, so either answer is allowed here; what
			// matters is that the link never fails the page.
			Assert.isTrue(
				reportId == null || reportId.getSObjectType() == Report.SObjectType,
				'A report Id or nothing'
			);
		}
	}

	/** The Org Checkup tile: the stored last run and the Org Checkup tab. */
	@IsTest
	static void showsTheLastHealthCheckWithTheOrgCheckupTab() {
		System.runAs(TestUsers.admin()) {
			SetupAssistantTestExtension.useNone();
			Datetime ranAt = Datetime.now().addHours(-2);
			SettingsState.put(
				new Map<String, Object>{ 'Health_Check_Last_Run__c' => ranAt, 'Health_Check_Last_Result__c' => '1,2,3' }
			);

			Test.startTest();
			HubController.HomeModel installed = HubController.getHomeModel();
			Test.stopTest();

			Assert.areEqual(NamespaceUtil.qualify('Org_Checkup'), installed.healthCheckTab, 'The Org Checkup tab');
			Assert.areEqual(ranAt, installed.healthCheckRanAt, 'When it last ran');
			Assert.areEqual(1, installed.healthCheckErrors, 'And its counts');
			Assert.areEqual(2, installed.healthCheckWarnings);
			Assert.areEqual(3, installed.healthCheckInfos);
		}
	}

	/** A stored result nobody can read reads as never run; the next run writes it again. */
	@IsTest
	static void readsAnUnreadableHealthCheckResultAsNeverRun() {
		System.runAs(TestUsers.admin()) {
			Assert.areEqual('4,0,1', HealthCheckResult.text(4, 0, 1));
			for (String stored : new List<String>{ '1,2', 'a,b,c', null }) {
				SettingsState.put(
					new Map<String, Object>{
						'Health_Check_Last_Run__c' => Datetime.now(),
						'Health_Check_Last_Result__c' => stored
					}
				);
				HealthCheckResult.Counts counts = HealthCheckResult.read();
				// An assertion refuses a null message even when it passes, so the stored value is quoted.
				Assert.isNull(counts.ranAt, 'Stored: ' + stored);
				Assert.isNull(counts.errors, 'Stored: ' + stored);
			}
		}
	}
}
