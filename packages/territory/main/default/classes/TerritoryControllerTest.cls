/**
 * The Territory Management page's server side: the page's data, a rule's count, starting a run
 * (one at a time) and undoing an Assign run from its Data job.
 */
@IsTest(testFor='ApexClass:TerritoryController')
private class TerritoryControllerTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Territory_Admin');
		TestUsers.adminWith('Territory_Staff');
	}

	@IsTest
	static void onlyTerritoryAdminReadsRunsAndUndoes() {
		System.runAs(TestUsers.adminWith('Territory_Staff')) {
			try {
				TerritoryController.getPage();
				Assert.fail('Territory Staff does not manage territories');
			} catch (AuraHandledException refused) {
				Assert.isNotNull(refused.getMessage(), 'The page is refused');
			}
			try {
				TerritoryController.undoRun(null);
				Assert.fail('Territory Staff does not undo runs');
			} catch (AuraHandledException refused) {
				Assert.isNotNull(refused.getMessage(), 'The undo is refused');
			}
		}
	}

	private static final String ALVAREZ = '{"version": 1, "conditions": [{"id": 1, "field": "LastName", "operator": "equals", "value": "Alvarez"}]}';

	private static Territory__c northWithRule() {
		Territory__c north = new Territory__c(
			Name = 'North',
			Priority__c = 10,
			Routing__c = TerritoryRouting.KEEP_OWNER
		);
		insert as user north;
		insert as user new Territory_Rule__c(
			Territory__c = north.Id,
			Applies_To__c = TerritoryRunBatch.KIND_PEOPLE,
			Filter_JSON__c = ALVAREZ,
			Active__c = true
		);
		return north;
	}

	@IsTest
	static void thePageListsTerritoriesAndCountsARule() {
		System.runAs(TestUsers.adminWith('Territory_Admin')) {
			northWithRule();
			insert as user new List<Contact>{
				TestDataFactory.person(new Contact(LastName = 'Alvarez')),
				TestDataFactory.person(new Contact(LastName = 'Brooks'))
			};

			Map<String, Object> page = TerritoryController.getPage();
			Integer counted = TerritoryController.countRule(TerritoryRunBatch.KIND_PEOPLE, ALVAREZ);

			List<Object> territories = (List<Object>) page.get('territories');
			Assert.areEqual(1, territories.size(), 'North');
			Map<String, Object> north = (Map<String, Object>) territories[0];
			Assert.areEqual(1, ((List<Object>) north.get('rules')).size(), 'With its rule');
			Assert.areEqual(false, page.get('busy'), 'Nothing running');
			Assert.areEqual(1, counted, 'One Alvarez');
			Assert.isNotNull(
				TerritoryController.countRule(TerritoryRunBatch.KIND_ORGANIZATIONS, null),
				'A kind counts without a filter'
			);
		}
	}

	@IsTest
	static void oneRunAtATimeAndAnAssignRunIsUndone() {
		System.runAs(TestUsers.adminWith('Territory_Admin')) {
			northWithRule();
			insert as user TestDataFactory.person(new Contact(LastName = 'Alvarez'));

			Test.startTest();
			Id runId = TerritoryController.startRun(TerritoryRunBatch.MODE_ASSIGN, false);
			try {
				TerritoryController.startRun(TerritoryRunBatch.MODE_PREVIEW, false);
				Assert.fail('A second run waits');
			} catch (AuraHandledException refused) {
				Assert.areEqual(BarnHelp.text('Territory', 'Territory_Error_Busy'), refused.getMessage(), 'Told why');
			}
			Test.stopTest();

			Assert.isNotNull(TerritoryController.undoRun(runId), 'The undo starts');
			Merge_Journal__c run = [
				SELECT Run_Id__c
				FROM Merge_Journal__c
				WHERE Id = :runId AND Kind__c = :TerritoryRunBatch.KIND
				WITH SYSTEM_MODE
			];
			Assert.areEqual(
				ImportBatchService.STATUS_UNDOING,
				[
					SELECT Status__c
					FROM Import_Batch__c
					WHERE Id = :run.Run_Id__c
					WITH SYSTEM_MODE
				]
				.Status__c,
				'The job is being undone'
			);
		}
	}

	@IsTest
	static void refusalsAreShownAsWritten() {
		System.runAs(TestUsers.adminWith('Territory_Admin')) {
			try {
				TerritoryController.startRun(TerritoryRunBatch.MODE_PREVIEW, false);
				Assert.fail('No rules, nothing to run');
			} catch (AuraHandledException refused) {
				Assert.areEqual(
					BarnHelp.text('Territory', 'Territory_Error_NothingToRun'),
					refused.getMessage(),
					'Told why'
				);
			}
			Merge_Journal__c preview = new Merge_Journal__c(
				Kind__c = TerritoryRunBatch.KIND,
				State_JSON__c = TerritoryRunBatch.stateJson(TerritoryRunBatch.MODE_PREVIEW, false),
				Status__c = TerritoryRunBatch.STATUS_DONE
			);
			insert as system preview;
			try {
				TerritoryController.undoRun(preview.Id);
				Assert.fail('A preview has nothing to undo');
			} catch (AuraHandledException refused) {
				Assert.areEqual(BarnHelp.text('Territory', 'Territory_Error_NoJob'), refused.getMessage(), 'Told why');
			}
		}
	}

	@IsTest
	static void thePageShowsMembersAndRunsWithTheirDataJobs() {
		System.runAs(TestUsers.adminWith('Territory_Admin')) {
			Territory__c north = northWithRule();
			insert as user new Territory_Member__c(
				Territory__c = north.Id,
				User__c = UserInfo.getUserId(),
				Capacity__c = 5
			);
			Import_Batch__c job = new Import_Batch__c(
				Operation__c = 'Update',
				Status__c = ImportBatchService.STATUS_COMPLETE
			);
			insert as system job;
			insert as system new List<Merge_Journal__c>{
				new Merge_Journal__c(
					Kind__c = TerritoryRunBatch.KIND,
					State_JSON__c = TerritoryRunBatch.stateJson(TerritoryRunBatch.MODE_ASSIGN, false),
					Status__c = TerritoryRunBatch.STATUS_DONE,
					Run_Id__c = job.Id
				),
				new Merge_Journal__c(
					Kind__c = TerritoryRunBatch.KIND,
					State_JSON__c = TerritoryRunBatch.stateJson(TerritoryRunBatch.MODE_PREVIEW, false),
					Status__c = TerritoryRunBatch.STATUS_DONE
				),
				// Another kind's row is never shown as a territory run.
				new Merge_Journal__c(Kind__c = 'Scan', Status__c = 'Done')
			};

			Map<String, Object> page = TerritoryController.getPage();

			Map<String, Object> shown = (Map<String, Object>) ((List<Object>) page.get('territories'))[0];
			List<Object> members = (List<Object>) shown.get('members');
			Assert.areEqual(1, members.size(), 'The member is listed');
			Map<String, Object> member = (Map<String, Object>) members[0];
			Assert.areEqual(UserInfo.getUserId(), member.get('userId'), 'Who it is');
			Assert.areEqual(true, member.get('userActive'), 'Active');
			Integer undoable = 0;
			List<Object> runs = (List<Object>) page.get('runs');
			Assert.areEqual(2, runs.size(), 'The two territory runs, and not the other kind of Run Log row');
			for (Object item : runs) {
				Map<String, Object> run = (Map<String, Object>) item;
				Assert.isNotNull(run.get('mode'), 'The mode is read back from the run');
				if (run.get('canUndo') == true) {
					undoable++;
					Assert.areEqual(ImportBatchService.STATUS_COMPLETE, run.get('jobStatus'), 'The job status is read');
				}
			}
			Assert.areEqual(1, undoable, 'Only the run with a finished Data job can be undone');
		}
	}

	@IsTest
	static void aRunNeedsAKnownModeAndARuleCountNeedsAKnownKind() {
		System.runAs(TestUsers.adminWith('Territory_Admin')) {
			northWithRule();
			try {
				TerritoryController.startRun('Other', false);
				Assert.fail('Only Preview and Assign run');
			} catch (AuraHandledException refused) {
				Assert.areEqual(
					BarnHelp.text('Territory', 'Territory_Error_NothingToRun'),
					refused.getMessage(),
					'Told why'
				);
			}
			try {
				TerritoryController.countRule('Widgets', null);
				Assert.fail('An unknown kind is not counted');
			} catch (AuraHandledException refused) {
				Assert.areEqual(
					BarnHelp.text('Territory', 'Territory_Error_NothingToRun'),
					refused.getMessage(),
					'Told why'
				);
			}
		}
	}
}
