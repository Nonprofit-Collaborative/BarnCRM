/**
 * The off-platform destination seam: the choice offered only while a module provides a
 * destination, a run's parts sent one per execute, what was sent and what waits handed to the
 * `ExportFinishHandler` the tool named, and an archive deleting only after every part was sent.
 * The destination is a stand-in; the Connector's own tests cover its callout.
 */
@IsTest(testFor='ApexClass:OffPlatformSendBatch, ApexClass:BulkDeleteService, ApexClass:BulkDeleteExportFinish')
private class OffPlatformSendBatchTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	/** Stands in for a module's destination: answers with `failure`, keeps what it was sent. */
	private class FakeDestination implements OffPlatformDestination {
		String failure;
		List<String> names = new List<String>();
		public String key() {
			return OffPlatformSendBatch.OFF_PLATFORM;
		}
		public String notReady() {
			return null;
		}
		public String send(String fileName, Blob body) {
			names.add(fileName);
			return failure;
		}
		public Integer partChars() {
			return null;
		}
	}

	/** Stands in for the tool that started the send: writes on the job what it was told. */
	public class RecordingHandler implements ExportFinishHandler {
		public void afterExport(ExportFinish result) {
			return;
		}
		public void afterSent(Id jobId, List<Id> sent, List<Id> waiting, List<String> failures) {
			update as system new Import_Batch__c(
				Id = jobId,
				Run_Log__c = 'sent ' + sent.size() + ', waiting ' + waiting.size() + ': ' + String.join(failures, ' | ')
			);
		}
	}

	private static FakeDestination install(String failure) {
		FakeDestination fake = new FakeDestination();
		fake.failure = failure;
		ModuleExtensions.stubForTest(OffPlatformDestination.class, 'Connector', fake, true);
		return fake;
	}

	private static void noneInstalled() {
		ModuleExtensions.stubForTest(OffPlatformDestination.class, 'Connector', null, true);
	}

	private static Import_Batch__c deleteJob() {
		Import_Batch__c job = new Import_Batch__c(
			Operation__c = 'Delete',
			Status__c = ImportBatchService.STATUS_COMMITTING,
			Run_Log__c = 'Started.',
			Chunk_Size__c = 200
		);
		insert as system job;
		return job;
	}

	private static Id part() {
		ContentVersion version = new ContentVersion(
			Title = 'Contact-run-part-1',
			PathOnClient = 'run.csv',
			VersionData = Blob.valueOf('Id\r\n003000000000001\r\n')
		);
		insert as system version;
		return [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :version.Id].ContentDocumentId;
	}

	@IsTest
	static void withoutADestinationTheChoiceIsRefusedAndANoteSaysWhy() {
		System.runAs(TestUsers.admin()) {
			noneInstalled();
			OffPlatformSendBatch.Status status = OffPlatformSendBatch.status();
			Assert.isFalse(status.available, 'Nothing installed');
			Assert.areEqual(BarnHelp.text('Core', 'Core_OffPlatform_NotInstalled'), status.note);
			try {
				BulkDeleteService.startArchive('{}', 1, null, 'offPlatform');
				Assert.fail('Refused');
			} catch (BulkDeleteService.BulkDeleteException refused) {
				Assert.areEqual(BarnHelp.text('Core', 'Core_OffPlatform_NotInstalled'), refused.getMessage());
			}

			install(null);
			Assert.isTrue(OffPlatformSendBatch.status().available, 'Offered once installed');
		}
	}

	@IsTest
	static void staffWhoBackUpSeeWhetherTheDestinationIsOffered() {
		User staff = TestUsers.standardUserWith('OffPlatformStaff', new List<String>{ 'BarnCRM_Find_And_Export' });
		System.runAs(staff) {
			noneInstalled();
			Assert.isFalse(OffPlatformSendBatch.status().available, 'Nothing installed');
			install(null);
			Assert.isTrue(OffPlatformSendBatch.status().available, 'Offered once installed');
		}
	}

	@IsTest
	static void everyPartSentIsHandedToTheHandlerTheToolNamed() {
		System.runAs(TestUsers.admin()) {
			FakeDestination fake = install(null);
			Id documentId = part();
			Import_Batch__c job = deleteJob();
			Test.startTest();
			OffPlatformSendBatch.start(job.Id, new List<Id>{ documentId }, RecordingHandler.class);
			Test.stopTest();

			Assert.areEqual(new List<String>{ 'Contact-run-part-1.csv' }, fake.names, 'The part, named as in Files');
			String log = [SELECT Run_Log__c FROM Import_Batch__c WHERE Id = :job.Id].Run_Log__c;
			// The platform trims a text field's trailing space on save.
			Assert.areEqual('sent 1, waiting 0:', log.trim());
		}
	}

	@IsTest
	static void aRefusedPartIsHandedOnAsWaitingWithWhy() {
		System.runAs(TestUsers.admin()) {
			install('The storage answered 403.');
			Id documentId = part();
			Import_Batch__c job = deleteJob();
			Test.startTest();
			OffPlatformSendBatch.start(job.Id, new List<Id>{ documentId }, RecordingHandler.class);
			Test.stopTest();

			String log = [SELECT Run_Log__c FROM Import_Batch__c WHERE Id = :job.Id].Run_Log__c;
			Assert.isTrue(log.startsWith('sent 0, waiting 1: '), log);
			Assert.isTrue(log.contains('403'), 'The failure is handed on: ' + log);
		}
	}

	@IsTest
	static void anArchiveDeletesNothingWhenAPartWasNotSent() {
		System.runAs(TestUsers.admin()) {
			Import_Batch__c job = deleteJob();
			new BulkDeleteExportFinish()
				.afterSent(
					job.Id,
					new List<Id>(),
					new List<Id>{ part() },
					new List<String>{ 'part-1: The storage answered 500.' }
				);
			Import_Batch__c after = [SELECT Status__c, Run_Log__c, Job_Id__c FROM Import_Batch__c WHERE Id = :job.Id];
			Assert.areEqual(ImportBatchService.STATUS_FAILED, after.Status__c);
			Assert.isNull(after.Job_Id__c, 'No delete started');
			Assert.isTrue(after.Run_Log__c.contains('500'), after.Run_Log__c);
		}
	}
}
