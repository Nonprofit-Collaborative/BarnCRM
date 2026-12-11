/**
 * The settings store: value then default,
 * one deployment per save, read back in the same transaction, audited and applied by the
 * callback once the deployment succeeds, and a failure logged with Salesforce's reason.
 */
@IsTest(testFor='ApexClass:SettingStore, ApexClass:SettingValueDeployCallback')
private class SettingStoreTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	private static final Id JOB = FakeIds.ofPrefix('0Af', 3);

	private class TestContext extends Metadata.DeployCallbackContext {
		public override Id getCallbackJobId() {
			return JOB;
		}
	}

	/** Keeps what would be deployed, and never calls back: the deployment is still running. */
	private class CapturingDeployer implements SettingStore.Deployer {
		public Metadata.DeployContainer container;
		public Id deploy(Metadata.DeployContainer container, Metadata.DeployCallback callback) {
			this.container = container;
			return JOB;
		}
	}

	private class RefusingDeployer implements SettingStore.Deployer {
		public Id deploy(Metadata.DeployContainer container, Metadata.DeployCallback callback) {
			throw new CalloutException('not allowed');
		}
	}

	private static SettingStore.Change change(String name, String json) {
		SettingStore.Change change = new SettingStore.Change();
		change.name = name;
		change.settingName = 'BarnCRM_Settings__c.' + name + '__c';
		change.oldText = null;
		change.newText = json;
		change.json = json;
		return change;
	}

	@IsTest
	static void aSettingNothingSavedReadsItsShippedDefault() {
		System.runAs(TestUsers.admin()) {
			Assert.isFalse(SettingStore.has('Merge_Journal_Retention_Days'), 'nothing is saved yet');
			Assert.areEqual(365, SettingStore.value('Merge_Journal_Retention_Days'), 'the shipped default');
			Assert.areEqual(
				365,
				SettingsService.coreNumber('Merge_Journal_Retention_Days__c').intValue(),
				'Core reads the default'
			);
		}
	}

	@IsTest
	static void aSavedValueWinsOverTheDefault() {
		System.runAs(TestUsers.admin()) {
			SettingsService.setForTest('Merge_Journal_Retention_Days__c', 85);

			Assert.areEqual(85, SettingStore.value('Merge_Journal_Retention_Days'), 'the saved value');
			Assert.areEqual(
				85,
				SettingsService.coreNumber('Merge_Journal_Retention_Days__c').intValue(),
				'Core reads it'
			);
		}
	}

	@IsTest
	static void aValueThatIsNotJsonFallsBackToTheDefault() {
		System.runAs(TestUsers.admin()) {
			SettingStore.setForTest('Merge_Journal_Retention_Days', null);
			Assert.isNull(SettingStore.parse('not json'), 'not JSON reads as nothing');
			Assert.areEqual('Both', SettingStore.parse('"Both"'), 'a JSON text');
			Assert.areEqual(true, SettingStore.parse('true'), 'a JSON boolean');
			Assert.areEqual(365, SettingStore.value('Merge_Journal_Retention_Days'), 'blank reads as the default');
		}
	}

	/** The platform refuses a deployment after record DML (mixed DML), so it goes out later. */
	@IsTest
	static void aSaveAfterRecordDmlIsSentFromItsOwnTransaction() {
		System.runAs(TestUsers.admin()) {
			CapturingDeployer deployer = new CapturingDeployer();
			SettingStore.deployer = deployer;
			SettingStore.sendLaterForTest = true;

			Test.startTest();
			// State rows are the store's to write in system mode, never a person's.
			insert as system new BarnCRM_State__c(Name = 'Mixed DML probe', Kind__c = 'State');
			Id deploymentId = SettingStore.save(
				new List<SettingStore.Change>{ change('Merge_Journal_Retention_Days', '85') },
				true
			);
			Assert.isNull(deploymentId, 'not sent in this transaction');
			Assert.isNull(deployer.container, 'nothing deployed yet');
			Assert.areEqual(85, SettingStore.value('Merge_Journal_Retention_Days'), 'read back at once');
			Test.stopTest();

			Assert.areEqual(1, deployer.container.getMetadata().size(), 'sent by the queued job');
		}
	}

	@IsTest
	static void aSaveSendsOneDeploymentAndIsReadBackAtOnce() {
		System.runAs(TestUsers.admin()) {
			CapturingDeployer deployer = new CapturingDeployer();
			SettingStore.deployer = deployer;

			Id deploymentId = SettingStore.save(
				new List<SettingStore.Change>{
					change('Merge_Journal_Retention_Days', '85'),
					change('Job_Notifications', 'false')
				},
				true
			);

			Assert.areEqual(JOB, deploymentId, 'the deployment Id is returned');
			Assert.areEqual(2, deployer.container.getMetadata().size(), 'one deployment of both values');
			Metadata.CustomMetadata record = (Metadata.CustomMetadata) deployer.container.getMetadata()[0];
			Assert.isTrue(record.fullName.endsWith('Setting_Value.Merge_Journal_Retention_Days'), record.fullName);
			Assert.areEqual('85', record.values[0].value, 'the value as JSON');
			Assert.areEqual(85, SettingStore.value('Merge_Journal_Retention_Days'), 'read back in this transaction');
			Assert.areEqual(0, [SELECT COUNT() FROM Setting_Change__c], 'audited only once it succeeds');
		}
	}

	@IsTest
	static void aRefusedDeploymentSavesNothing() {
		System.runAs(TestUsers.admin()) {
			SettingStore.deployer = new RefusingDeployer();
			try {
				SettingStore.save(new List<SettingStore.Change>{ change('Merge_Journal_Retention_Days', '85') }, true);
				Assert.fail('a refused deployment is refused');
			} catch (SettingStore.SettingStoreException expected) {
				Assert.isTrue(expected.getMessage().contains('Apex'), 'names the Setup switch');
			}
			Assert.isFalse(SettingStore.has('Merge_Journal_Retention_Days'), 'nothing pending');
		}
	}

	@IsTest
	static void aSucceededDeploymentIsAuditedWithItsId() {
		System.runAs(TestUsers.admin()) {
			Metadata.DeployResult result = new Metadata.DeployResult();
			result.status = Metadata.DeployStatus.Succeeded;

			Test.startTest();
			new SettingValueDeployCallback(
					new List<SettingStore.Change>{ change('Merge_Journal_Retention_Days', '85') },
					true,
					UserInfo.getUserId()
				)
				.handleResult(result, new TestContext());
			Test.stopTest();

			Setting_Change__c row = [SELECT Setting_Name__c, New_Value__c, Deployment_Id__c FROM Setting_Change__c];
			Assert.areEqual(
				'BarnCRM_Settings__c.Merge_Journal_Retention_Days__c',
				row.Setting_Name__c,
				'named as before'
			);
			Assert.areEqual('85', row.New_Value__c, 'the new value');
			Assert.areEqual(JOB, row.Deployment_Id__c, 'findable by the deployment');
			Assert.isTrue(CustomMetadataManagerSelector.hasSucceeded(JOB), 'the console sees it finished');
		}
	}

	/**
	 * B5: an audit row the org refuses (here a name longer than the field holds) is logged, and
	 * the save's side effects and the setup waiting on it still follow.
	 */
	@IsTest
	static void aRefusedAuditRowIsLoggedAndTheStepsAfterItStillRun() {
		System.runAs(TestUsers.admin()) {
			Metadata.DeployResult result = new Metadata.DeployResult();
			result.status = Metadata.DeployStatus.Succeeded;
			SettingStore.Change tooLong = change('x'.repeat(300), '1');
			tooLong.settingName = null;

			Test.startTest();
			new SettingValueDeployCallback(
					new List<SettingStore.Change>{ tooLong },
					true,
					UserInfo.getUserId(),
					new Set<String>{ ModuleSetups.CORE }
				)
				.handleResult(result, new TestContext());
			Test.stopTest();

			Assert.areEqual(0, [SELECT COUNT() FROM Setting_Change__c], 'the refused row is not written');
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Error_Log__c WHERE Context__c = :SettingStore.ERROR_CONTEXT],
				'the refusal is logged'
			);
			Assert.isTrue(ModuleSetups.ran().contains('core'), 'the setup waiting on the save is still marked');
		}
	}

	@IsTest
	static void aFailedDeploymentIsLoggedWithTheReason() {
		System.runAs(TestUsers.admin()) {
			Metadata.DeployResult result = new Metadata.DeployResult();
			result.status = Metadata.DeployStatus.Failed;
			result.errorMessage = 'Deployments are not allowed';

			Test.startTest();
			new SettingValueDeployCallback(
					new List<SettingStore.Change>{ change('Merge_Journal_Retention_Days', '85') },
					true,
					UserInfo.getUserId()
				)
				.handleResult(result, new TestContext());
			Test.stopTest();

			Assert.areEqual(0, [SELECT COUNT() FROM Setting_Change__c], 'nothing audited');
			String message = CustomMetadataManagerSelector.failureMessage(JOB);
			Assert.isTrue(message.contains('Deployments are not allowed'), message);
		}
	}

	@IsTest
	static void aConsoleSaveIsAppliedThroughTheStoreInATest() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			SettingsService.saveValues(new Map<String, Object>{ 'Merge_Journal_Retention_Days__c' => 95 });
			Test.stopTest();

			Assert.areEqual(95, SettingsService.coreNumber('Merge_Journal_Retention_Days__c').intValue(), 'saved');
			Assert.areEqual(
				95,
				((Decimal) SettingsService.getValue('Merge_Journal_Retention_Days__c')).intValue(),
				'stored'
			);
			Assert.areEqual(
				1,
				[
					SELECT COUNT()
					FROM Setting_Change__c
					WHERE Setting_Name__c = 'BarnCRM_Settings__c.Merge_Journal_Retention_Days__c'
				],
				'audited once'
			);
		}
	}

	@IsTest
	static void runStateIsKeptOnStateRows() {
		System.runAs(TestUsers.admin()) {
			Datetime ranAt = Datetime.newInstanceGmt(2026, 11, 21, 3, 0, 0);
			SettingsState.put(
				new Map<String, Object>{ 'Error_Digest_Last_Run__c' => ranAt, 'Match_Keys_Filled__c' => true }
			);
			SettingsState.clearCache();

			Assert.areEqual(ranAt, SettingsState.moment('Error_Digest_Last_Run__c'), 'the time read back');
			Assert.isTrue(SettingsState.flag('Match_Keys_Filled__c'), 'the marker read back');
			Assert.areEqual(2, [SELECT COUNT() FROM BarnCRM_State__c WHERE Kind__c = 'State'], 'one row per key');
			Assert.isTrue(SettingsState.isStateKey('Setup_Steps_Completed__c'), 'a setup marker is state');
			Assert.isFalse(SettingsState.isStateKey('Merge_Journal_Retention_Days__c'), 'a setting is not');
		}
	}

	/** B8: of two rows for one key, the newer is read (rows are read newest first). */
	@IsTest
	static void theNewestStateRowForAKeyWins() {
		System.runAs(TestUsers.admin()) {
			insert as system new BarnCRM_State__c(Name = 'Modules_Setup_Run__c', Kind__c = 'State', Value__c = '"Old"');
			insert as system new BarnCRM_State__c(Name = 'Modules_Setup_Run__c', Kind__c = 'State', Value__c = '"New"');
			SettingsState.clearCache();

			Assert.areEqual('New', SettingsState.text('Modules_Setup_Run__c'), 'the newer copy is read');
		}
	}

	/** P-06: a key is read on its own, once; a miss is remembered and reads as nothing. */
	@IsTest
	static void readingTwoKeysCostsAtMostTwoQueriesAndAMissReadsAsNothing() {
		System.runAs(TestUsers.admin()) {
			SettingsState.put(new Map<String, Object>{ 'Match_Keys_Filled__c' => true });
			SettingsState.clearCache();

			Integer before = Limits.getQueries();
			Boolean filled = SettingsState.flag('Match_Keys_Filled__c');
			String steps = SettingsState.text('Setup_Steps_Completed__c');
			SettingsState.flag('Match_Keys_Filled__c');
			SettingsState.text('Setup_Steps_Completed__c');
			Integer used = Limits.getQueries() - before;

			Assert.isTrue(filled, 'the stored row is read');
			Assert.isNull(steps, 'a key with no row reads as nothing');
			Assert.isTrue(used <= 2, 'two keys, read again, cost at most two queries: ' + used);
		}
	}
}
