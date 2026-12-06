/**
 * BarnCRM's nightly run as everything but the run itself sees it: the steps in order, their switches, the one schedule,
 * Org Checkup's view of it, and adopting the separate schedules of an earlier version. Every
 * test supplies its module steps in memory and schedules under the test name of the run, so none
 * depends on what the org it runs in has installed or scheduled.
 */
@IsTest(testFor='ApexClass:NightlyJobs, ApexClass:NightlyStep')
private class NightlyJobsTest {
	private static final String OLD_A = 'BarnCRM Nightly Test Old A';
	private static final String OLD_B = 'BarnCRM Nightly Test Old B';

	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	/** Work that only counts how often it ran. */
	private class CountingWork implements Schedulable {
		public Integer runs = 0;
		public void execute(SchedulableContext context) {
			runs++;
		}
	}

	private class FakeProvider implements NightlyStepProvider {
		private final List<NightlyStep> steps;
		FakeProvider(List<NightlyStep> steps) {
			this.steps = steps;
		}
		public List<NightlyStep> nightlySteps() {
			return steps;
		}
	}

	private class BrokenProvider implements NightlyStepProvider {
		public List<NightlyStep> nightlySteps() {
			throw new System.NullPointerException();
		}
	}

	/** Every module provider replaced: the first gives `steps`, the second throws. */
	private static void modulesGive(List<NightlyStep> steps) {
		ModuleExtensions.stubForTest(NightlyStepProvider.class, 'Example_A', new FakeProvider(steps), true);
		ModuleExtensions.stubForTest(NightlyStepProvider.class, 'Example_B', new BrokenProvider(), true);
		NightlyJobs.forget();
	}

	private static List<String> keys(List<NightlyStep> steps) {
		List<String> found = new List<String>();
		for (NightlyStep step : steps) {
			found.add(step.key);
		}
		return found;
	}

	@IsTest
	static void stepsRunInTimeOrderAndAModuleThatFailsIsSkipped() {
		System.runAs(TestUsers.admin()) {
			modulesGive(
				new List<NightlyStep>{
					new NightlyStep('BarnCRM Late', 'Late', 3, 0, new CountingWork()),
					new NightlyStep('BarnCRM Early', 'Early', 0, 10, new CountingWork()),
					new NightlyStep('BarnCRM Late Too', 'Late too', 3, 0, new CountingWork())
				}
			);

			List<String> order = keys(NightlyJobs.steps());

			Assert.isTrue(
				order.indexOf('BarnCRM Early') < order.indexOf(SeasonalAddressScheduler.JOB_NAME),
				'Ten past midnight comes before the seasonal swap at half past: ' + order
			);
			Assert.isTrue(
				order.indexOf(EmptyHouseholdTidyScheduler.JOB_NAME) < order.indexOf('BarnCRM Late'),
				'A module step at 3:00 comes after Core\'s at 1:45'
			);
			Assert.areEqual(
				order.indexOf('BarnCRM Late') + 1,
				order.indexOf('BarnCRM Late Too'),
				'Steps at the same time keep the order they were registered in'
			);
			Assert.isTrue(
				order.indexOf(ErrorDigestScheduler.JOB_NAME) > order.indexOf('BarnCRM Late'),
				'The digest is last'
			);
			Assert.areEqual('Early', NightlyJobs.step('barncrm  early').label, 'Found by key');
		}
	}

	@IsTest
	static void aSwitchReadsItsShippedValueUntilSavedAndSavingOnSchedulesTheRun() {
		System.runAs(TestUsers.admin()) {
			TestDataFactory.clearScheduledJobs(new List<String>{ NightlyJobs.jobName() });
			ScheduledJobSelector.forget();

			Boolean shippedOff = NightlyJobs.isSwitchedOn(OLD_A, false);
			Boolean shippedOn = NightlyJobs.isSwitchedOn(OLD_A, true);
			NightlyJobs.turnOn(OLD_A);
			NightlyJobs.forget();
			Boolean afterOn = NightlyJobs.isStepScheduled(OLD_A, false);
			NightlyJobs.turnOff(OLD_A);
			NightlyJobs.forget();

			Assert.isFalse(shippedOff, 'Shipped off reads off');
			Assert.isTrue(shippedOn, 'Shipped on reads on');
			Assert.isTrue(afterOn, 'Switched on, with the run scheduled');
			Assert.isTrue(NightlyJobs.isScheduled(), 'Switching on scheduled the run');
			Assert.isFalse(NightlyJobs.isSwitchedOn(OLD_A, true), 'Saved off beats shipped on');
			Assert.isTrue(NightlyJobs.isScheduled(), 'The run stays for the other steps');
			Assert.areEqual(1, [SELECT COUNT() FROM BarnCRM_State__c WHERE Name = :OLD_A], 'One row per step');
		}
	}

