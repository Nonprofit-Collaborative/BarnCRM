/**
 * Maria works through the guided assistant: she confirms how BarnCRM fits her
 * Nonprofit Cloud org, records her organization's name, answers the step a module adds,
 * skips a step, and starts again when she wants to.
 *
 * Each test says which modules it runs with (`SetupAssistantTestExtension`), because Core is
 * tested both on its own and with Giving beside it.
 *
 * The permission the assistant checks is granted in setup, so the saving tests assert the
 * saving path itself, and David's refusal is asserted once, under `System.runAs`.
 */
@IsTest(testFor='ApexClass:SetupAssistantController')
private class SetupAssistantControllerTest {
	@TestSetup
	static void grantPermission() {
		TestUsers.setupRunner();
		System.runAs(TestUsers.admin()) {
			SettingsTestPermissions.grantTo('C12_Setup_Assistant_Test', UserInfo.getUserId());
		}
	}

	private static User buildDavid() {
		return SettingsTestPermissions.buildStandardUser('David', 'Okonkwo', 'davids');
	}

	@IsTest
	static void theCoexistenceStepNamesAnotherRollupTool() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			SetupAssistantTestExtension.useNone();
			ModuleDetectionService.givingPresentOverride = false;
			OtherRollupTools.overrideForTest(new Set<String>{ OtherRollupTools.ROLLUP_HELPER_NAMESPACE });

			SetupAssistantController.SetupState state = SetupAssistantController.getState();

