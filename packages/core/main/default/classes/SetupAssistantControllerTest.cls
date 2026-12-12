/**
 * Maria works through Getting Started: she starts BarnCRM with the switches she wants, records
 * her organization's name, answers the step a module adds, skips a step, and starts again when
 * she wants to.
 *
 * Each test says which modules it runs with (`SetupAssistantTestExtension`), because Core is
 * tested both on its own and with Giving beside it.
 *
 * The permission Getting Started checks is granted in setup, so the saving tests assert the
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
	static void theHouseholdsStepNamesAnotherRollupTool() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			SetupAssistantTestExtension.useNone();
			OtherRollupTools.overrideForTest(new Set<String>{ OtherRollupTools.ROLLUP_HELPER_NAMESPACE });

			SetupAssistantController.SetupState state = SetupAssistantController.getState();

			Assert.areEqual(
				new List<String>{ BarnHelp.text('Core', 'Core_OtherRollupTools_RollupHelper') },
				state.households.otherRollupTools,
				'The Households step says Rollup Helper is a separate tool'
			);
		}
	}

	@IsTest
	static void opensWithEveryPanelItNeeds() {
		System.runAs(TestUsers.admin()) {
			SettingDefinitionSelector.stubbedRows = new List<Setting_Definition__mdt>();
			SetupAssistantTestExtension.useNone();

			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.getState();
			Test.stopTest();

			Assert.areEqual(5, state.stepsTotal, 'Core alone has five steps');
			Assert.areEqual(
				new List<String>{ 'start', 'households', 'access', 'identity', 'data' },
				keysOf(state.steps),
				'Turn On BarnCRM, Households, Access, Organization and Bring In Data, in that order'
			);
			Assert.areEqual(
				FeatureSwitchService.all().size(),
				state.start.features.size(),
				'Turn On BarnCRM offers every switch'
			);
			Assert.isNotNull(state.households, 'The Households step needs what detection found');
			Assert.areEqual(
				7,
				stepByKey(state.steps, 'identity').fields.size(),
				'The organization step carries the legal name and the six address parts'
			);
			Assert.isNotNull(state.roles, 'The access step needs the roles it can give out');
			Assert.isFalse(state.isComplete, 'A fresh org has not finished setup');
		}
	}

	@IsTest
	static void theHouseholdsStepSaysWhatWasDetected() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
			shape.hasPersonAccounts = true;
			SetupAssistantService.stubbedShape = shape;

			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.getState();
			Test.stopTest();

			Assert.areEqual(
				SetupAssistantService.SHAPE_PERSON_ACCOUNTS,
				state.households.detectedShape,
				'An org with Person Accounts is recognised by its shape'
			);
			Assert.areEqual(
				CoexistenceService.getMembershipMode(),
				state.households.membershipMode,
				'And the way of belonging in force is shown with it'
			);
		}
	}

	@IsTest
	static void startBarnCrmSavesTheChoiceAndTheTickedSwitchesAndFinishesStepOne() {
		System.runAs(TestUsers.admin()) {
			TestSettings.newInstall();
			SettingStore.dmlAtLastSend = null;

			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.startBarnCRM(
				false,
				new List<String>{ FeatureSwitchService.DATA_MANAGER, FeatureSwitchService.RELATIONSHIPS }
			);
			Integer dmlAtEnd = Limits.getDmlStatements();
			Test.stopTest();

			// The settings are sent last, after the switch records and the step's progress.
			Assert.isNotNull(SettingStore.dmlAtLastSend, 'The settings were sent');
			Assert.areEqual(SettingStore.dmlAtLastSend, dmlAtEnd, 'No record is written after the settings are sent');
			Assert.isTrue(stepByKey(state.steps, 'start').completed, 'Turn On BarnCRM is done');
			Assert.isTrue(SetupAssistantService.isStarted(), 'BarnCRM is started');
			Assert.isFalse(ModuleDetectionService.showNonprofitModules(), 'The nonprofit modules choice is saved');
			Assert.isTrue(FeatureSwitchService.isOn(FeatureSwitchService.DATA_MANAGER), 'A ticked switch is on');
			Assert.isTrue(FeatureSwitchService.isOn(FeatureSwitchService.RELATIONSHIPS), 'So is the other');
			Assert.isFalse(
				FeatureSwitchService.isOn(FeatureSwitchService.AFFILIATIONS),
				'An unticked switch stays off'
			);
			Assert.isNotNull(state.elapsedMinutes, 'The clock starts at the first change Maria makes');
		}
	}

	@IsTest
	static void startBarnCrmWithEverySwitchUntickedStillFinishes() {
		System.runAs(TestUsers.admin()) {
			TestSettings.newInstall();

			Test.startTest();
			SetupAssistantController.SetupState state = SetupAssistantController.startBarnCRM(true, new List<String>());
			Test.stopTest();

			Assert.isTrue(stepByKey(state.steps, 'start').completed, 'Step one is done');
			Assert.isTrue(FeatureSwitchService.featuresOn().isEmpty(), 'No switch is on');
			Assert.isTrue(ModuleDetectionService.showNonprofitModules(), 'The nonprofit modules show');
		}
	}

	@IsTest
	static void startBarnCrmQueuesTheAccountTabSyncAndSchedulesTheNightlyRunOnce() {
		System.runAs(TestUsers.admin()) {
			TestSettings.neverSetUp();
			SetupAssistantController.startNightlyInTests = true;
			TestDataFactory.clearScheduledJobs(new List<String>{ NightlyJobs.jobName() });
			ScheduledJobSelector.forget();

			SetupAssistantController.startBarnCRM(true, new List<String>{ FeatureSwitchService.DATA_MANAGER });
			Integer queued = Limits.getQueueableJobs();
			Assert.isTrue(NightlyJobs.isScheduled(), 'Starting BarnCRM schedules the nightly run');
			Assert.isTrue(queued > 0, 'The account tab sync is queued');
			SetupAssistantController.startBarnCRM(true, new List<String>{ FeatureSwitchService.DATA_MANAGER });

			Assert.areEqual(
				1,
				[
					SELECT COUNT()
					FROM CronTrigger
					WHERE CronJobDetail.Name = :NightlyJobs.jobName()
				],
				'Starting twice leaves one schedule'
			);
		}
	}

	@IsTest
	static void startBarnCrmTakesBarnCrmPermissionsOffOtherProfiles() {
		Id standardProfileId = TestUsers.standardProfileId();
		Id permissionId = SetupObjectSelector.customPermissionId(HealthCheckService.MANAGE_SETTINGS);
		Id grantId;
		System.runAs(TestUsers.admin()) {
			ProfilePermissionCleanup.managedForTest = true;
			TestSettings.newInstall();
			Id parentId = [
				SELECT Id
				FROM PermissionSet
				WHERE IsOwnedByProfile = TRUE AND ProfileId = :standardProfileId
				WITH SYSTEM_MODE
				LIMIT 1
			]
			.Id;
			SetupEntityAccess access = new SetupEntityAccess(ParentId = parentId, SetupEntityId = permissionId);
			insert as system access;
			grantId = access.Id;
		}
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			SetupAssistantController.startBarnCRM(true, new List<String>{ FeatureSwitchService.DATA_MANAGER });
			Test.stopTest();

			Assert.areEqual(
				0,
				[SELECT COUNT() FROM SetupEntityAccess WHERE Id = :grantId WITH SYSTEM_MODE],
				'Turn On BarnCRM queued the removal, which took the grant off the Standard User profile'
			);
		}
	}

	@IsTest
	static void anUnknownSwitchKeepsNothing() {
		System.runAs(TestUsers.admin()) {
			TestSettings.newInstall();
			Exception refused;

			Test.startTest();
			try {
				SetupAssistantController.startBarnCRM(false, new List<String>{ 'Rollups' });
			} catch (AuraHandledException e) {
				refused = e;
			}
			Test.stopTest();

			Assert.areEqual(
				BarnHelp.text('Core', 'Core_Feature_UnknownKeyError'),
				refused.getMessage(),
				'Maria sees a message she can act on'
			);
			Assert.isFalse(SetupAssistantService.isStarted(), 'And step one stays open');
		}
	}

	@IsTest
	static void nextCannotFinishStartBarnCrm() {
		System.runAs(TestUsers.admin()) {
			TestSettings.newInstall();
			String message;

			Test.startTest();
			try {
				SetupAssistantController.completeStep(SetupAssistantService.STEP_START);
			} catch (AuraHandledException e) {
				message = e.getMessage();
			}
			Test.stopTest();

			Assert.areEqual(
				BarnHelp.text('Core', 'Core_SetupAssistant_StartFirstError'),
				message,
				'Only the Turn On BarnCRM button finishes step one'
			);
			Assert.isFalse(SetupAssistantService.isStarted(), 'Nothing was recorded');
		}
	}

	@IsTest
	static void turnOnBarnCrmCannotBeSkipped() {
		System.runAs(TestUsers.admin()) {
			TestSettings.newInstall();
			String message;

			Test.startTest();
			try {
				SetupAssistantController.skipStep(SetupAssistantService.STEP_START);
			} catch (AuraHandledException e) {
				message = e.getMessage();
			}
			Test.stopTest();

			Assert.areEqual(
				BarnHelp.text('Core', 'Core_SetupAssistant_SkipStartError'),
				message,
				'Step one has no Skip for Now'
			);
			Assert.isFalse(SetupAssistantService.isStarted(), 'Nothing was recorded');
			for (SetupAssistantService.Step step : SetupAssistantService.getSteps()) {
				Assert.isFalse(step.skipped, 'No step was skipped');
			}
		}
	}

	@IsTest
	static void theSettingsSaveCheckTriesOneSave() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			SetupAssistantController.SaveCheck check = SetupAssistantController.checkSettingsSave();
			Test.stopTest();

			Assert.isFalse(check.refused, 'Salesforce accepted the test save');
			Assert.isNotNull(
				SettingsService.coreText(SetupAssistantController.SAVE_CHECK_KEY),
				'The check wrote its one setting'
			);
		}
	}

	@IsTest
	static void theSettingsSaveCheckReportsARefusal() {
		System.runAs(TestUsers.admin()) {
			SettingStore.deployer = new RefusingDeployer();

			Test.startTest();
			SetupAssistantController.SaveCheck check = SetupAssistantController.checkSettingsSave();
			Test.stopTest();

			Assert.isTrue(check.refused, 'The page shows the one Setup step to turn on');
			Assert.isNull(check.deploymentId, 'There is no deployment to follow');
		}
	}

	/** Refuses every deployment, as Salesforce does while the Apex setting is off. */
	private class RefusingDeployer implements SettingStore.Deployer {
		public Id deploy(Metadata.DeployContainer container, Metadata.DeployCallback callback) {
			throw new RefusedException('Deploy Metadata from Non-Certified Package Versions');
		}
	}

	private class RefusedException extends Exception {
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

			Assert.areEqual(6, state.stepsTotal, 'The module step is counted');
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
			SetupAssistantController.SetupState state = SetupAssistantController.completeStep('data');
			Test.stopTest();

			Assert.isTrue(stepByKey(state.steps, 'data').completed, 'Moving on from Bring In Data is what finishes it');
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
				new Set<String>(ModuleAccessSyncs.installedWithAccess()),
				new Set<String>(ModuleAccessSyncs.requested),
				'Every installed module sync is queued, as the Access page does, so the role brings its module sets at once'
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
			SetupAssistantController.completeStep('data');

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
				Assert.areEqual(5, state.steps.size(), 'David sees the same five steps');
				Assert.isFalse(state.canEdit, 'David may read Getting Started but not change it');
				Assert.isTrue(state.start.features.isEmpty(), 'And is offered no switches');
				try {
					SetupAssistantController.completeStep('data');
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
	static void davidCannotStartBarnCrmOrCheckTheSettingsSave() {
		System.runAs(TestUsers.admin()) {
			User david = buildDavid();
			System.runAs(TestUsers.setupRunner()) {
				insert as system david;
			}
			Integer refusals = 0;

			Test.startTest();
			System.runAs(david) {
				try {
					SetupAssistantController.startBarnCRM(true, new List<String>());
				} catch (AuraHandledException e) {
					refusals++;
				}
				try {
					SetupAssistantController.checkSettingsSave();
				} catch (AuraHandledException e) {
					refusals++;
				}
			}
			Test.stopTest();

			Assert.areEqual(2, refusals, 'Both need Manage BarnCRM Settings');
		}
	}

	private static List<String> keysOf(List<SetupAssistantService.Step> steps) {
		List<String> keys = new List<String>();
		for (SetupAssistantService.Step step : steps) {
			keys.add(step.key);
		}
		return keys;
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
