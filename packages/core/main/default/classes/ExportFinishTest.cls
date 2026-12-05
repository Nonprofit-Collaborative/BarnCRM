/**
 * ExportFinish: a data job's export or send is handed to the handler class the tool named, kept
 * by name; a handler whose package is not installed is logged against the job and skipped.
 */
@IsTest(testFor='ApexClass:ExportFinish, ApexClass:BulkDeleteExportFinish')
private class ExportFinishTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	/** Stands in for a tool's handler. */
	public class Recording implements ExportFinishHandler {
		public void afterExport(ExportFinish result) {
			return;
		}
		public void afterSent(Id jobId, List<Id> sent, List<Id> waiting, List<String> failures) {
			return;
		}
	}

	private static Id job() {
		Import_Batch__c job = new Import_Batch__c(
			Operation__c = 'Delete',
			Status__c = ImportBatchService.STATUS_COMMITTING,
			Run_Log__c = 'Started.'
		);
		insert as system job;
		return job.Id;
	}

	@IsTest
	static void aHandlerIsKeptByNameAndBuiltAgain() {
		System.runAs(TestUsers.admin()) {
			String name = ExportFinish.nameOf(Recording.class);
			Assert.areEqual(Recording.class.getName(), name);
			Assert.isTrue(ExportFinish.handler(name, job()) instanceof Recording);
			String bulkDelete = ExportFinish.nameOf(BulkDeleteExportFinish.class);
			Assert.isTrue(
				ExportFinish.handler(bulkDelete, job()) instanceof BulkDeleteExportFinish,
				'Bulk Delete is Core\'s own handler'
			);
			Assert.isNull(ExportFinish.nameOf(null));
			Assert.isNull(ExportFinish.handler(null, job()), 'No handler named, none asked');
		}
	}

	@IsTest
	static void aHandlerThatIsNotInstalledIsLoggedAgainstTheJob() {
		System.runAs(TestUsers.admin()) {
			Id jobId = job();
			Test.startTest();
			ExportFinishHandler found = ExportFinish.handler('NoSuchExportFinishHandler', jobId);
			Test.stopTest();

			Assert.isNull(found);
			List<Error_Log__c> entries = [
				SELECT Severity__c, Technical_Detail__c, Message__c
				FROM Error_Log__c
				WHERE Context__c = 'ExportFinish'
				WITH SYSTEM_MODE
			];
			Assert.areEqual(1, entries.size(), 'Logged once');
			Assert.areEqual(ErrorLogger.SEVERITY_ERROR, entries[0].Severity__c);
		}
	}
}