	@IsTest
	static void aStepIsInTonightsRunOnlyWhileItsSettingAndItsSwitchAllowIt() {
		System.runAs(TestUsers.admin()) {
			NightlyStep always = new NightlyStep(OLD_B, 'B', 1, 0, new CountingWork());
			NightlyStep inactive = new NightlyStep(OLD_B, 'B', 1, 0, new CountingWork()).activeWhen(false);
			NightlyStep switchedOff = new NightlyStep(OLD_A, 'A', 1, 0, new CountingWork()).withSwitch(false);

			Assert.isTrue(NightlyJobs.isOn(always), 'No switch, no setting against it: it runs');
			Assert.isFalse(NightlyJobs.isOn(inactive), 'A setting that has it off');
			Assert.isFalse(NightlyJobs.isOn(switchedOff), 'A switch shipped off');
			Assert.isFalse(NightlyJobs.isOn(null), 'No step');
			Assert.isTrue(switchedOff.hasSwitch(), 'Has a switch');
			Assert.areEqual(60, always.minute, 'One in the morning is minute 60');
		}
	}

	@IsTest
	static void healthCheckNamesTheMissingRunAndItsFixSchedulesIt() {
		System.runAs(TestUsers.admin()) {
			TestDataFactory.clearScheduledJobs(new List<String>{ NightlyJobs.jobName() });
			ScheduledJobSelector.forget();

			NightlyRun.chain = false;
			List<String> missing = NightlyJobs.unscheduledLabels();
			Test.startTest();
			List<String> scheduled = NightlyJobs.scheduleAll();
			Test.stopTest();
			ScheduledJobSelector.forget();

			Assert.isTrue(missing.contains(System.Label.Core_NightlyJobs_Title), 'Named: ' + missing);
			Assert.areEqual(missing, scheduled, 'The fix schedules what was named');
			Assert.isTrue(NightlyJobs.unscheduledLabels().isEmpty(), 'Nothing is missing after');
		}
	}

	@IsTest
	static void schedulingTheRunStopsAJobNoBarnCrmClassSchedules() {
		System.runAs(TestUsers.admin()) {
			TestDataFactory.clearScheduledJobs(NightlyJobs.RETIRED_JOB_NAMES);
			ScheduledJobSelector.forget();
			NightlyRun.chain = false;
			for (String name : NightlyJobs.RETIRED_JOB_NAMES) {
				System.schedule(name, '0 0 * * * ?', new CountingWork());
			}
			ScheduledJobSelector.forget();

			Test.startTest();
			NightlyJobs.scheduleAll();
			Test.stopTest();
			ScheduledJobSelector.forget();

			for (String name : NightlyJobs.RETIRED_JOB_NAMES) {
				Assert.isFalse(ScheduledJobSelector.isScheduled(name), name + ' is stopped');
			}
			Assert.isTrue(NightlyJobs.isScheduled(), 'And the nightly run is scheduled');
		}
	}

	@IsTest
	static void aStepSaysWhenItRunsNextOnlyWhileTheRunIsScheduled() {
		System.runAs(TestUsers.admin()) {
			TestDataFactory.clearScheduledJobs(new List<String>{ NightlyJobs.jobName() });
			ScheduledJobSelector.forget();
			NightlyStep step = new NightlyStep(OLD_B, 'B', 1, 15, new CountingWork());

			Datetime before = NightlyJobs.nextRunAt(step);
			NightlyJobs.start();
			Datetime after = NightlyJobs.nextRunAt(step);

			Assert.isNull(before, 'Not scheduled, so no next run');
			Assert.areEqual(1, after.hour(), 'At its time of day');
			Assert.areEqual(15, after.minute(), 'To the minute');
			Assert.isTrue(after > Datetime.now(), 'And in the future');
			Assert.isNull(NightlyJobs.lastStarted(OLD_B), 'It has never started');
		}
	}

	@IsTest
	static void aStepNamedFromAHelpCatalogReadsItWhenAsked() {
		System.runAs(TestUsers.admin()) {
			NightlyStep fromCatalog = new NightlyStep(
				'Catalog Step',
				'Core',
				'Core_ArchiveRules_StepLabel',
				3,
				0,
				new CountingWork()
			);
			NightlyStep plain = new NightlyStep('Plain Step', 'Plain', 3, 0, new CountingWork());

			Assert.areEqual('Archive Rules', fromCatalog.label, 'The catalog entry, read on first use');
			Assert.areEqual('Archive Rules', fromCatalog.label, 'The same on a second read');
			Assert.areEqual('Plain', plain.label, 'A name given directly is kept');
		}
	}
}
