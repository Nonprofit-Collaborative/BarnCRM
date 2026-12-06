/**
 * DataManagerController: the Data Manager tab's import mappings card lists active mappings, in
 * name order, with their recurring source and last import date, and nothing for a person who
 * cannot import.
 */
@IsTest(testFor='ApexClass:DataManagerController')
private class DataManagerControllerTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	private static List<Import_Template__c> templates(Integer howMany) {
		List<Import_Template__c> result = new List<Import_Template__c>();
		for (Integer index = 0; index < howMany; index++) {
			result.add(
				new Import_Template__c(
					Name = 'Mapping ' + String.valueOf(1000 + index),
					Template_Key__c = 'data_manager_test_' + index,
					Column_Mapping_JSON__c = ImportTestDataFactory.donorMapping(),
					Default_Values_JSON__c = '{"version":1,"defaults":[]}',
					Matching_Rule__c = ImportTemplateService.normalizedRule(ImportTemplateService.RULE_EMAIL),
					Person_Mode__c = ImportTemplateService.PERSON_MODE_CONTACTS,
					Is_Package_Default__c = false,
					Is_Recurring__c = false,
					Active__c = true
				)
			);
		}
		return result;
	}

	@IsTest
	static void listsActiveMappingsWithTheirRecurringSource() {
		System.runAs(TestUsers.admin()) {
			List<Import_Template__c> rows = templates(200);
			rows[0].Is_Recurring__c = true;
			rows[0].Source_Name__c = 'Monthly processor export';
			rows[0].Last_Import_Date__c = Date.today().addDays(-3);
			rows[1].Active__c = false;
			insert rows;
			DataManagerController.permissionOverride = true;

			Test.startTest();
			List<DataManagerController.Mapping> mappings = DataManagerController.getMappings();
			Test.stopTest();

			Map<String, DataManagerController.Mapping> byName = new Map<String, DataManagerController.Mapping>();
			for (DataManagerController.Mapping mapping : mappings) {
				byName.put(mapping.name, mapping);
			}
			Assert.isTrue(byName.containsKey('Mapping 1199'), 'Every active mapping is listed.');
			Assert.isFalse(byName.containsKey('Mapping 1001'), 'An inactive mapping is left out.');
			DataManagerController.Mapping recurring = byName.get('Mapping 1000');
			Assert.isTrue(recurring.isRecurring, 'A recurring mapping says so.');
			Assert.areEqual('Monthly processor export', recurring.sourceName, 'With its source.');
			Assert.areEqual(Date.today().addDays(-3), recurring.lastImportDate, 'And when last used.');
		}
	}

	/** A mapping that loads relationships is not listed while Relationships is off. */
	@IsTest
	static void aRelationshipMappingIsHiddenWhileRelationshipsIsOff() {
		System.runAs(TestUsers.admin()) {
			List<Import_Template__c> rows = templates(2);
			rows[1].Target_Object__c = 'Relationship__c';
			insert rows;
			DataManagerController.permissionOverride = true;
			TestSettings.onlySwitchOn(FeatureSwitchService.ADDRESSES);

			Test.startTest();
			List<DataManagerController.Mapping> whileOff = DataManagerController.getMappings();
			Boolean cardShown = RelationshipController.isFeatureOn();
			Test.stopTest();

			Set<String> names = new Set<String>();
			for (DataManagerController.Mapping mapping : whileOff) {
				names.add(mapping.name);
			}
			Assert.isTrue(names.contains('Mapping 1000'), 'Other mappings stay');
			Assert.isFalse(names.contains('Mapping 1001'), 'The relationships one is hidden');
			Assert.isFalse(cardShown, 'The relationship card is hidden too');
		}
	}

	@IsTest
	static void eachMappingSaysWhatItLoadsInWordsNeverAnApiName() {
		System.runAs(TestUsers.admin()) {
			List<Import_Template__c> rows = templates(4);
			ImportMapping gifts = new ImportMapping();
			gifts.columns.add(new ImportMapping.Column('Email', 'Contact1.Email'));
			gifts.columns.add(new ImportMapping.Column('Amount', 'Gift.Amount__c'));
			rows[1].Column_Mapping_JSON__c = gifts.serialize();
			rows[2].Target_Object__c = String.valueOf(Address__c.SObjectType);
			rows[3].Target_Object__c = 'No_Such_Object__c';
			insert rows;
			DataManagerController.permissionOverride = true;

			Test.startTest();
			Map<String, String> loadsByName = new Map<String, String>();
			for (DataManagerController.Mapping mapping : DataManagerController.getMappings()) {
				loadsByName.put(mapping.name, mapping.loads);
			}
			Test.stopTest();

			Assert.areEqual(
				System.Label.Core_DataManager_LoadsPeople,
				loadsByName.get('Mapping 1000'),
				'A people file loads people and organizations'
			);
			Assert.areEqual(
				System.Label.Core_Import_KindGiftsTitle,
				loadsByName.get('Mapping 1001'),
				'A people file with gift columns loads gifts'
			);
			Assert.areEqual(
				Address__c.SObjectType.getDescribe(SObjectDescribeOptions.DEFERRED).getLabelPlural(),
				loadsByName.get('Mapping 1002'),
				'A one-object mapping names its object by its label'
			);
			Assert.areEqual(
				'No_Such_Object__c',
				loadsByName.get('Mapping 1003'),
				'An object this org does not have can only be named as saved'
			);
		}
	}

	@IsTest
	static void theRealPermissionDecidesWhenNothingIsStated() {
		List<Import_Template__c> rows = templates(2);
		System.runAs(TestUsers.admin()) {
			insert rows;
			Test.startTest();
			List<DataManagerController.Mapping> forAdmin = DataManagerController.getMappings();
			Test.stopTest();

			Assert.areEqual(
				2,
				forAdmin.size(),
				'A person holding Manage BarnCRM Settings through the Admin permission set sees the mappings'
			);
		}
		System.runAs(TestUsers.standardUser('Unpermitted')) {
			Assert.isTrue(
				DataManagerController.getMappings().isEmpty(),
				'A person without the permission sees an empty card, not an error'
			);
		}
	}

	@IsTest
	static void aReaderWhoCannotSeeMappingsGetsAUserMessageNotAStackTrace() {
		System.runAs(TestUsers.admin()) {
			insert templates(1);
		}
		System.runAs(TestUsers.standardUser('Blocked')) {
			DataManagerController.permissionOverride = true;
			try {
				DataManagerController.getMappings();
				Assert.fail('A user without access to the mapping object is refused');
			} catch (AuraHandledException refused) {
				Assert.isFalse(String.isBlank(refused.getMessage()), 'The screen is given the reason to show');
			}
		}
	}

	@IsTest
	static void listsNothingForAPersonWhoCannotImport() {
		System.runAs(TestUsers.admin()) {
			insert templates(2);
			DataManagerController.permissionOverride = false;

			Test.startTest();
			List<DataManagerController.Mapping> mappings = DataManagerController.getMappings();
			Test.stopTest();

			Assert.areEqual(0, mappings.size(), 'Without Manage BarnCRM Settings the card is empty.');
		}
	}

	@IsTest
	static void namesTheFindToolStateKeyForThisNamespace() {
		System.runAs(TestUsers.admin()) {
			String key = DataManagerController.findToolStateKey();
			Assert.areEqual(
				NamespaceUtil.stateKey('tool'),
				key,
				'Find reads the key by its __tool suffix, whatever the prefix.'
			);
			Assert.isTrue(key.endsWith('__tool'), 'The key ends in __tool.');
		}
	}

	@IsTest
	static void saysWhetherOrgOptimizerIsInstalled() {
		System.runAs(TestUsers.admin()) {
			ModuleDetectionService.installedOverride.put(ModuleDetectionService.MODULE_ORG_OPTIMIZER, false);
			Assert.isFalse(DataManagerController.orgOptimizerInstalled(), 'No module, no card.');
			ModuleDetectionService.installedOverride.put(ModuleDetectionService.MODULE_ORG_OPTIMIZER, true);
			Assert.isTrue(DataManagerController.orgOptimizerInstalled(), 'Installed, the card shows.');
		}
	}

	/** Stands in for a module's tools on Data Manager. */
	private class OneTool implements ToolLinkProvider {
		public List<ToolLink> toolLinks(String page) {
			List<ToolLink> links = new List<ToolLink>();
			if (page == ToolLink.DATA_MANAGER) {
				links.add(
					new ToolLink('backup', 'Backup Sets', 'Saves.', 'standard:database', 'Archive_And_Backup', 'backup')
				);
			}
			return links;
		}
	}

	@IsTest
	static void listsTheToolsModulesAddToDataManager() {
		System.runAs(TestUsers.admin()) {
			ModuleExtensions.stubForTest(ToolLinkProvider.class, 'Example', new OneTool(), true);

			List<ToolLink> links = DataManagerController.getToolLinks();

			Assert.areEqual(1, links.size());
			Assert.areEqual('Archive_And_Backup', links[0].tabName);
			Assert.areEqual('backup', links[0].panel);
			Assert.areEqual(ToolLink.GROUP_FIND_CHANGE, links[0].groupName, 'Find and Change unless it says otherwise');
			Assert.areEqual(
				NamespaceUtil.stateKey('panel'),
				DataManagerController.panelStateKey(),
				'The page state key'
			);
		}
	}

	@IsTest
	static void backupRunsAreListedOnlyForSomeoneWhoMayRunBackups() {
		System.runAs(TestUsers.admin()) {
			insert as system new Import_Batch__c(
				Operation__c = DataJobs.OPERATION_BACKUP,
				Status__c = ImportBatchService.STATUS_COMPLETE,
				Committed_By__c = UserInfo.getUserId(),
				Operation_JSON__c = '{"version":1,"name":"Volunteers"}'
			);
			List<DataJobs.Run> runs = DataManagerController.getBackupRuns();
			Assert.areEqual(1, runs.size());
			Assert.areEqual('Volunteers', runs[0].detail);
		}
		User staff = TestUsers.standardUserWith('BackupRunsStaff', new List<String>{ 'BarnCRM_Find_And_Export' });
		System.runAs(staff) {
			Assert.isNull(DataManagerController.getBackupRuns(), 'Not an administrator');
		}
	}

	@IsTest
	static void jobRunsAreListedNewestFirstWithTheirKindAndAtMostTenOfEachKind() {
		System.runAs(TestUsers.admin()) {
			List<Merge_Journal__c> rows = new List<Merge_Journal__c>();
			for (Integer index = 0; index < DataManagerController.JOB_RUNS_SHOWN + 2; index++) {
				rows.add(
					new Merge_Journal__c(
						Kind__c = MergeRuleService.KIND_MERGE,
						Status__c = 'Merged',
						Merged_Name__c = 'Merged ' + index
					)
				);
			}
			Merge_Journal__c migration = new Merge_Journal__c(
				Kind__c = 'Migration',
				Status__c = 'In Progress',
				Processed__c = 40,
				Errors__c = 2
			);
			rows.add(migration);
			insert as system rows;
			Test.setCreatedDate(migration.Id, Datetime.now().addDays(1));

			Test.startTest();
			List<DataManagerController.JobRun> runs = DataManagerController.getJobRuns();
			Test.stopTest();

			Assert.areEqual(DataManagerController.JOB_RUNS_SHOWN + 1, runs.size(), 'Ten merges and the migration');
			DataManagerController.JobRun first = runs[0];
			Assert.areEqual(migration.Id, first.id, 'Newest first');
			Assert.areEqual('Migration', first.kind);
			Assert.isNotNull(first.kindLabel, 'The kind as the person reads it');
			Assert.isTrue(first.running, 'In Progress is still running');
			Assert.areEqual(40, first.processed);
			Assert.areEqual(2, first.errors);
			Assert.isNotNull(first.startedAt, 'Created date stands in for a run with no start');
			DataManagerController.JobRun merged = runs[1];
			Assert.areEqual(MergeRuleService.KIND_MERGE, merged.kind);
			Assert.isFalse(merged.running, 'A merge is done');
			Assert.isTrue(merged.detail.startsWith('Merged '), 'A merge names its record');
		}
	}

	@IsTest
	static void jobRunsAreNullForSomeoneWhoMayNotReadThem() {
		System.runAs(TestUsers.admin()) {
			insert as system new Merge_Journal__c(Kind__c = 'Migration', Status__c = 'Complete');
		}
		System.runAs(TestUsers.standardUser('NoJobRuns')) {
			List<DataManagerController.JobRun> runs = DataManagerController.getJobRuns();
			if (Schema.SObjectType.Merge_Journal__c.isAccessible()) {
				Assert.isNotNull(runs, 'A reader gets a list');
			} else {
				Assert.isNull(runs, 'Someone who may not read job runs gets none, not an error');
			}
		}
	}
}
