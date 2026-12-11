/**
 * Archive by Query: the records saved to Files first, every
 * readable field headed by API name; the delete only of records the file holds that still
 * match and have not changed since the file was started; the Recycle Bin emptied only after the second typed count, and then no undo; and
 * nothing deleted when the file was not saved.
 *
 * A test runs one queued job at Test.stopTest, so the export and the delete it starts from its
 * finish are tested apart: the delete runs on a job made with the same definition.
 */
@IsTest(
	testFor='ApexClass:BulkDeleteService, ApexClass:BulkDeleteBatch, ApexClass:FindExportBatch, ApexClass:BulkDeleteController'
)
private class ArchiveByQueryTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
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

	/** `volunteers` contacts titled Volunteer and one titled Staff. */
	private static void makePeople(Integer volunteers) {
		DataProtectedFields.targetsOverride = new Map<String, Set<String>>();
		List<Contact> people = new List<Contact>{
			TestDataFactory.person(new Contact(LastName = 'Staff Person', Title = 'Staff'))
		};
		for (Integer index = 0; index < volunteers; index++) {
			people.add(TestDataFactory.person(new Contact(LastName = 'Archived ' + index, Title = 'Volunteer')));
		}
		insert people;
	}

	private static User deleter() {
		return TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Bulk_Delete' });
	}

	private static Data_Job__c reread(Id jobId) {
		return [
			SELECT Status__c, Operation_JSON__c, Rows_Deleted__c, Run_Log__c, Job_Id__c
			FROM Data_Job__c
			WHERE Id = :jobId
			WITH SYSTEM_MODE
		];
	}

	/** A bulk delete job with an archive's definition, as the export's finish leaves it. */
	private static Data_Job__c archiveJob(Datetime notChangedAfter, Boolean emptyBin) {
		BulkDeleteService.Plan checked = BulkDeleteService.plan(VOLUNTEERS);
		checked.notChangedAfter = notChangedAfter;
		checked.emptyRecycleBin = emptyBin;
		return BulkDeleteService.createJob(checked, 3, 3);
	}

	/** Journals these records as the archive's file, as its export does. */
	private static void inFile(Id jobId, List<Contact> people) {
		List<Map<String, Object>> entries = new List<Map<String, Object>>();
		for (Contact person : people) {
			entries.add(
				new Map<String, Object>{
					'action' => ImportJournalService.PHASE_ARCHIVED,
					'object' => 'Contact',
					'id' => String.valueOf(person.Id)
				}
			);
		}
		System.Assert.isTrue(ImportJournalService.write(jobId, ImportJournalService.PHASE_ARCHIVED, entries));
	}

	private static List<Contact> volunteers() {
		return [SELECT Id FROM Contact WHERE Title = 'Volunteer' ORDER BY Id];
	}

	@IsTest
	static void savesEveryReadableFieldToFilesBeforeDeleting() {
		System.runAs(TestUsers.admin()) {
			makePeople(3);
			Data_Job__c job;
			Test.startTest();
			System.runAs(deleter()) {
				job = BulkDeleteService.startArchive(VOLUNTEERS, 3, null);
				System.Assert.isNotNull(job.Job_Id__c, 'The export is the job until the delete');
				System.Assert.areEqual(4, [SELECT COUNT() FROM Contact], 'Nothing is deleted before the file is saved');
			}
			Test.stopTest();

			job = reread(job.Id);
			// The file is the deleter's: a file is read by those it is shared with, even in system mode.
			ContentVersion file;
			System.runAs(deleter()) {
				file = [
					SELECT Title, VersionData
					FROM ContentVersion
					WHERE Title LIKE 'Contact-%-part-1'
					WITH SYSTEM_MODE
					LIMIT 1
				];
			}
			List<String> lines = file.VersionData.toString().split('\r\n');
			System.Assert.areEqual(4, lines.size(), 'A heading row and the three records');
			List<String> heading = lines[0].substring(1).split(',');
			System.Assert.areEqual('Id', heading[0], 'Id first');
			System.Assert.isTrue(heading.contains('LastName'), 'Headed by API name: ' + lines[0]);
			System.Assert.isTrue(heading.contains('Title'), 'Every readable field, not the query');
			System.Assert.isFalse(file.VersionData.toString().contains('Staff Person'), 'Only the matching records');
			System.Assert.isTrue(job.Run_Log__c.contains(file.Title), 'The run log names the file: ' + job.Run_Log__c);
			System.Assert.isTrue(
				job.Operation_JSON__c.contains('"notChangedAfter"'),
				'The delete keeps only records not changed since the file started'
			);
			System.Assert.areEqual(
				3,
				ImportJournalService.entryCount(job.Id, ImportJournalService.PHASE_ARCHIVED),
				'Each record written to the file is journaled for the delete'
			);
		}
	}

	/**
	 * A record that starts to match after the export (here the lowest Id, standing for a
	 * case that crossed a "more than 365 days ago" boundary) is not in the file and is never
	 * deleted, though the count still agrees because an exported record stopped matching.
	 */
	@IsTest
	static void deletesOnlyTheRecordsTheFileHolds() {
		System.runAs(TestUsers.admin()) {
			makePeople(3);
			List<Contact> matching = volunteers();
			Contact edited = [SELECT Id FROM Contact WHERE Title = 'Staff'];
			Data_Job__c job;
			System.runAs(deleter()) {
				job = archiveJob(Datetime.now().addMinutes(5), false);
				// The file held two of today's matches and one record edited out of the match since.
				inFile(job.Id, new List<Contact>{ matching[1], matching[2], edited });
			}
			Test.startTest();
			System.runAs(deleter()) {
				BulkDeleteService.afterArchiveExport(job.Id, false, 3, 'Contact-file-part-1');
			}
			Test.stopTest();
			job = reread(job.Id);

			System.Assert.areEqual(2, job.Rows_Deleted__c, job.Run_Log__c);
			Set<Id> left = new Map<Id, Contact>([SELECT Id FROM Contact]).keySet();
			System.Assert.isTrue(left.contains(matching[0].Id), 'A match not in the file is never deleted');
			System.Assert.isTrue(left.contains(edited.Id), 'A record in the file that no longer matches is kept');
			System.Assert.areEqual(2, left.size(), 'Only the two records in the file that still match are deleted');
		}
	}

	/** A bulk delete that is not an archive still takes its records from the query. */
	@IsTest
	static void aBulkDeleteThatIsNotAnArchiveStillReadsTheQuery() {
		System.runAs(TestUsers.admin()) {
			makePeople(3);
			Data_Job__c job;
			Test.startTest();
			System.runAs(deleter()) {
				job = BulkDeleteService.start(VOLUNTEERS, 3);
			}
			Test.stopTest();
			job = reread(job.Id);

			System.Assert.areEqual(3, job.Rows_Deleted__c, job.Run_Log__c);
			System.Assert.areEqual(0, volunteers().size(), 'Every match is deleted');
			System.Assert.areEqual(
				0,
				ImportJournalService.entryCount(job.Id, ImportJournalService.PHASE_ARCHIVED),
				'Nothing journaled as a file'
			);
		}
	}

	@IsTest
	static void deletesOnlyRecordsNotChangedSinceTheFileStarted() {
		System.runAs(TestUsers.admin()) {
			makePeople(3);
			Data_Job__c kept;
			System.runAs(deleter()) {
				kept = archiveJob(Datetime.now().addDays(-1), false);
				inFile(kept.Id, volunteers());
			}
			Test.startTest();
			System.runAs(deleter()) {
				BulkDeleteService.afterArchiveExport(kept.Id, false, 3, 'Contact-file-part-1');
			}
			Test.stopTest();
			kept = reread(kept.Id);

			System.Assert.areEqual(0, kept.Rows_Deleted__c, kept.Run_Log__c);
			System.Assert.areEqual(
				4,
				[SELECT COUNT() FROM Contact],
				'Every record changed after the file started is left alone'
			);
		}
	}

	@IsTest
	static void emptiesTheRecycleBinOnlyWhenAskedAndThenRefusesUndo() {
		System.runAs(TestUsers.admin()) {
			makePeople(3);
			Data_Job__c job;
			System.runAs(deleter()) {
				job = archiveJob(Datetime.now().addMinutes(5), true);
				inFile(job.Id, volunteers());
			}
			Test.startTest();
			System.runAs(deleter()) {
				BulkDeleteService.afterArchiveExport(job.Id, false, 3, 'Contact-file-part-1');
			}
			Test.stopTest();
			job = reread(job.Id);

			System.Assert.areEqual(3, job.Rows_Deleted__c, job.Run_Log__c);
			// In a test an emptied record still answers ALL ROWS, so emptied is proved by the
			// deleter no longer being able to undelete any of them.
			System.runAs(deleter()) {
				List<Contact> binned = [SELECT Id FROM Contact WHERE IsDeleted = TRUE ALL ROWS];
				System.Assert.areEqual(3, binned.size(), 'The three deleted records');
				for (Database.UndeleteResult result : Database.undelete(binned, false)) {
					System.Assert.isFalse(result.isSuccess(), 'Emptied from the Recycle Bin');
				}
			}
			System.Assert.isTrue(
				job.Run_Log__c.contains(
					String.format(BarnHelp.text('Core', 'Core_Archive_LogEmptied'), new List<Object>{ '3', '0' })
				),
				job.Run_Log__c
			);
			System.runAs(deleter()) {
				BulkDeleteService.UndoPreview undo = BulkDeleteService.undoPreview(job.Id);
				System.Assert.isFalse(undo.allowed, 'Nothing left to undelete');
				System.Assert.areEqual(BarnHelp.text('Core', 'Core_Archive_UndoEmptied'), undo.reason);
			}
		}
	}

	@IsTest
	static void deletesNothingWhenTheFileWasNotSaved() {
		System.runAs(TestUsers.admin()) {
			makePeople(3);
			Data_Job__c job;
			System.runAs(deleter()) {
				job = archiveJob(Datetime.now().addMinutes(5), false);
			}
			Test.startTest();
			System.runAs(deleter()) {
				BulkDeleteService.afterArchiveExport(job.Id, true, 2, 'Contact-file-part-1');
			}
			Test.stopTest();
			job = reread(job.Id);

			System.Assert.areEqual(ImportBatchService.STATUS_FAILED, job.Status__c);
			System.Assert.isTrue(
				job.Run_Log__c.contains(BarnHelp.text('Core', 'Core_Archive_LogNoFile')),
				job.Run_Log__c
			);
			System.Assert.areEqual(4, [SELECT COUNT() FROM Contact], 'Nothing deleted');
		}
	}

	@IsTest
	static void refusesAnEmptyRequestWithoutTheSameSecondCount() {
		System.runAs(TestUsers.admin()) {
			makePeople(3);
			Test.startTest();
			System.runAs(deleter()) {
				try {
					BulkDeleteController.startArchive(VOLUNTEERS, 3, 2, null);
					System.Assert.fail('A different second count must be refused');
				} catch (AuraHandledException refused) {
					System.Assert.areEqual(
						BarnHelp.text('Core', 'Core_Archive_ErrorEmptyConfirm'),
						refused.getMessage()
					);
				}
			}
			System.runAs(TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN })) {
				try {
					BulkDeleteController.startArchive(VOLUNTEERS, 3, null, null);
					System.Assert.fail('Archive needs Bulk Delete Records');
				} catch (AuraHandledException refused) {
					System.Assert.isNotNull(refused.getMessage());
				}
			}
			Test.stopTest();
			System.Assert.areEqual(0, [SELECT COUNT() FROM Data_Job__c], 'No job started');
			System.Assert.areEqual(4, [SELECT COUNT() FROM Contact]);
		}
	}

	/**
	 * The related records the delete takes with each record (a board's seats, under it by a
	 * master-detail link) are saved too, in a file of their own, before anything is deleted.
	 */
	@IsTest
	static void savesTheRelatedRecordsTheDeleteTakesInAFileOfTheirOwn() {
		DataProtectedFields.targetsOverride = new Map<String, Set<String>>();
		User archiver = TestUsers.withPermissionSets(
			new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Bulk_Delete', 'Governance_Hub_Admin' }
		);
		System.runAs(archiver) {
			Board__c board = new Board__c(Name = 'Archive Test Board', Type__c = 'Board', Status__c = 'Active');
			insert as user board;
			List<Contact> people = new List<Contact>{
				TestDataFactory.person(new Contact(FirstName = 'Ada', LastName = 'Seat')),
				TestDataFactory.person(new Contact(FirstName = 'Bo', LastName = 'Seat'))
			};
			insert as user people;
			List<Board_Member__c> seats = new List<Board_Member__c>();
			for (Contact person : people) {
				seats.add(
					new Board_Member__c(
						Board__c = board.Id,
						Person__c = person.Id,
						Role__c = 'Member',
						Term_Start__c = Date.today().addYears(-1),
						Term_End__c = Date.today().addYears(2)
					)
				);
			}
			insert as user seats;
			String boards = JSON.serialize(
				new Map<String, Object>{
					'version' => 1,
					'object' => String.valueOf(Board__c.SObjectType),
					'fields' => new List<Object>{ 'Name' },
					'filter' => new Map<String, Object>{
						'version' => 1,
						'conditions' => new List<Object>{
							new Map<String, Object>{
								'id' => 1,
								'field' => 'Name',
								'operator' => 'equals',
								'value' => 'Archive Test Board'
							}
						}
					}
				}
			);

			Test.startTest();
			Data_Job__c job = BulkDeleteService.startArchive(boards, 1, null);
			Test.stopTest();

			List<ContentVersion> seatFiles = [
				SELECT Title, VersionData
				FROM ContentVersion
				WHERE Title LIKE '%Board_Member__c.%'
				WITH SYSTEM_MODE
			];
			System.Assert.areEqual(1, seatFiles.size(), 'The seats have a file of their own');
			String boardFilePattern = String.valueOf(Board__c.SObjectType) + '-%';
			List<ContentVersion> boardFiles = [
				SELECT Title
				FROM ContentVersion
				WHERE Title LIKE :boardFilePattern
				WITH SYSTEM_MODE
			];
			System.Assert.areEqual(1, boardFiles.size(), 'The board has its own file');
			System.Assert.isTrue(
				boardFiles[0].Title.endsWith('-part-1'),
				'The records are part 1 though their related records were written first: ' + boardFiles[0].Title
			);
			System.Assert.isTrue(
				reread(job.Id).Run_Log__c.contains(boardFiles[0].Title),
				'The run log names the file the records are in: ' + reread(job.Id).Run_Log__c
			);
			System.Assert.areEqual(
				3,
				seatFiles[0].VersionData.toString().split('\r\n').size(),
				'A heading row and both seats'
			);
			System.Assert.areEqual(
				1,
				ImportJournalService.entryCount(job.Id, ImportJournalService.PHASE_ARCHIVED),
				'Only the board is journaled for the delete; its seats go with it'
			);
		}
	}
}
