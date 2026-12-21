/**
 * Public form processing: four jobs a quarter hour apart, scheduled once; a run processes what waits as the
 * person who scheduled it.
 */
@IsTest(testFor='ApexClass:FormPublicProcessor, ApexClass:FormSubmissionNames')
private class FormPublicProcessorTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(FormsTestData.ADMIN);
	}

	private static User admin() {
		return TestUsers.adminWith(FormsTestData.ADMIN);
	}

	@IsTest
	static void schedulingMakesFourJobsOnce() {
		System.runAs(admin()) {
			Assert.isFalse(FormPublicProcessor.isScheduled(), 'Not yet');
			Test.startTest();
			FormPublicProcessor.schedule();
			FormPublicProcessor.schedule();
			Test.stopTest();
			Assert.isTrue(FormPublicProcessor.isScheduled(), 'Scheduled');
			Assert.areEqual(
				4,
				[
					SELECT COUNT()
					FROM CronTrigger
					WHERE CronJobDetail.Name LIKE :FormPublicProcessor.JOB_NAME + '%'
					WITH SYSTEM_MODE
				],
				'Four jobs, not eight'
			);
		}
	}

	/** Scheduling sets up the four jobs at their minutes, and then the set counts as scheduled. */
	@IsTest
	static void schedulingSetsUpTheFourJobsAtTheirMinutes() {
		System.runAs(admin()) {
			Test.startTest();
			FormPublicProcessor.schedule();
			Test.stopTest();
			Assert.isTrue(FormPublicProcessor.isScheduled(), 'The full set counts as scheduled');
			for (Integer minute : FormPublicProcessor.MINUTES) {
				Assert.isTrue(ScheduledJobSelector.isScheduled(FormPublicProcessor.jobName(minute)), 'At ' + minute);
			}
		}
	}

	@IsTest
	static void aRunProcessesWhatWaits() {
		System.runAs(admin()) {
			AccountKindsTestData.useRecordTypeTheUserCanUse();
			Form__c form = FormsTestData.publicVolunteerInterest(50);
			FormIntakeService.actAsGuest = true;
			String ticket = FormIntakeService.load(form.Id).ticket;
			FormIntakeService.clockShiftMs = 10000;
			FormIntakeService.submit(
				ticket,
				new Map<String, Object>{ 'first' => 'Lee', 'last' => 'Zzqueue' },
				null,
				null,
				null,
				null
			);
			Assert.areEqual(1, FormPublicProcessor.waiting(10).size(), 'One waits');

			Test.startTest();
			new FormPublicProcessor().execute((SchedulableContext) null);
			Test.stopTest();

			Assert.isTrue(FormPublicProcessor.waiting(10).isEmpty(), 'Nothing waits');
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Form_Submission__c WHERE Queue_Key__c != NULL WITH SYSTEM_MODE],
				'Processed, its Queue Key is cleared'
			);
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Contact WHERE LastName = 'Zzqueue' WITH USER_MODE],
				'The person was added'
			);
		}
	}

	/** A chain from an earlier quarter still going: no second chain takes the same submissions. */
	@IsTest
	static void noSecondChainStartsWhileOneIsGoing() {
		System.runAs(admin()) {
			Form__c form = FormsTestData.publicVolunteerInterest(50);
			FormIntakeService.actAsGuest = true;
			String ticket = FormIntakeService.load(form.Id).ticket;
			FormIntakeService.clockShiftMs = 10000;
			FormIntakeService.submit(
				ticket,
				new Map<String, Object>{ 'first' => 'Lee', 'last' => 'Zzgoing' },
				null,
				null,
				null,
				null
			);
			FormPublicProcessor.goingForTest = true;

			Test.startTest();
			new FormPublicProcessor().execute((SchedulableContext) null);
			Assert.areEqual(0, Limits.getQueueableJobs(), 'No second chain');
			Test.stopTest();

			Assert.areEqual(1, FormPublicProcessor.waiting(10).size(), 'Left for the chain that is going');
		}
	}

	@IsTest
	static void theRunChainsOnlyWhileAQueueableSlotIsFree() {
		// The queued runs execute when the test ends and read Queue Key, which a packaged build
		// org's deploying user cannot read: they run as a Forms admin.
		System.runAs(admin()) {
			Assert.isTrue(FormPublicProcessor.canChain(), 'A free slot');
			for (Integer i = 0; i < Limits.getLimitQueueableJobs(); i++) {
				System.enqueueJob(new FormPublicProcessor.Run());
			}
			Assert.isFalse(FormPublicProcessor.canChain(), 'No slot left to chain on');
		}
	}

	/** A run always takes the first five, more while under half its limits, never over 25. */
	@IsTest
	static void aRunTakesMoreThanFiveWhileUnderHalfItsLimitsUpToTwentyFive() {
		System.runAs(admin()) {
			for (Integer done = 0; done < FormPublicProcessor.PER_RUN; done++) {
				Assert.isTrue(FormPublicProcessor.takeAnother(done, false), 'The first five even near the limits');
			}
			Assert.isTrue(FormPublicProcessor.takeAnother(5, true), 'A sixth while under half the limits');
			Assert.isTrue(FormPublicProcessor.takeAnother(24, true), 'Up to 25');
			Assert.isFalse(FormPublicProcessor.takeAnother(5, false), 'Past five, not once half a limit is used');
			Assert.isFalse(FormPublicProcessor.takeAnother(25, true), 'Never more than 25');
			Assert.areEqual(25, FormPublicProcessor.MAX_PER_RUN, 'The ceiling');
			Assert.isTrue(FormPublicProcessor.underHalf(), 'A fresh transaction is under half of every limit');
		}
	}

	@IsTest
	static void aSubmissionThatCannotBeProcessedIsMarkedFailed() {
		System.runAs(admin()) {
			Form__c form = FormsTestData.publicVolunteerInterest(50);
			FormIntakeService.actAsGuest = true;
			String ticket = FormIntakeService.load(form.Id).ticket;
			FormIntakeService.clockShiftMs = 10000;
			FormIntakeService.submit(
				ticket,
				new Map<String, Object>{ 'first' => 'Lee', 'last' => 'Zzfail' },
				null,
				null,
				null,
				null
			);
			Id waitingId = FormPublicProcessor.waiting(1)[0].Id;

			FormPublicProcessor.markFailed(waitingId, new DmlException('Zzbroken'));

			Form_Submission__c after = [
				SELECT Status__c, Message__c
				FROM Form_Submission__c
				WHERE Id = :waitingId
				WITH USER_MODE
			];
			Assert.areEqual(FormSubmitService.FAILED, after.Status__c, 'Failed');
			Assert.isTrue(after.Message__c.contains('Zzbroken'), 'Says why');
			Assert.isTrue(FormPublicProcessor.waiting(1).isEmpty(), 'Not taken up again');
			PublicSites.setSitesForTest(null);
			Assert.isNotNull(PublicSites.active(), 'The org is asked for its Sites');
		}
	}
}
