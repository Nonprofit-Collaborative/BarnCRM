/**
 * The Auto-Merge area's server side: permission checks, a background run through
 * AutoMergeJob, the Recent Runs list, and undo of a run.
 */
@IsTest(testFor='ApexClass:AutoMergeController')
private class AutoMergeControllerTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Duplicate_Manager' });
	}

	/**
	 * The administrator these tests run as: BarnCRM Admin and the Duplicate Manager add-on, which
	 * gives the duplicate record sets. No role carries them, and a packaged set carries no
	 * standard object access, so TestUsers gives the access the add-on declares.
	 */
	private static User reviewer() {
		return TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Duplicate_Manager' });
	}

	private static List<Contact> twins(String firstName, Integer pairs) {
		List<Contact> people = new List<Contact>();
		for (Integer i = 0; i < pairs; i++) {
			String email = firstName.toLowerCase() + i + '@example.org';
			people.add(
				TestDataFactory.person(new Contact(FirstName = firstName + i, LastName = 'Automerge', Email = email))
			);
			people.add(
				TestDataFactory.person(new Contact(FirstName = firstName + i, LastName = 'Automerge', Email = email))
			);
		}
		Database.DMLOptions options = new Database.DMLOptions();
		options.DuplicateRuleHeader.allowSave = true;
		Database.insert(people, options, AccessLevel.SYSTEM_MODE);
		AutoMergeService.pairsForTest = new List<List<Id>>();
		for (Integer i = 0; i < people.size(); i += 2) {
			AutoMergeService.pairsForTest.add(new List<Id>{ people[i].Id, people[i + 1].Id });
		}
		return people;
	}

	private static Boolean canReviewSuggestions() {
		return Schema.SObjectType.DuplicateRecordSet.isAccessible() &&
			Schema.SObjectType.DuplicateRecordSet.isDeletable() &&
			Schema.SObjectType.DuplicateRecordItem.isAccessible();
	}

	@IsTest
	static void withoutManageSettingsEverythingIsRefused() {
		System.runAs(TestUsers.standardUser('Automergeless')) {
			for (Integer action = 0; action < 4; action++) {
				try {
					if (action == 0) {
						AutoMergeController.getView();
					} else if (action == 1) {
						AutoMergeController.preview();
					} else if (action == 2) {
						AutoMergeController.startRun();
					} else {
						AutoMergeController.undoRun('run');
					}
					Assert.fail('Action ' + action + ' is refused.');
				} catch (AuraHandledException expected) {
					Assert.areEqual(
						BarnHelp.text('Core', 'Core_Duplicates_ErrorPermissionRequired'),
						expected.getMessage()
					);
				}
			}
		}
	}

	@IsTest
	static void aRunMergesInTheBackgroundAndIsListed() {
		System.runAs(reviewer()) {
			List<Contact> people = twins('Run', 3);
			if (!canReviewSuggestions()) {
				// Skipped: duplicate record sets are licensed to Sales and Service Cloud only.
				try {
					AutoMergeController.preview();
					Assert.fail('Without Duplicate Manager access a preview is refused.');
				} catch (AuraHandledException expected) {
					Assert.areEqual(
						BarnHelp.text('Core', 'Core_Duplicates_ErrorNoSuggestionAccess'),
						expected.getMessage()
					);
				}
				return;
			}

			AutoMergeController.PreviewView preview = AutoMergeController.preview();
			Assert.areEqual(3, preview.total);
			Assert.areEqual(AutoMergeService.NAME_AND_EMAIL, preview.exactRule);

			Test.startTest();
			AutoMergeController.startRun();
			Test.stopTest();

			Assert.areEqual(3, [SELECT COUNT() FROM Contact WHERE Id IN :people WITH SYSTEM_MODE]);
			AutoMergeController.PanelView view = AutoMergeController.getView();
			Assert.areEqual(1, view.runs.size());
			Assert.areEqual(3, view.runs[0].merged);
			Assert.isTrue(view.runs[0].canUndo);
			Assert.isFalse(view.running);
		}
	}

	@IsTest
	static void undoRunRestoresTheRunInTheBackground() {
		System.runAs(reviewer()) {
			List<Contact> people = twins('Undo', 2);
			AutoMergeService.mergeAll(AutoMergeService.candidates(), 'run-undo');
			Assert.areEqual(2, [SELECT COUNT() FROM Contact WHERE Id IN :people WITH SYSTEM_MODE]);

			Test.startTest();
			AutoMergeController.undoRun('run-undo');
			Test.stopTest();

			Assert.areEqual(4, [SELECT COUNT() FROM Contact WHERE Id IN :people WITH SYSTEM_MODE]);
			AutoMergeController.PanelView view = AutoMergeController.getView();
			Assert.areEqual(
				2,
				view.runs[0].undone,
				'Both undone, with nothing left to note: ' + String.join(view.runs[0].notes, ' | ')
			);
			Assert.isFalse(view.runs[0].canUndo, 'Nothing is left to undo.');
			try {
				AutoMergeController.undoRun('run-undo');
				Assert.fail('A run undone already is refused.');
			} catch (AuraHandledException expected) {
				Assert.areEqual(BarnHelp.text('AdminData', 'Core_AutoMerge_ErrorNoUndo'), expected.getMessage());
			}
		}
	}

	@IsTest
	static void aRunWithNothingToMergeIsRefused() {
		System.runAs(reviewer()) {
			AutoMergeService.pairsForTest = new List<List<Id>>();
			if (!canReviewSuggestions()) {
				// Skipped: duplicate record sets are licensed to Sales and Service Cloud only.
				return;
			}
			try {
				AutoMergeController.startRun();
				Assert.fail('Nothing to merge is refused.');
			} catch (AuraHandledException expected) {
				Assert.areEqual(BarnHelp.text('AdminData', 'Core_AutoMerge_ErrorNothing'), expected.getMessage());
			}
		}
	}

	@IsTest
	static void theJobCountsWhatItMergedAndSkipped() {
		System.runAs(reviewer()) {
			twins('Job', 2);
			List<String> refs = new List<String>();
			for (AutoMergeService.Candidate pair : AutoMergeService.candidates()) {
				refs.add(pair.ref);
			}
			refs.add(refs[0]);

			Test.startTest();
			AutoMergeJob.startMerge(refs);
			Test.stopTest();

			Error_Log__c summary = [
				SELECT Message__c
				FROM Error_Log__c
				WHERE Context__c = :AutoMergeJob.LOG_CONTEXT
				WITH SYSTEM_MODE
				ORDER BY CreatedDate DESC
				LIMIT 1
			];
			Assert.isTrue(summary.Message__c.contains('2 pairs merged, 1 skipped'), summary.Message__c);
		}
	}

	/** Records the people a run kept, as a module that finishes its upkeep once would be told. */
	private class RecordingUpkeep implements PersonMergeExtension {
		private final List<Set<Id>> calls = new List<Set<Id>>();

		public void afterMergeRun(Set<Id> survivorIds) {
			calls.add(survivorIds);
		}
	}

	@IsTest
	static void theEndOfARunTellsTheModulesOnceWhomItKept() {
		System.runAs(reviewer()) {
			twins('Kept', 2);
			RecordingUpkeep upkeep = new RecordingUpkeep();
			ModuleExtensions.stubForTest(PersonMergeExtension.class, 'Giving', upkeep, true);
			Set<Id> kept = new Set<Id>();
			List<String> refs = new List<String>();
			for (AutoMergeService.Candidate pair : AutoMergeService.candidates()) {
				kept.add(pair.survivorId);
				refs.add(pair.ref);
			}
			AutoMergeJob job = new AutoMergeJob(false, refs, 'run');

			Test.startTest();
			job.execute(null, new List<String>{ refs[0] });
			job.execute(null, new List<String>{ refs[1] });
			Assert.isTrue(upkeep.calls.isEmpty(), 'Nothing is asked for while the run goes on');
			Assert.isFalse(PersonMergeRun.isUnderWay(), 'Each part of the run ends what it started');
			job.finish(null);
			new AutoMergeJob(true, new List<String>(), 'run').finish(null);
			Test.stopTest();

			Assert.areEqual(new List<Set<Id>>{ kept }, upkeep.calls, 'Once, with everyone kept, and not for an undo');
		}
	}

	/** A run the platform stopped part way says so, in the bell and in the Error Log. */
	@IsTest
	static void aRunThePlatformStoppedPartWaySaysSo() {
		System.runAs(reviewer()) {
			SettingsService.setForTest('Job_Notifications__c', true);
			AutoMergeJob.jobErrorsForTest = 1;

			new AutoMergeJob(false, new List<String>(), 'run').finish(null);
			// The Error Log is written through a platform event: delivered before it is read.
			Test.getEventBus().deliver();

			List<JobNotifier.Notice> sent = JobNotifier.sentNotices();
			Assert.areEqual(1, sent.size(), 'One notification');
			Assert.isTrue(sent[0].title.contains(System.Label.Core_AutoMerge_RunNotice), sent[0].title);
			Error_Log__c summary = [
				SELECT Message__c
				FROM Error_Log__c
				WHERE Context__c = :AutoMergeJob.LOG_CONTEXT
				WITH SYSTEM_MODE
				ORDER BY CreatedDate DESC
				LIMIT 1
			];
			String partStopped = BarnHelp.text('Core', 'Core_DataJobs_PartStopped');
			Assert.isTrue(summary.Message__c.endsWith(partStopped), summary.Message__c);
		}
	}
}
