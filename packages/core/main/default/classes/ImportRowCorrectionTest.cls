/**
 * Correcting a rejected import row on screen and retrying it in place:
 * the corrections sit beside the untouched file values, a retry runs the import's own commit
 * path over only those rows and tags what it creates with the import, and every refusal says
 * why. The bulk test retries 251 corrected rows.
 *
 * A test may start one batch job, so a retry of many rows is driven through the processor
 * itself, in chunks, the way the platform would.
 */
@IsTest(testFor='ApexClass:ImportRowCorrectionController, ApexClass:ImportBatchService, ApexClass:ImportProcessorBatch')
private class ImportRowCorrectionTest {
	private static final Integer FILE_ROWS = 502;
	/** Every other row of the file has no last name, so 251 rows are rejected. */
	private static final Integer REJECTS = 251;
	private static final Integer CHUNK_ROWS = 200;
	/**
	 * The setup's chunks: two, not three. The tests here run out of queries after a dozen of
	 * their own once modules add automation to the people the setup imports, so the
	 * setup's cost reaches them; a chunk costs about the same whatever its size.
	 */
	private static final Integer SETUP_CHUNK_ROWS = FILE_ROWS / 2;

	/** A committed import with 251 rejected rows, built once, as the admin each test runs as. */
	// A store value lasts one transaction, so every test method's transaction sets the settings.
	static {
		TestDataFactory.defaultSettings();
	}

	@TestSetup
	static void setUp() {
		// The second import user, created once for the class.
		TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Staff' });
		System.runAs(TestUsers.admin()) {
			TestDataFactory.defaultSettings();
			Import_Template__c template = ImportTestDataFactory.template(
				ImportTestDataFactory.donorMapping(),
				ImportTemplateService.RULE_EMAIL
			);
			Data_Job__c batch = ImportTestDataFactory.batch(template);
			List<Map<String, String>> values = new List<Map<String, String>>();
			for (Integer i = 0; i < FILE_ROWS; i++) {
				values.add(
					ImportTestDataFactory.donorRow(
						'Person' + i,
						Math.mod(i, 2) == 0 ? '' : 'Surname' + i,
						'fix' + i + '@example.org',
						null
					)
				);
			}
			ImportTestDataFactory.rows(batch, values);
			ImportBatchService.beginPass(batch.Id);
			update new Data_Job__c(
				Id = batch.Id,
				Status__c = ImportBatchService.STATUS_COMMITTING,
				Is_Dry_Run__c = false,
				Started_At__c = Datetime.now(),
				Committed_By__c = UserInfo.getUserId()
			);
			drive(new ImportProcessorBatch(batch.Id, false), SETUP_CHUNK_ROWS);
		}
	}

	/** Runs a processor job's start, its chunks and its finish in this transaction. */
	private static void drive(ImportProcessorBatch job) {
		drive(job, CHUNK_ROWS);
	}

	private static void drive(ImportProcessorBatch job, Integer chunkRows) {
		List<Import_Row__c> chunk = new List<Import_Row__c>();
		Database.QueryLocatorIterator found = job.start(null).iterator();
		while (found.hasNext()) {
			chunk.add((Import_Row__c) found.next());
			if (chunk.size() == chunkRows) {
				job.execute(null, chunk);
				chunk = new List<Import_Row__c>();
			}
		}
		if (!chunk.isEmpty()) {
			job.execute(null, chunk);
		}
		job.finish(null);
	}

	private static Data_Job__c committed() {
		return ImportBatchSelector.selectById([SELECT Id FROM Data_Job__c LIMIT 1].Id);
	}

	private static List<Import_Row__c> rejectedRows() {
		return [
			SELECT Id, Row_Number__c, Raw_Values_JSON__c, Corrected_Values_JSON__c, Status__c
			FROM Import_Row__c
			WHERE Status__c = :ImportRowProcessor.STATUS_REJECTED
			WITH SYSTEM_MODE
			ORDER BY Row_Number__c
		];
	}

	private static String lastNameFix(String lastName) {
		return JSON.serialize(new Map<String, Object>{ 'Last Name' => lastName });
	}

	private static String refusalOf(Exception e) {
		return e.getMessage();
	}

