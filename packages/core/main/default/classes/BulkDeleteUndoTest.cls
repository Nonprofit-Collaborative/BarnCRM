/**
 * Undoing a bulk delete: every record the job journaled comes back
 * from the Recycle Bin as the person, a record no longer there is reported as purged, one
 * somebody already restored is left alone, and the import undo's guards apply.
 *
 * The delete is driven through the job's own start query, so the one queued job a test may run
 * is the undo.
 *
 * No org has run these yet; they are written against the behaviour the classes document.
 */
@IsTest(testFor='ApexClass:BulkDeleteService, ApexClass:BulkDeleteBatch')
private class BulkDeleteUndoTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
		TestUsers.setupRunner();
	}

	private static final String VOLUNTEERS = JSON.serialize(
		new Map<String, Object>{
			'version' => 1,
			'object' => 'Contact',
			'fields' => new List<Object>{ 'LastName' },
			'filter' => new Map<String, Object>{
				'version' => 1,
				'conditions' => new List<Object>{
					new Map<String, Object>{
						'id' => 1,
						'field' => 'Title',
						'operator' => 'equals',
						'value' => 'Volunteer'
					}
				}
			}
		}
	);

	private static User deleter() {
		return TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Bulk_Delete' });
	}

	/** `count` volunteers, deleted by a bulk delete run now; returns the job's Id. */
	private static Id deleteVolunteers(Integer count) {
		DataProtectedFields.targetsOverride = new Map<String, Set<String>>();
		Account organization = TestDataFactory.organization(new Account(Name = 'Springfield Food Bank'));
		insert organization;
		List<Contact> people = new List<Contact>();
		for (Integer index = 0; index < count; index++) {
			people.add(
				TestDataFactory.person(
					new Contact(
						AccountId = organization.Id,
						LastName = 'Person ' + String.valueOf(index).leftPad(4, '0'),
						Title = 'Volunteer'
					)
				)
			);
		}
		insert people;
		Data_Job__c created = BulkDeleteService.createJob(BulkDeleteService.plan(VOLUNTEERS), count, count);
		BulkDeleteBatch job = new BulkDeleteBatch(created.Id);
		List<SObject> scope = new List<SObject>();
		Database.QueryLocatorIterator records = job.start(null).iterator();
		while (records.hasNext()) {
			scope.add(records.next());
		}
		job.execute(null, scope);
		job.finish(null);
		return created.Id;
	}

	private static Data_Job__c reread(Id jobId) {
		return [
			SELECT Status__c, Run_Log__c, Rows_Deleted__c
			FROM Data_Job__c
			WHERE Id = :jobId
			WITH SYSTEM_MODE
		];
	}

	@IsTest
	static void bringsBackTwoHundredAndReportsThePurgedAndTheAlreadyRestored() {
		System.runAs(TestUsers.admin()) {
			Id jobId;
			System.runAs(deleter()) {
				jobId = deleteVolunteers(200);
			}
			System.Assert.areEqual(200, reread(jobId).Rows_Deleted__c, reread(jobId).Run_Log__c);
			List<Contact> binned = [
				SELECT Id
				FROM Contact
				WHERE IsDeleted = TRUE
				ORDER BY Id
				LIMIT 2
				ALL ROWS
			];
			// Arranging one already restored and one purged is an administrator's work.
			System.runAs(TestUsers.setupRunner()) {
				undelete binned[0];
				Database.emptyRecycleBin(new List<Id>{ binned[1].Id });
			}

			Test.startTest();
			System.runAs(deleter()) {
				BulkDeleteService.UndoPreview preview = BulkDeleteService.undoPreview(jobId);
				System.Assert.isTrue(preview.allowed, 'Undo is allowed: ' + preview.reason);
				System.Assert.areEqual(200, preview.records, 'The records it deleted');
				BulkDeleteService.undo(jobId, preview.records);
				System.Assert.areEqual(ImportBatchService.STATUS_UNDOING, reread(jobId).Status__c, 'Latched');
			}
			Test.stopTest();

			System.Assert.areEqual(199, [SELECT COUNT() FROM Contact], 'All but the purged one');
			Data_Job__c done = reread(jobId);
			System.Assert.areEqual(ImportBatchService.STATUS_UNDONE, done.Status__c, done.Run_Log__c);
			System.Assert.isTrue(done.Run_Log__c.contains('198 brought back'), done.Run_Log__c);
			List<Map<String, Object>> undone = new List<Map<String, Object>>();
			for (Import_Journal__c page : [
				SELECT Entries_JSON__c
				FROM Import_Journal__c
				WHERE Data_Job__c = :jobId AND Phase__c = :ImportJournalService.PHASE_UNDO
			]) {
				undone.addAll(ImportJournalService.entries(page));
			}
			System.Assert.areEqual(1, undone.size(), 'Only the purged record is journaled');
			System.Assert.areEqual(ImportJournalService.ACTION_NOT_RESTORED, undone[0].get('action'));
			System.Assert.areEqual(String.valueOf(binned[1].Id), undone[0].get('id'));
			System.Assert.areEqual(BarnHelp.text('Core', 'Core_BulkDelete_UndoPurged'), undone[0].get('reason'));
		}
	}

	/**
	 * With Delete Empty Households on, deleting each household's only member still keeps the
	 * household: deleting it would purge the person from the Recycle Bin. The undo
	 * brings the people back into their households.
	 */
	@IsTest
	static void householdsEmptiedByTheDeleteAreKeptAndGetTheirPeopleBack() {
		System.runAs(TestUsers.admin()) {
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			DataProtectedFields.targetsOverride = new Map<String, Set<String>>();
			List<Account> households = new List<Account>();
			for (Integer index = 0; index < 200; index++) {
				households.add(HouseholdTestDataFactory.newHousehold('Tidied ' + index));
			}
			Database.insert(households, AccessLevel.SYSTEM_MODE);
			List<Contact> people = new List<Contact>();
			for (Integer index = 0; index < 200; index++) {
				people.add(
					TestDataFactory.person(
						new Contact(AccountId = households[index].Id, LastName = 'Tidied ' + index, Title = 'Volunteer')
					)
				);
			}
			insert people;
			Id jobId;
			System.runAs(deleter()) {
				Data_Job__c created = BulkDeleteService.createJob(BulkDeleteService.plan(VOLUNTEERS), 200, 200);
				jobId = created.Id;
				BulkDeleteBatch job = new BulkDeleteBatch(created.Id);
				List<SObject> scope = new List<SObject>();
				Database.QueryLocatorIterator records = job.start(null).iterator();
				while (records.hasNext()) {
					scope.add(records.next());
				}
				job.execute(null, scope);
				job.finish(null);
			}
			System.Assert.areEqual(
				200,
				[SELECT COUNT() FROM Account WHERE Id IN :households AND Member_Count__c = 0],
				'The emptied households are kept, with nobody in them'
			);

			Test.startTest();
			System.runAs(deleter()) {
				BulkDeleteService.undo(jobId, 200);
			}
			Test.stopTest();

			System.Assert.areEqual(
				200,
				[SELECT COUNT() FROM Contact WHERE AccountId IN :households],
				reread(jobId).Run_Log__c
			);
			System.Assert.areEqual(
				200,
				[SELECT COUNT() FROM Account WHERE Id IN :households AND Member_Count__c = 1],
				'Each household has its person back'
			);
		}
	}

	/**
	 * A household somebody else deleted after the bulk delete, and emptied from the Recycle Bin,
	 * cannot come back with its person: the undo says so in the Error Log.
	 */
	@IsTest
	static void aHouseholdThatCannotComeBackIsLogged() {
		System.runAs(TestUsers.admin()) {
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			DataProtectedFields.targetsOverride = new Map<String, Set<String>>();
			Account household = HouseholdTestDataFactory.newHousehold('The Purged Family');
			Database.insert(household, AccessLevel.SYSTEM_MODE);
			insert TestDataFactory.person(
				new Contact(AccountId = household.Id, LastName = 'Purged', Title = 'Volunteer')
			);
			Id jobId;
			System.runAs(deleter()) {
				Data_Job__c created = BulkDeleteService.createJob(BulkDeleteService.plan(VOLUNTEERS), 1, 1);
				jobId = created.Id;
				BulkDeleteBatch job = new BulkDeleteBatch(created.Id);
				List<SObject> scope = new List<SObject>();
				Database.QueryLocatorIterator records = job.start(null).iterator();
				while (records.hasNext()) {
					scope.add(records.next());
				}
				job.execute(null, scope);
				job.finish(null);
			}
			// Arranging a household deleted and purged by somebody else is an administrator's work.
			System.runAs(TestUsers.setupRunner()) {
				delete new Account(Id = household.Id);
				Database.emptyRecycleBin(new List<Id>{ household.Id });
			}

			Test.startTest();
			System.runAs(deleter()) {
				BulkDeleteService.undo(jobId, 1);
			}
			Test.stopTest();

			List<Error_Log__c> logged = [
				SELECT Message__c, Record_Reference__c
				FROM Error_Log__c
				WHERE Context__c = 'BulkDeleteUndoBatch.restoreTidiedHouseholds'
				WITH SYSTEM_MODE
			];
			System.Assert.areEqual(1, logged.size(), 'The household that did not come back is logged');
			System.Assert.areEqual(String.valueOf(household.Id), logged[0].Record_Reference__c);
			System.Assert.isTrue(logged[0].Message__c.contains(String.valueOf(household.Id)), logged[0].Message__c);
		}
	}

	@IsTest
	static void refusesAWrongCountASecondUndoAndAClosedWindow() {
		System.runAs(TestUsers.admin()) {
			Id jobId;
			System.runAs(deleter()) {
				jobId = deleteVolunteers(20);
				try {
					BulkDeleteService.undo(jobId, 19);
					System.Assert.fail('A different count');
				} catch (BulkDeleteService.BulkDeleteException expected) {
					System.Assert.isTrue(expected.getMessage().contains('20'), 'Names the count');
				}
			}
			update new Data_Job__c(Id = jobId, Status__c = ImportBatchService.STATUS_UNDONE);
			System.Assert.isFalse(BulkDeleteService.undoPreview(jobId).allowed, 'Once only');
			update new Data_Job__c(
				Id = jobId,
				Status__c = ImportBatchService.STATUS_COMPLETE,
				Undo_Deadline__c = Datetime.now().addMinutes(-1)
			);
			BulkDeleteService.UndoPreview closed = BulkDeleteService.undoPreview(jobId);
			System.Assert.isFalse(closed.allowed, 'Past the deadline');
			System.Assert.isTrue(String.isNotBlank(closed.reason), 'Says why');
			System.Assert.areEqual(0, [SELECT COUNT() FROM Contact], 'Nothing brought back');
		}
	}

	@IsTest
	static void aJobThatIsNotABulkDeleteIsNotFound() {
		System.runAs(TestUsers.admin()) {
			Data_Job__c updateJob = new Data_Job__c(
				Operation__c = BulkUpdateService.OPERATION_UPDATE,
				Status__c = ImportBatchService.STATUS_COMPLETE,
				Is_Dry_Run__c = false,
				Completed_At__c = Datetime.now(),
				Undo_Deadline__c = Datetime.now().addDays(1)
			);
			// A job row is the service's to write, not an admin's.
			insert as system updateJob;
			BulkDeleteService.UndoPreview preview = BulkDeleteService.undoPreview(updateJob.Id);
			System.Assert.isFalse(preview.allowed, 'Refused');
			System.Assert.areEqual(BarnHelp.text('Core', 'Core_BulkDelete_ErrorNotBulkDelete'), preview.reason);
		}
	}

	/** The import undo would mark a bulk delete Undone and bring nothing back, so it refuses. */
	@IsTest
	static void theImportUndoRefusesABulkDelete() {
		System.runAs(TestUsers.admin()) {
			Id jobId;
			System.runAs(deleter()) {
				jobId = deleteVolunteers(5);
			}
			ImportUndoService.Preview preview = ImportUndoService.preview(jobId);
			System.Assert.isFalse(preview.allowed, 'Refused');
			System.Assert.areEqual(BarnHelp.text('Core', 'Core_Import_UndoErrorBulkDelete'), preview.reason);
			try {
				ImportUndoService.start(jobId, 0);
				System.Assert.fail('Refused');
			} catch (ImportException expected) {
				System.Assert.areEqual(BarnHelp.text('Core', 'Core_Import_UndoErrorBulkDelete'), expected.getMessage());
			}
			System.Assert.areEqual(ImportBatchService.STATUS_COMPLETE, reread(jobId).Status__c, 'Not marked Undone');
			System.Assert.isTrue(BulkDeleteService.undoPreview(jobId).allowed, 'Still undoable');
		}
	}
}
