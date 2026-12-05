/**
 * The one lookup for BarnCRM's scheduled jobs, and the deactivated owner finding
 * and fix built on it.
 */
@IsTest(testFor='ApexClass:ScheduledJobSelector, ApexClass:NightlyJobs')
private class ScheduledJobSelectorTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	private static final String DAILY = '0 0 3 * * ?';
	private static final String OTHER_JOB = 'BarnCRM Selector test job';

	/** A user who has left: inactive, so a job they own has stopped running. */
	private static Id inactiveUserId() {
		User gone = new User(
			FirstName = 'Former',
			LastName = 'Admin',
			Alias = 'former',
			Email = 'former.barncrm@example.com',
			Username = 'former.barncrm.' + Datetime.now().getTime() + '@example.com',
			ProfileId = TestUsers.standardProfileId(),
			TimeZoneSidKey = 'America/New_York',
			LocaleSidKey = 'en_US',
			EmailEncodingKey = 'UTF-8',
			LanguageLocaleKey = 'en_US',
			IsActive = false
		);
		System.runAs(TestUsers.setupRunner()) {
			insert as system gone;
		}
		return gone.Id;
	}

	@IsTest
	static void aNamedJobIsScheduledOnceAndStoppedByName() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			Boolean before = ScheduledJobSelector.isScheduled(OTHER_JOB);
			Id first = ScheduledJobSelector.ensure(OTHER_JOB, DAILY, new ErrorDigestScheduler());
			Id again = ScheduledJobSelector.ensure(OTHER_JOB, DAILY, new ErrorDigestScheduler());
			Boolean during = ScheduledJobSelector.isScheduled(OTHER_JOB);
			ScheduledJobSelector.stopNamed(OTHER_JOB);
			ScheduledJobSelector.stopNamed(OTHER_JOB);
			Test.stopTest();

			Assert.isFalse(before, 'Not scheduled at first');
			Assert.areEqual(first, again, 'Ensuring twice finds the job already there');
			Assert.isTrue(during, 'Scheduled once ensured');
			Assert.isFalse(
				ScheduledJobSelector.isScheduled(OTHER_JOB),
				'Stopped by name, and stopping twice is harmless'
			);
		}
	}

	@IsTest
	static void everyQuestionInATransactionCostsOneQuery() {
		System.runAs(TestUsers.admin()) {
			ScheduledJobSelector.schedule(OTHER_JOB, DAILY, new ErrorDigestScheduler());

			Test.startTest();
			Integer before = Limits.getQueries();
			Id found = ScheduledJobSelector.triggerIdByName(OTHER_JOB);
			Datetime next = ScheduledJobSelector.nextFireTime(OTHER_JOB);
			Boolean tidy = NightlyJobs.isScheduled();
			Boolean addresses = SeasonalAddressScheduler.isScheduled();
			Boolean run = NightlyJobs.isScheduled();
			Integer used = Limits.getQueries() - before;
			Test.stopTest();

			Assert.isNotNull(found, 'The job is found by its name');
			Assert.isNotNull(next, 'with its next run');
			Assert.areEqual(1, used, 'Five questions about scheduled jobs cost one query');
			Assert.isNotNull(tidy, 'Each scheduler answers from the same read');
			Assert.isNotNull(addresses, 'So does this one');
			Assert.areEqual(tidy, run, 'And the nightly run, which does the tidy-up');
		}
	}

	@IsTest
	static void aChangeMadeThroughTheSelectorIsSeenAtOnce() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			Id before = ScheduledJobSelector.triggerIdByName(OTHER_JOB);
			Id scheduled = ScheduledJobSelector.schedule(OTHER_JOB, DAILY, new ErrorDigestScheduler());
			Id afterSchedule = ScheduledJobSelector.triggerIdByName(OTHER_JOB);
			ScheduledJobSelector.abort(scheduled);
			Id afterAbort = ScheduledJobSelector.triggerIdByName(OTHER_JOB);
			Test.stopTest();

			Assert.isNull(before, 'Not scheduled at first');
			Assert.areEqual(scheduled, afterSchedule, 'Seen as soon as it is scheduled');
			Assert.isNull(afterAbort, 'And gone as soon as it is aborted');
		}
	}

	@IsTest
	static void namesTheJobsOfADeactivatedOwnerAndHealthCheckSaysSo() {
		System.runAs(TestUsers.admin()) {
			Id gone = inactiveUserId();
			ScheduledJobSelector.schedule(OTHER_JOB, DAILY, new ErrorDigestScheduler());

			Test.startTest();
			List<String> whileActive = ScheduledJobSelector.namesOwnedByInactiveUsers();
			ScheduledJobSelector.ownerOverride = gone;
			ScheduledJobSelector.forget();
			List<String> afterLeaving = ScheduledJobSelector.namesOwnedByInactiveUsers();
			List<String> fixScope = HealthCheckService.fixScope(
				HealthCheckService.FIX_KEY_RESCHEDULE_INACTIVE_OWNER_JOBS
			);
			Test.stopTest();

			Assert.isFalse(whileActive.contains(OTHER_JOB), 'A job of an active owner is not named');
			Assert.isTrue(afterLeaving.contains(OTHER_JOB), 'The job is named');
			Assert.areEqual(afterLeaving, fixScope, 'and Health Check\'s reschedule fix covers exactly those');
		}
	}

	@IsTest
	static void theFixSchedulesKnownJobsAgainAndNamesTheRest() {
		System.runAs(TestUsers.admin()) {
			Id gone = inactiveUserId();
			NightlyJobs.start();
			ScheduledJobSelector.schedule(OTHER_JOB, DAILY, new ErrorDigestScheduler());
			Id oldDigest = ScheduledJobSelector.triggerIdByName(NightlyJobs.jobName());

			Test.startTest();
			List<String> stoppedOnly = NightlyJobs.rescheduleAsRunningUser(
				new List<String>{ NightlyJobs.jobName(), OTHER_JOB }
			);
			Id newDigest = ScheduledJobSelector.triggerIdByName(NightlyJobs.jobName());
			Test.stopTest();

			Assert.isNotNull(gone, 'A deactivated owner exists');
			Assert.isNotNull(newDigest, 'The nightly run is scheduled again');
			Assert.areNotEqual(oldDigest, newDigest, 'as a new job, owned by the running user');
			Assert.areEqual(
				new List<String>{ OTHER_JOB },
				stoppedOnly,
				'A job Health Check never schedules is stopped and named'
			);
		}
	}
}