	@IsTest
	static void correctionsSitBesideTheFileValuesWhichNeverChange() {
		System.runAs(TestUsers.admin()) {
			ImportRowCorrectionController.permissionOverride = true;
			Import_Row__c row = rejectedRows()[0];
			Assert.areEqual(REJECTS, rejectedRows().size(), 'Every other row was rejected.');

			Test.startTest();
			ImportRowCorrectionController.RowView shown = ImportRowCorrectionController.saveCorrections(
				row.Id,
				JSON.serialize(
					new Map<String, Object>{ 'Last Name' => 'Fixed', 'City' => 'Portland', 'Not A Column' => 'x' }
				)
			);
			Test.stopTest();

			Import_Row__c saved = [
				SELECT Raw_Values_JSON__c, Corrected_Values_JSON__c
				FROM Import_Row__c
				WHERE Id = :row.Id
			];
			Assert.areEqual(row.Raw_Values_JSON__c, saved.Raw_Values_JSON__c, 'Raw never changes.');
			Assert.areEqual(
				lastNameFix('Fixed'),
				saved.Corrected_Values_JSON__c,
				'Only the column that differs is kept, and no unknown column.'
			);
			Assert.isTrue(shown.canCorrect, 'The committer may correct it.');
			Assert.areEqual(1, shown.fixedCount, 'One row is ready to retry.');
			for (ImportRowCorrectionController.ColumnView column : shown.columns) {
				if (column.column == 'Last Name') {
					Assert.isTrue(column.corrected);
					Assert.areEqual('', column.fileValue, 'The file value is shown beside it.');
					Assert.areEqual('Fixed', column.correctedValue);
				} else {
					Assert.isFalse(column.corrected, column.column);
				}
			}

			ImportRowCorrectionController.saveCorrections(row.Id, '{"Last Name": ""}');
			Assert.isNull(
				[SELECT Corrected_Values_JSON__c FROM Import_Row__c WHERE Id = :row.Id].Corrected_Values_JSON__c,
				'Saving the file values again clears the corrections.'
			);
		}
	}

	@IsTest
	static void aCorrectedRowIsRetriedInPlaceThroughTheImportAndTagged() {
		System.runAs(TestUsers.admin()) {
			ImportRowCorrectionController.permissionOverride = true;
			Data_Job__c before = committed();
			Import_Row__c row = rejectedRows()[0];
			ImportRowCorrectionController.saveCorrections(row.Id, lastNameFix('Fixed'));

			Test.startTest();
			Id jobId = ImportRowCorrectionController.retryRow(row.Id);
			Test.stopTest();

			Assert.isNotNull(jobId, 'A job was started.');
			Import_Row__c after = [
				SELECT Status__c, Raw_Values_JSON__c, Contact_1__c
				FROM Import_Row__c
				WHERE Id = :row.Id
			];
			Assert.areEqual(ImportRowProcessor.STATUS_CREATED, after.Status__c, 'Loaded now.');
			Assert.areEqual(row.Raw_Values_JSON__c, after.Raw_Values_JSON__c, 'Raw unchanged.');
			Contact person = [
				SELECT LastName, Created_By_Data_Job__c
				FROM Contact
				WHERE Id = :after.Contact_1__c
			];
			Assert.areEqual('Fixed', person.LastName, 'The correction was read.');
			Assert.areEqual(before.Id, person.Created_By_Data_Job__c, 'Tagged for the undo.');
			Data_Job__c batch = committed();
			Assert.areEqual(ImportBatchService.STATUS_COMPLETE, batch.Status__c);
			Assert.areEqual(REJECTS - 1, batch.Rows_Rejected__c, 'Every row is counted again.');
			Assert.areEqual(before.Started_At__c, batch.Started_At__c, 'The import keeps its start.');
			Assert.isTrue(
				batch.Run_Log__c.contains(
					String.format(BarnHelp.text('Core', 'Core_Import_LogCorrectedRetry'), new List<String>{ '1' })
				),
				'The run log says so, after the commit\'s: ' + batch.Run_Log__c
			);
			Assert.isTrue(ImportUndoService.preview(batch.Id).total > 0, 'The one undo covers what the retry created.');
		}
	}

	@IsTest
	static void twoHundredFiftyOneCorrectedRowsAreRetriedTogether() {
		System.runAs(TestUsers.admin()) {
			List<Import_Row__c> corrections = new List<Import_Row__c>();
			for (Import_Row__c row : rejectedRows()) {
				corrections.add(
					new Import_Row__c(Id = row.Id, Corrected_Values_JSON__c = lastNameFix('Bulk' + row.Row_Number__c))
				);
			}
			update corrections;
			Set<Id> fixed = ImportBatchService.fixedRowIds(committed().Id, null);
			Assert.areEqual(REJECTS, fixed.size(), 'Every corrected rejected row is found.');

			Test.startTest();
			// Started through the service, then run here in chunks: a test may run one chunk.
			TestUsers.abortJob(ImportBatchService.startRowRetry(committed().Id, null));
			drive(new ImportProcessorBatch(committed().Id, fixed));
			Test.stopTest();

			Data_Job__c batch = committed();
			Assert.areEqual(0, batch.Rows_Rejected__c, 'None is rejected now.');
			Assert.areEqual(FILE_ROWS, batch.Rows_Created__c, 'Every row created someone.');
			Assert.areEqual(
				FILE_ROWS,
				[SELECT COUNT() FROM Contact WHERE Created_By_Data_Job__c = :batch.Id],
				'All tagged with the one import.'
			);
			Assert.areEqual(0, rejectedRows().size());
		}
	}