			Assert.areEqual(
				new List<String>{ BarnHelp.text('Core', 'Core_OtherRollupTools_RollupHelper') },
				state.coexistence.otherRollupTools,
				'Step two says Rollup Helper is a separate tool'
			);
		}
	}

	@IsTest
	static void opensWithEveryPanelItNeeds() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			SetupAssistantTestExtension.useNone();
			ModuleDetectionService.givingPresentOverride = false;

			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.getState();
			Test.stopTest();

			Assert.areEqual(8, state.stepsTotal, 'Core alone has eight setup steps');
			Assert.areEqual(8, state.steps.size(), 'Every step is sent to the page at once');
			Assert.isNotNull(state.suite, 'Step one needs the suite and where Giving is');
			Assert.isNotNull(state.coexistence, 'Step two needs what detection found');
			Assert.areEqual(
				7,
				stepByKey(state.steps, 'identity').fields.size(),
				'The organization step carries the legal name and the six address parts'
			);
			// Besides Core and Rollup Builder: every module both editions offer, installed or not,
			// and any other module whose probe object is here (no settings rows are stubbed).
			Integer extras = 0;
			for (BarnCRM_Module__mdt row : BarnCRM_Module__mdt.getAll().values()) {
				if (
					row.DeveloperName != 'Rollups' &&
					row.DeveloperName != 'Giving' &&
					(ModuleDetectionService.offeredIn(row, ModuleDetectionService.SUITE_STANDARD) ||
					(String.isNotBlank(row.Probe_Object__c) &&
					ModuleDetectionService.resolveObject(row.Probe_Object__c.trim()) != null))
				) {
					extras++;
				}
			}
			Assert.areEqual(
				2 + extras,
				state.modules.size(),
				'Before an edition is chosen, Core, Rollup Builder and the every-edition modules are listed, plus any module installed here, no other nonprofit module'
			);
			Assert.isNotNull(state.roles, 'The access step needs the roles it can give out');
			Assert.isFalse(state.isComplete, 'A fresh org has not finished setup');
		}
	}

	@IsTest
	static void saysWhetherTheSampleDataPackageIsInstalled() {
		System.runAs(TestUsers.admin()) {
			ModuleDetectionService.installedOverride.put(ModuleDetectionService.MODULE_SAMPLE_DATA, false);
			Assert.isFalse(SetupAssistantController.getState().sampleDataAvailable, 'Not installed');
			ModuleDetectionService.installedOverride.put(ModuleDetectionService.MODULE_SAMPLE_DATA, true);
			Assert.isTrue(SetupAssistantController.getState().sampleDataAvailable, 'Installed');
		}
	}

	@IsTest
	static void personAccountsAloneAreOfferedStandaloneOnly() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
			shape.hasPersonAccounts = true;
			SetupAssistantService.stubbedShape = shape;

			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.getState();
			Test.stopTest();

			Assert.areEqual(
				SetupAssistantService.SHAPE_PERSON_ACCOUNTS,
				state.coexistence.detectedShape,
				'An org with Person Accounts is recognised by its shape'
			);
			Assert.areEqual(
				SetupAssistantService.MODE_STANDALONE,
				state.coexistence.recommendedMode,
				'With no other product detected the recommendation names none'
			);
			Assert.areEqual(
				new List<String>{ SetupAssistantService.MODE_STANDALONE },
				state.coexistence.modes,
				'And no product mode is offered: neither NPSP nor Nonprofit Cloud is in this org'
			);
		}
	}

	@IsTest
	static void nonprofitCloudIsOfferedWhereItsObjectsAreFound() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
			shape.hasPersonAccounts = true;
			shape.hasIndustriesNonprofit = true;
			SetupAssistantService.stubbedShape = shape;

			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.getState();
			Test.stopTest();

			Assert.areEqual(
				SetupAssistantService.MODE_NONPROFIT_CLOUD,
				state.coexistence.recommendedMode,
				'Nonprofit Cloud objects mean Nonprofit Cloud coexistence'
			);
			Assert.areEqual(
				new List<String>{ SetupAssistantService.MODE_STANDALONE, SetupAssistantService.MODE_NONPROFIT_CLOUD },
				state.coexistence.modes,
				'Standalone and the detected product, and not NPSP, which is not here'
			);
		}
	}

	@IsTest
	static void recommendsNpspCoexistenceWhenNpspIsInstalled() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
			shape.hasNpsp = true;
			SetupAssistantService.stubbedShape = shape;

			Test.startTest();
			String recommended = SetupAssistantService.recommendedMode();
			Test.stopTest();

			Assert.areEqual(
				SetupAssistantService.MODE_NPSP,
				recommended,
				'An org with NPSP keeps the households it already has'
			);
		}
	}

	@IsTest
	static void confirmsTheCoexistenceModeAndMarksStepOneDone() {
		System.runAs(TestUsers.admin()) {
			// The shipped Setting Definition rows, not an empty stub: the coexistence mode is an
			// ordinary setting, and a save of a key with no row is refused.
			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.applyCoexistence(
				SetupAssistantService.MODE_STANDALONE
			);
			Test.stopTest();

			Assert.isTrue(
				stepByKey(state.steps, 'coexistence').completed,
				'Confirming the mode is what finishes step one'
			);
			Assert.isNotNull(state.elapsedMinutes, 'The clock starts at the first change Maria makes');
		}
	}

	@IsTest
	static void savesTheNonprofitEditionAndFinishesStepOne() {
		System.runAs(TestUsers.admin()) {
			// The shipped Setting Definition rows: the suite is an ordinary setting.
			SetupAssistantTestExtension.useNone();
			ModuleDetectionService.givingPresentOverride = false;

			Test.startTest();
			SetupAssistantService.ensureStarted();
			SettingsService.saveValues(new Map<String, Object>{ 'Suite__c' => ModuleDetectionService.SUITE_NONPROFIT });
			SetupAssistantController.SetupState state = SetupAssistantController.getState();
			Test.stopTest();

			Assert.isTrue(stepByKey(state.steps, 'suite').completed, 'Saving the edition is what finishes step one');
			Assert.areEqual(
				ModuleDetectionService.SUITE_NONPROFIT,
				state.suite.currentSuite,
				'The page is told what was saved'
			);
			Assert.isFalse(state.suite.giving.present, 'Giving is not installed by choosing it');
			Assert.isTrue(
				state.suite.giving.docsUrl.endsWith('/nonprofit/README.md'),
				'The step can say where to read about Giving'
			);
			Integer offered = 1;
			for (BarnCRM_Module__mdt row : BarnCRM_Module__mdt.getAll().values()) {
				if (ModuleDetectionService.offeredIn(row, ModuleDetectionService.SUITE_NONPROFIT)) {
					offered++;
				}
			}
			Assert.areEqual(
				offered,
				state.modules.size(),
				'The modules step now offers Core and every module in the catalog'
			);
			Assert.areEqual(8, state.stepsTotal, 'No Giving step appears until Giving is installed');
		}
	}

	@IsTest
	static void preselectsTheNonprofitEditionOnlyWhereSomethingSaysSo() {
		System.runAs(TestUsers.admin()) {
			SetupAssistantTestExtension.useNone();
			SetupAssistantService.stubbedShape = new OrgShapeDetector.OrgShape();
			ModuleDetectionService.givingPresentOverride = false;

			Test.startTest();
			String onAFreshOrg = SetupAssistantController.getState().suite.recommendedSuite;
			ModuleDetectionService.givingPresentOverride = true;
			String withGiving = SetupAssistantController.getState().suite.recommendedSuite;
			ModuleDetectionService.givingPresentOverride = false;
			OrgShapeDetector.OrgShape npsp = new OrgShapeDetector.OrgShape();
			npsp.hasNpsp = true;
			SetupAssistantService.stubbedShape = npsp;
			String withNpsp = SetupAssistantController.getState().suite.recommendedSuite;
			Test.stopTest();

			Assert.isNull(onAFreshOrg, 'A fresh org is left to choose for itself');
			Assert.areEqual(ModuleDetectionService.SUITE_NONPROFIT, withGiving, 'Giving here suggests it');
			Assert.areEqual(ModuleDetectionService.SUITE_NONPROFIT, withNpsp, 'So does NPSP');
		}
	}

	@IsTest
	static void refusesAModeItDoesNotKnow() {
		System.runAs(TestUsers.admin()) {
			Boolean refused = false;

			Test.startTest();
			try {
				SetupAssistantController.applyCoexistence('SomethingElse');
			} catch (AuraHandledException e) {
				refused = true;
			}
			Test.stopTest();

			Assert.isTrue(refused, 'A mode outside the three the plan names is refused');
		}
	}

	@IsTest
	static void refusesAProductModeWhereThatProductIsNotFound() {
		System.runAs(TestUsers.admin()) {
			SetupAssistantService.stubbedShape = new OrgShapeDetector.OrgShape();
			Boolean refused = false;

			Test.startTest();
			try {
				SetupAssistantController.applyCoexistence(SetupAssistantService.MODE_NONPROFIT_CLOUD);
			} catch (AuraHandledException e) {
				refused = true;
			}
			Test.stopTest();

			Assert.isTrue(refused, 'Nonprofit Cloud coexistence is not offered, so it is not accepted');
			Assert.isNull(CoexistenceService.getCurrentMode(), 'And nothing was saved');
		}
	}

	@IsTest
	static void savesTheOrganizationIdentityAndFinishesItsStep() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = identityRows();
			SetupAssistantTestExtension.useNone();

			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.saveStepValues(
				'identity',
				new Map<String, Object>{
					'Organization_Legal_Name__c' => 'Riverside Community Aid',
					'Organization_Street__c' => '1 River Road',
					'Organization_City__c' => 'Riverside',
					'Organization_State__c' => 'CA',
					'Organization_Postal_Code__c' => '92501'
				}
			);
			Test.stopTest();

			SetupAssistantService.Step identity = stepByKey(state.steps, 'identity');
			Assert.areEqual(
				'Riverside Community Aid',
				identity.fields[0].value,
				'The field shows the legal name Maria saved'
			);
			Assert.areEqual(
				'Riverside',
				identity.fields[3].value,
				'And the address parts she saved, in the third address box, the city'
			);
			Assert.isTrue(identity.completed, 'The legal name is what finishes the step');
		}
	}

	@IsTest
	static void refusesAHalfFilledAddressOnTheOrganizationStepAndSavesNothing() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = identityRows();
			SetupAssistantTestExtension.useNone();
			String message;

			Test.startTest();
			try {
				SetupAssistantController.saveStepValues(
					'identity',
					new Map<String, Object>{
						'Organization_Legal_Name__c' => 'Riverside Community Aid',
						'Organization_Street__c' => '1 River Road'
					}
				);
			} catch (AuraHandledException e) {
				message = e.getMessage();
			}
			Test.stopTest();

			Assert.isNotNull(message, 'A street without a city, state and Zip Code is refused');
			Assert.isTrue(
				message.contains(System.Label.Core_OrganizationAddress_City),
				'The message names what is missing'
			);
			Assert.isNull(savedLegalName(), 'The legal name in the same save was not kept either');
		}
	}

	@IsTest
	static void refusesKeysTheStepDoesNotDeclare() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = identityRows();
			SetupAssistantTestExtension.useNone();
			Boolean refused = false;
			String message;

			Test.startTest();
			try {
				SetupAssistantController.saveStepValues(
					'identity',
					new Map<String, Object>{
						'Not_A_Setting__c' => 'x',
						'Household_Name_Pattern__c' => 'The {LastName} Family'
					}
				);
			} catch (AuraHandledException e) {
				refused = true;
				message = e.getMessage();
			}
			Test.stopTest();

			Assert.isTrue(refused, 'Only the keys the step declares are accepted');
			Assert.areEqual(
				BarnHelp.text('Core', 'Core_SetupAssistant_NothingToSaveError'),
				message,
				'A setting on another step is not saved through this one'
			);
		}
	}

	@IsTest
	static void refusesTextLongerThanTheFieldAllows() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = identityRows();
			SetupAssistantTestExtension.useNone();
			String message;

			Test.startTest();
			try {
				SetupAssistantController.saveStepValues(
					'identity',
					new Map<String, Object>{ 'Organization_Legal_Name__c' => 'x'.repeat(256) }
				);
			} catch (AuraHandledException e) {
				message = e.getMessage();
			}
			Test.stopTest();

			Assert.isNotNull(message, 'A name longer than the field allows is refused');
			Assert.isTrue(message.contains('255'), 'The message says how long it may be');
			Assert.isNull(savedLegalName(), 'Nothing was saved');
		}
	}

	@IsTest
	static void refusesTextNotInTheShapeTheFieldAsksFor() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = identityRows();
			SetupAssistantTestExtension.useSpanningTwoObjects();
			String message;

			Test.startTest();
			try {
				SetupAssistantController.saveStepValues(
					'identity',
					new Map<String, Object>{
						'Organization_Legal_Name__c' => 'Riverside Community Aid',
						SetupAssistantTestExtension.CODE_KEY => 'abc'
					}
				);
			} catch (AuraHandledException e) {
				message = e.getMessage();
			}
			Test.stopTest();

			Assert.areEqual(
				SetupAssistantTestExtension.CODE_PATTERN_MESSAGE,
				message,
				'A value saved without the page, as after an upload, is checked on the server too'
			);
			Assert.isNull(savedLegalName(), 'Nothing in the step was saved');
		}
	}

	@IsTest
	static void aStepSpanningTwoSettingsObjectsSavesAllOrNothing() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = identityRows();
			SetupAssistantTestExtension.useSpanningTwoObjects();
			Boolean refused = false;

			Test.startTest();
			try {
				SetupAssistantController.saveStepValues(
					'identity',
					new Map<String, Object>{
						'Organization_Legal_Name__c' => 'Riverside Community Aid',
						SetupAssistantTestExtension.CODE_KEY => 'RC-01'
					}
				);
			} catch (AuraHandledException e) {
				refused = true;
			}
			Test.stopTest();

			Assert.isTrue(refused, 'The module settings object cannot be written here');
			Assert.isNull(savedLegalName(), 'The legal name, saved first, was rolled back with the failed half');
		}
	}

	@IsTest
	static void refusesAStepOnlyAnAbsentModuleShips() {
		System.runAs(TestUsers.admin()) {
			SetupAssistantTestExtension.useNone();
			Boolean refused = false;

			Test.startTest();
			try {
				SetupAssistantController.saveStepValues(
					SetupAssistantTestExtension.STEP_KEY,
					new Map<String, Object>{ SetupAssistantTestExtension.RECORD_KEY => null }
				);
			} catch (AuraHandledException e) {
				refused = true;
			}
			Test.stopTest();

			Assert.isTrue(refused, 'With the module absent its step does not exist');
		}
	}

	@IsTest
	static void savesAModuleStepAndFinishesIt() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = identityRows();
			SetupAssistantTestExtension.useThis();
			Contact chosen = TestDataFactory.person(new Contact(LastName = 'Ruiz'));
			insert chosen;

			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.saveStepValues(
				SetupAssistantTestExtension.STEP_KEY,
				new Map<String, Object>{ SetupAssistantTestExtension.RECORD_KEY => chosen.Id }
			);
			Test.stopTest();

			Assert.areEqual(9, state.stepsTotal, 'The module step is counted');
			Assert.isTrue(
				stepByKey(state.steps, SetupAssistantTestExtension.STEP_KEY).completed,
				'Choosing the record is what finishes the module step'
			);
		}
	}

	@IsTest
	static void refusesARecordThatIsNotTheKindTheStepAsksFor() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = identityRows();
			SetupAssistantTestExtension.useThis();
			String message;

			Test.startTest();
			try {
				SetupAssistantController.saveStepValues(
					SetupAssistantTestExtension.STEP_KEY,
					new Map<String, Object>{ SetupAssistantTestExtension.RECORD_KEY => UserInfo.getUserId() }
				);
			} catch (AuraHandledException e) {
				message = e.getMessage();
			}
			Test.stopTest();

			Assert.areEqual(
				BarnHelp.text('Core', 'Core_SetupAssistant_WrongRecordTypeError'),
				message,
				'A user identifier is not a contact, so it never becomes the default'
			);
		}
	}

	@IsTest
	static void skipsAStepWithoutCountingItDone() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			SetupAssistantTestExtension.useNone();

			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.skipStep('data');
			Test.stopTest();

			SetupAssistantService.Step step = stepByKey(state.steps, 'data');
			Assert.isTrue(step.skipped, 'The step is out of the way');
			Assert.isFalse(step.completed, 'Skipping is not finishing');
			Assert.areEqual(0, state.stepsCompleted, 'A skipped step does not count towards progress');
		}
	}

	@IsTest
	static void finishesAStepThatHasNoSettingBehindIt() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();

			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.completeStep('modules');
			Test.stopTest();

			Assert.isTrue(
				stepByKey(state.steps, 'modules').completed,
				'Reading the module list is what finishes step six'
			);
		}
	}

	@IsTest
	static void refusesAStepTheAssistantDoesNotShip() {
		System.runAs(TestUsers.admin()) {
			Boolean refused = false;

			Test.startTest();
			try {
				SetupAssistantController.completeStep('not-a-step');
			} catch (AuraHandledException e) {
				refused = true;
			}
			Test.stopTest();

			Assert.isTrue(refused, 'A step key the package does not ship is refused');
		}
	}

	@IsTest
	static void givesAColleagueARoleAndFinishesStepFour() {
		// Giving a role needs Assign Permission Sets as well, which BarnCRM Access Manager
		// declares and BarnCRM Admin does not.
		System.runAs(TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Access_Manager' })) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			TestDataFactory.prepareRoleGroup(AccessService.ADMIN_ROLE);

			// The page makes two calls, as it must: the role is a setup object write, and the
			// step's progress cannot be saved in the same transaction. The role is given in a
			// context of its own here for the same reason.
			Test.startTest();
			System.runAs(new User(Id = UserInfo.getUserId())) {
				SetupAssistantController.assignAccess(UserInfo.getUserId(), AccessService.ADMIN_ROLE);
			}
			SetupAssistantController.SetupState state = SetupAssistantController.completeStep('access');
			Test.stopTest();

			String adminRole = AccessService.ADMIN_ROLE;
			Assert.areEqual(
				1,
				[
					SELECT COUNT()
					FROM PermissionSetAssignment
					WHERE AssigneeId = :UserInfo.getUserId() AND PermissionSetGroup.DeveloperName = :adminRole
				],
				'The colleague holds the role'
			);
			Assert.isTrue(
				stepByKey(state.steps, 'access').completed,
				'Giving someone a role is what finishes step four'
			);
			Assert.areEqual(
				new Set<String>(ModuleExtensions.modulesWithAccess()),
				new Set<String>(ModuleAccessSyncs.requested),
				'Every module sync is queued, as the Access page does, so the role brings its module sets at once'
			);
		}
	}

	@IsTest
	static void refusesAccessWithNobodyChosen() {
		System.runAs(TestUsers.admin()) {
			Boolean refused = false;

			Test.startTest();
			try {
				SetupAssistantController.assignAccess(null, null);
			} catch (AuraHandledException e) {
				refused = true;
			}
			Test.stopTest();

			Assert.isTrue(refused, 'A person and a role are both needed');
		}
	}

	@IsTest
	static void startsAgainWhenTheOrganizationChanges() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			SetupAssistantController.completeStep('modules');

			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.reset();
			Test.stopTest();

			Assert.areEqual(0, state.stepsCompleted, 'Every step Maria recorded is back on the list');
			Assert.isNull(state.elapsedMinutes, 'The clock starts again with the next change');
		}
	}

	@IsTest
	static void letsDavidReadTheStepsAndRefusesHisChanges() {
		System.runAs(TestUsers.admin()) {
			SetupAssistantTestExtension.useNone();
			User david = buildDavid();
			System.runAs(TestUsers.setupRunner()) {
				insert as system david;
			}
			Boolean refused = false;

			Test.startTest();
			System.runAs(david) {
				SetupAssistantController.SetupState state = SetupAssistantController.getState();
				Assert.areEqual(8, state.steps.size(), 'David sees the same eight steps');
				Assert.isFalse(state.canEdit, 'David may read the assistant but not change it');
				try {
					SetupAssistantController.completeStep('modules');
				} catch (AuraHandledException e) {
					refused = true;
					Assert.areEqual(
						BarnHelp.text('Core', 'Core_Settings_PermissionRequiredError'),
						e.getMessage(),
						'The message names the permission he is missing'
					);
				}
			}
			Test.stopTest();

			Assert.isTrue(refused, 'Finishing a step without the permission is refused');
		}
	}

	@IsTest
	static void changesTheEditionFromTheConsoleAndAuditsIt() {
		System.runAs(TestUsers.admin()) {
			SettingsService.saveValues(new Map<String, Object>{ 'Suite__c' => ModuleDetectionService.SUITE_NONPROFIT });

			Test.startTest();
			SetupAssistantController.EditionModel before = SetupAssistantController.getEdition();
			SetupAssistantController.EditionModel after = SetupAssistantController.changeEdition(
				ModuleDetectionService.SUITE_STANDARD
			);
			Test.stopTest();

			Assert.areEqual(ModuleDetectionService.SUITE_NONPROFIT, before.currentSuite, 'Read');
			Assert.isTrue(before.canEdit, 'The admin may change it');
			Assert.areEqual(
				ModuleDetectionService.SUITE_STANDARD,
				after.currentSuite,
				'The console is told what was saved'
			);
			Boolean audited = false;
			for (Setting_Change__c change : SettingChangeSelector.getRecent(10)) {
				if (
					change.Setting_Name__c != null &&
					change.Setting_Name__c.endsWithIgnoreCase('Suite__c') &&
					change.New_Value__c == ModuleDetectionService.SUITE_STANDARD
				) {
					audited = true;
				}
			}
			Assert.isTrue(audited, 'The change is listed under Recent changes');
		}
	}

	@IsTest
	static void refusesAnUnknownEditionAndDavidsChange() {
		System.runAs(TestUsers.admin()) {
			User david = buildDavid();
			System.runAs(TestUsers.setupRunner()) {
				insert as system david;
			}
			String unknownMessage;
			String davidMessage;
			Boolean davidMayEdit;

			Test.startTest();
			try {
				SetupAssistantController.changeEdition('Premium');
			} catch (AuraHandledException e) {
				unknownMessage = e.getMessage();
			}
			System.runAs(david) {
				davidMayEdit = SetupAssistantController.getEdition().canEdit;
				try {
					SetupAssistantController.changeEdition(ModuleDetectionService.SUITE_NONPROFIT);
				} catch (AuraHandledException e) {
					davidMessage = e.getMessage();
				}
			}
			Test.stopTest();

			Assert.areEqual(
				BarnHelp.text('Core', 'Core_SuiteChoice_UnknownSuiteError'),
				unknownMessage,
				'Only the two stored values are accepted'
			);
			Assert.isFalse(davidMayEdit, 'David is not offered the change');
			Assert.areEqual(
				BarnHelp.text('Core', 'Core_Settings_PermissionRequiredError'),
				davidMessage,
				'And it is refused if he tries'
			);
			Assert.isNull(ModuleDetectionService.chosenSuite(), 'Nothing was saved');
		}
	}

	private static List<Setting_Definition__mdt> identityRows() {
		List<Setting_Definition__mdt> rows = new List<Setting_Definition__mdt>();
		for (
			String key : new List<String>{
				'Organization_Legal_Name__c',
				'Organization_Street__c',
				'Organization_Street_2__c',
				'Organization_City__c',
				'Organization_State__c',
				'Organization_Postal_Code__c',
				'Organization_Country__c'
			}
		) {
			rows.add(
				new Setting_Definition__mdt(
					Setting_Key__c = key,
					Settings_Object__c = 'BarnCRM_Settings__c',
					Section__c = 'Organization',
					Module__c = 'Core',
					Data_Type__c = 'Text'
				)
			);
		}
		return rows;
	}

	/** What is actually stored, read past any cached value. */
	private static String savedLegalName() {
		SettingsService.clearCaches();
		return SettingsService.coreText('Organization_Legal_Name__c');
	}

	private static SetupAssistantService.Step stepByKey(List<SetupAssistantService.Step> steps, String key) {
		for (SetupAssistantService.Step step : steps) {
			if (step.key == key) {
				return step;
			}
		}
		return null;
	}
}