	@IsTest
	static void eachRefusalSaysWhy() {
		System.runAs(TestUsers.admin()) {
			Data_Job__c batch = committed();
			Import_Row__c rejected = rejectedRows()[0];
			Import_Row__c created = [
				SELECT Id
				FROM Import_Row__c
				WHERE Status__c = :ImportRowProcessor.STATUS_CREATED
				LIMIT 1
			];
			List<String> said = new List<String>();

			ImportRowCorrectionController.permissionOverride = false;
			ImportRowCorrectionController.RowView view = ImportRowCorrectionController.getRow(rejected.Id);
			Assert.isFalse(view.canCorrect, 'Without the permission it is read only.');
			Assert.areEqual(BarnHelp.text('Core', 'Core_Import_ErrorNoPermission'), view.refusal);
			try {
				ImportRowCorrectionController.saveCorrections(rejected.Id, lastNameFix('X'));
			} catch (AuraHandledException e) {
				said.add(refusalOf(e));
			}

			ImportRowCorrectionController.permissionOverride = true;
			try {
				ImportRowCorrectionController.saveCorrections(created.Id, lastNameFix('X'));
			} catch (AuraHandledException e) {
				said.add(refusalOf(e));
			}
			try {
				ImportRowCorrectionController.retryAllFixed(rejected.Id);
			} catch (AuraHandledException e) {
				said.add(refusalOf(e));
			}
			ImportBatchService.openRetry(batch.Id);
			try {
				ImportRowCorrectionController.retryRow(rejected.Id);
			} catch (AuraHandledException e) {
				said.add(refusalOf(e));
			}

			Assert.areEqual(
				new List<String>{
					BarnHelp.text('Core', 'Core_Import_ErrorNoPermission'),
					BarnHelp.text('Core', 'Core_Import_ErrorCorrectOnlyRejected'),
					BarnHelp.text('Core', 'Core_Import_ErrorNoFixedRows'),
					BarnHelp.text('Core', 'Core_Import_ErrorRetryByFileOpen')
				},
				said
			);
			Assert.isNull(
				[SELECT Corrected_Values_JSON__c FROM Import_Row__c WHERE Id = :rejected.Id].Corrected_Values_JSON__c,
				'Nothing refused was saved.'
			);
		}
	}

	@IsTest
	static void anyoneWhoRunsImportsMayCorrectAndRetry() {
		Id committer = TestUsers.admin().Id;
		// A second holder of the import permission, who did not commit the import.
		User importer = TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Staff' });
		Assert.areNotEqual(committer, importer.Id, 'Two different people.');
		Id contactId;
		System.runAs(importer) {
			Import_Row__c row = rejectedRows()[0];
			Assert.areEqual(
				BarnHelp.text('Core', 'Core_Import_ErrorRetryOtherUser'),
				ImportBatchService.retryRefusal(committed()),
				'Retry by file stays with the committer.'
			);
			ImportRowCorrectionController.RowView view = ImportRowCorrectionController.getRow(row.Id);
			Assert.isTrue(view.canCorrect, 'Not the committer, yet may correct: ' + view.refusal);
			ImportRowCorrectionController.saveCorrections(row.Id, lastNameFix('Byanother'));

			Test.startTest();
			ImportRowCorrectionController.retryRow(row.Id);
			Test.stopTest();

			contactId = [SELECT Contact_1__c FROM Import_Row__c WHERE Id = :row.Id].Contact_1__c;
			Assert.isNotNull(contactId, 'The row loaded.');
		}
		System.runAs(TestUsers.admin()) {
			Data_Job__c batch = committed();
			Assert.areEqual(committer, batch.Committed_By__c, 'The committer is kept.');
			Assert.isTrue(
				ImportBatchService.retriedBy(batch.Id).contains(importer.Id),
				'The other user is recorded for the undo.'
			);
			Contact person = [
				SELECT CreatedById, Created_By_Data_Job__c
				FROM Contact
				WHERE Id = :contactId
				WITH SYSTEM_MODE
			];
			Assert.areEqual(importer.Id, person.CreatedById);
			Assert.areEqual(batch.Id, person.Created_By_Data_Job__c, 'Tagged for the undo.');
		}
	}

	/**
	 * The undo of an import treats a record another retrier created and saved during it as the
	 * import's own. Its own small import: undoing the 502-row one in one test transaction would
	 * spend more than one job's limits.
	 */
	@IsTest
	static void theUndoRemovesWhatAnotherRetrierCreated() {
		User importer = TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Staff' });
		Data_Job__c batch;
		System.runAs(TestUsers.admin()) {
			// Core's undo on its own: a module installed in the test org is not asked.
			ImportEntityProcessors.noneForTest = true;
			batch = ImportTestDataFactory.batch(
				ImportTestDataFactory.template(ImportTestDataFactory.donorMapping(), ImportTemplateService.RULE_EMAIL)
			);
			batch.Is_Dry_Run__c = false;
			batch.Status__c = ImportBatchService.STATUS_COMPLETE;
			batch.Started_At__c = Datetime.now().addMinutes(-5);
			batch.Completed_At__c = Datetime.now().addMinutes(1);
			batch.Committed_By__c = UserInfo.getUserId();
			batch.Undo_Deadline__c = Datetime.now().addDays(30);
			batch.Retried_By__c = importer.Id;
			// Rows Retried By is the package's bookkeeping, read only to everyone.
			Database.update(batch, AccessLevel.SYSTEM_MODE);
		}
		Contact person = TestDataFactory.person(
			new Contact(FirstName = 'Ana', LastName = 'Byretrier', Created_By_Data_Job__c = batch.Id)
		);
		System.runAs(importer) {
			Database.insert(person, AccessLevel.SYSTEM_MODE);
		}
		System.runAs(TestUsers.admin()) {
			Integer total = ImportUndoService.preview(batch.Id).total;
			Test.startTest();
			TestUsers.abortJob(ImportUndoService.start(batch.Id, total));
			new ImportUndoTestSupport.Run(batch.Id, total, Datetime.now()).rest();
			Test.stopTest();

			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Contact WHERE Id = :person.Id WITH SYSTEM_MODE],
				'Saved by a retrier during the import, so not kept as somebody else\'s edit.'
			);
		}
	}

	@IsTest
	static void withoutEditAccessToTheRowsItIsReadOnly() {
		System.runAs(TestUsers.admin()) {
			Import_Row__c row = rejectedRows()[0];
			ImportRowCorrectionController.permissionOverride = true;
			ImportRowCorrectionController.editAccessOverride = false;
			ImportRowCorrectionController.RowView view = ImportRowCorrectionController.getRow(row.Id);
			Assert.isFalse(view.canCorrect, 'Sharing withholds the rows.');
			Assert.areEqual(BarnHelp.text('Core', 'Core_Import_ErrorNoRowEditAccess'), view.refusal);
			List<String> said = new List<String>();
			try {
				ImportRowCorrectionController.saveCorrections(row.Id, lastNameFix('X'));
			} catch (AuraHandledException e) {
				said.add(refusalOf(e));
			}
			try {
				ImportRowCorrectionController.retryAllFixed(row.Id);
			} catch (AuraHandledException e) {
				said.add(refusalOf(e));
			}
			Assert.areEqual(
				new List<String>{
					BarnHelp.text('Core', 'Core_Import_ErrorNoRowEditAccess'),
					BarnHelp.text('Core', 'Core_Import_ErrorNoRowEditAccess')
				},
				said
			);
		}
	}

	@IsTest
	static void staffReadARejectedRowButCannotCorrectOrRetryIt() {
		User staff = TestUsers.standardUserWith('RowStaff', new List<String>{ 'BarnCRM_Staff' });
		Id rowId;
		System.runAs(TestUsers.admin()) {
			rowId = rejectedRows()[0].Id;
		}
		ImportRowCorrectionController.RowView view;
		List<String> said = new List<String>();

		Test.startTest();
		System.runAs(staff) {
			view = ImportRowCorrectionController.getRow(rowId);
			try {
				ImportRowCorrectionController.saveCorrections(rowId, lastNameFix('X'));
			} catch (AuraHandledException e) {
				said.add(refusalOf(e));
			}
			try {
				ImportRowCorrectionController.retryRow(rowId);
			} catch (AuraHandledException e) {
				said.add(refusalOf(e));
			}
			try {
				ImportRowCorrectionController.retryAllFixed(rowId);
			} catch (AuraHandledException e) {
				said.add(refusalOf(e));
			}
		}
		Test.stopTest();

		String noPermission = BarnHelp.text('Core', 'Core_Import_ErrorNoPermission');
		Assert.isFalse(view.columns.isEmpty(), 'Staff see what the file said.');
		Assert.isFalse(view.canCorrect, 'And are offered no correction.');
		Assert.areEqual(noPermission, view.refusal, 'With the reason.');
		Assert.areEqual(new List<String>{ noPermission, noPermission, noPermission }, said, 'Each action is refused.');
		System.runAs(TestUsers.admin()) {
			Import_Row__c after = [
				SELECT Status__c, Corrected_Values_JSON__c
				FROM Import_Row__c
				WHERE Id = :rowId
			];
			Assert.isNull(after.Corrected_Values_JSON__c, 'Nothing was saved.');
			Assert.areEqual(ImportRowProcessor.STATUS_REJECTED, after.Status__c, 'And nothing was retried.');
		}
	}
}
