/**
 * BarnCRM's nightly run: its steps, their switches and last results, its one schedule, and the
 * adoption of the separate schedules it replaced. `NightlyRun` runs the steps; this class is everything else, and what
 * every page, Org Checkup and the install steps call.
 *
 * Steps are Core's own plus those of each module whose catalog row registers a
 * `NightlyStepProvider` (`ModuleExtensions`), asked in catalog order. A provider that
 * is missing or cannot be built is skipped; one that throws is skipped and logged.
 *
 * Switches and results are rows of `BarnCRM_State__c`, one per step key plus one for the run,
 * read once per transaction and written in system mode: they are the package's own
 * bookkeeping, and the run writes them as whoever scheduled it.
 */
@NamespaceAccessible
public with sharing class NightlyJobs {
	/** The nightly run's scheduled job, and the key of the run's own row. */
	@NamespaceAccessible
	public static final String JOB_NAME = 'BarnCRM Nightly Jobs';

	/** The one-time job the run schedules to resume after a long wait. */
	public static final String CONTINUE_JOB_NAME = 'BarnCRM Nightly Jobs Continue';

	/** Every day at midnight, in the scheduling user's time zone. */
	@TestVisible
	private static final String NIGHTLY_CRON = '0 0 0 * * ?';

	/** The stored switch values (`Switch__c`). */
	public static final String SWITCH_ON = 'On';
	public static final String SWITCH_OFF = 'Off';

	/** The stored outcomes (`Last_Outcome__c`). */
	public static final String RUNNING = 'Running';
	public static final String DONE = 'Done';
	public static final String DONE_WITH_ERRORS = 'Done With Errors';
	public static final String FAILED = 'Failed';
	public static final String SKIPPED = 'Skipped';
	public static final String GAVE_UP = 'Gave Up Waiting';

	private static final String ERROR_CONTEXT = 'NightlyJobs';

	/** Set by a test to the whole list, so no test depends on which modules are installed. */
	@TestVisible
	private static List<NightlyStep> stepsOverride;

	/** The rows by key, read once per transaction; null until asked. */
	private static Map<String, BarnCRM_State__c> rowsByKey;

	/** The steps, built once per transaction; null until asked. */
	private static List<NightlyStep> builtSteps;

	/**
	 * Sets `stepsOverride` from a module's test, where `@TestVisible` does not reach once the
	 * packages are separate. Does nothing outside a test.
	 */
	@NamespaceAccessible
	public static void overrideStepsForTest(List<NightlyStep> steps) {
		if (Test.isRunningTest()) {
			stepsOverride = steps;
			builtSteps = null;
		}
	}

	/**
	 * The name the run is scheduled under. A test gets a name of its own, because the org a
	 * test runs in may already have the real run, which a test can neither see past nor stop.
	 * Each test transaction gets its own name too: tests running in parallel that schedule
	 * one shared name deadlock on it.
	 */
	@NamespaceAccessible
	public static String jobName() {
		if (!Test.isRunningTest()) {
			return JOB_NAME;
		}
		if (testJobName == null) {
			testJobName = JOB_NAME + ' Test ' + Math.abs(Crypto.getRandomInteger());
		}
		return testJobName;
	}

	private static String testJobName;

	// -------------------------------------------------------------------------------------
	// Steps
	// -------------------------------------------------------------------------------------

	/** Every step, on or off, in the order the run takes them. */
	@NamespaceAccessible
	public static List<NightlyStep> steps() {
		if (builtSteps != null) {
			return builtSteps;
		}
		List<NightlyStep> registered = new List<NightlyStep>();
		if (stepsOverride != null) {
			registered.addAll(stepsOverride);
		} else {
			registered.addAll(coreSteps());
			for (Object provider : ModuleExtensions.all(NightlyStepProvider.class)) {
				registered.addAll(providedBy((NightlyStepProvider) provider));
			}
		}
		builtSteps = inOrder(registered);
		return builtSteps;
	}

	/** The step with this key, or null when no installed package has it. */
	@NamespaceAccessible
	public static NightlyStep step(String key) {
		String wanted = rowKey(key);
		for (NightlyStep candidate : steps()) {
			if (rowKey(candidate.key) == wanted) {
				return candidate;
			}
		}
		return null;
	}

	private static List<NightlyStep> coreSteps() {
		return new List<NightlyStep>{
			TabAccessService.step(),
			SeasonalAddressScheduler.step(),
			RecordRetentionBatch.step(),
			EmptyHouseholdTidyScheduler.step(),
			ErrorDigestScheduler.step()
		};
	}

	/** By time of day; steps at the same time keep the order they were registered in. */
	private static List<NightlyStep> inOrder(List<NightlyStep> registered) {
		Map<Integer, List<NightlyStep>> byMinute = new Map<Integer, List<NightlyStep>>();
		for (NightlyStep candidate : registered) {
			if (candidate == null) {
				continue;
			}
			if (!byMinute.containsKey(candidate.minute)) {
				byMinute.put(candidate.minute, new List<NightlyStep>());
			}
			byMinute.get(candidate.minute).add(candidate);
		}
		List<Integer> minutes = new List<Integer>(byMinute.keySet());
		minutes.sort();
		List<NightlyStep> ordered = new List<NightlyStep>();
		for (Integer minute : minutes) {
			ordered.addAll(byMinute.get(minute));
		}
		return ordered;
	}

	private static List<NightlyStep> providedBy(NightlyStepProvider provider) {
		try {
			List<NightlyStep> provided = provider.nightlySteps();
			return provided == null ? new List<NightlyStep>() : provided;
		} catch (Exception failed) {
			ErrorLogger.log(failed, ERROR_CONTEXT);
			return new List<NightlyStep>();
		}
	}

	// -------------------------------------------------------------------------------------
	// Switches
	// -------------------------------------------------------------------------------------

	/**
	 * Whether the step with this key is switched on: its saved switch, or `shippedOn` while
	 * none is saved.
	 */
	@NamespaceAccessible
	public static Boolean isSwitchedOn(String key, Boolean shippedOn) {
		BarnCRM_State__c saved = rows().get(rowKey(key));
		if (saved == null || String.isBlank(saved.Switch__c)) {
			return shippedOn == true;
		}
		return saved.Switch__c == SWITCH_ON;
	}

	/** Whether tonight's run includes this step: its settings allow it and its switch is on. */
	@NamespaceAccessible
	public static Boolean isOn(NightlyStep candidate) {
		if (candidate == null || candidate.active != true) {
			return false;
		}
		return !candidate.hasSwitch() || isSwitchedOn(candidate.key, candidate.switchDefault);
	}

	/**
	 * Turns a step's switch on and makes sure the nightly run is scheduled: what a page's
	 * Schedule button does now. Returns the run's trigger Id.
	 */
	@NamespaceAccessible
	public static Id turnOn(String key) {
		saveSwitch(key, SWITCH_ON);
		return start();
	}

	/** Turns a step's switch off: what a page's Stop button does now. The run stays scheduled. */
	@NamespaceAccessible
	public static void turnOff(String key) {
		saveSwitch(key, SWITCH_OFF);
	}

	/**
	 * Whether the step with this key runs tonight as far as its switch goes: the run is
	 * scheduled and the switch is on. What a page's "scheduled" means now.
	 */
	@NamespaceAccessible
	public static Boolean isStepScheduled(String key, Boolean shippedOn) {
		return isScheduled() && isSwitchedOn(key, shippedOn);
	}

	private static void saveSwitch(String key, String value) {
		BarnCRM_State__c row = rowFor(key);
		row.Switch__c = value;
		save(new List<BarnCRM_State__c>{ row });
	}

	// -------------------------------------------------------------------------------------
	// Schedule
	// -------------------------------------------------------------------------------------

	/** True when the nightly run is scheduled. */
	@NamespaceAccessible
	public static Boolean isScheduled() {
		return ScheduledJobSelector.isScheduled(jobName());
	}

	/**
	 * Schedules the nightly run, or does nothing when it is already scheduled. Stops the jobs
	 * no BarnCRM class schedules first (`stopRetired`).
	 */
	@NamespaceAccessible
	public static Id start() {
		stopRetired();
		return ScheduledJobSelector.ensure(jobName(), NIGHTLY_CRON, new NightlyRun());
	}

	/**
	 * Scheduled job names no BarnCRM class schedules, whose work the nightly run does. An org can
	 * still have one: it would keep running outside the Nightly Jobs page, and its class would
	 * block a deploy of the classes it calls. Stopped at every install and upgrade and whenever
	 * the nightly run is scheduled. Matched as job names are, ignoring case.
	 */
	@TestVisible
	private static final List<String> RETIRED_JOB_NAMES = new List<String>{
		'BarnCRM Tab Access Check',
		'BarnCRM Mirror: case requests hourly'
	};

	/** Stops each job named in `RETIRED_JOB_NAMES` that is still scheduled. Never throws. */
	public static void stopRetired() {
		for (String name : RETIRED_JOB_NAMES) {
			try {
				ScheduledJobSelector.stopNamed(name);
			} catch (Exception e) {
				ErrorLogger.log(e, ERROR_CONTEXT);
			}
		}
	}

	/**
	 * When this step next starts at the earliest: its offset after the run's current start, or
	 * after the next one once that has passed. Null when the run is not scheduled. Counted from
	 * the run's own next fire time, so it holds in the scheduling user's time zone, whatever the
	 * viewer's. Takes the step, not its key, so a page asking about its own step never builds
	 * every package's steps.
	 */
	@NamespaceAccessible
	public static Datetime nextRunAt(NightlyStep found) {
		Datetime nextRun = found == null ? null : ScheduledJobSelector.nextFireTime(jobName());
		if (nextRun == null) {
			return null;
		}
		Datetime current = nextRun.addDays(-1).addMinutes(found.minute);
		return current > Datetime.now() ? current : nextRun.addMinutes(found.minute);
	}

	/** When the step with this key last started, or null when it never has. */
	public static Datetime lastStarted(String key) {
		BarnCRM_State__c row = rows().get(rowKey(key));
		return row == null ? null : row.Last_Started__c;
	}

	// -------------------------------------------------------------------------------------
	// Org Checkup
	// -------------------------------------------------------------------------------------

	/** The labels of what is not scheduled: the nightly run. */
	public static List<String> unscheduledLabels() {
		List<String> labels = new List<String>();
		if (!isScheduled()) {
			labels.add(System.Label.Core_NightlyJobs_Title);
		}
		return labels;
	}

	/**
	 * Schedules the nightly run where it is missing. Returns the labels of what was missing.
	 */
	public static List<String> scheduleAll() {
		List<String> scheduled = unscheduledLabels();
		start();
		return scheduled;
	}

	/**
	 * Stops each named job and schedules it again to run as the running user, for jobs whose
	 * owner was deactivated: such a job stops running but keeps its trigger, so it
	 * reads as scheduled. The nightly run is scheduled again by
	 * `scheduleAll`, and the end of a running automation pause by AutomationResumeJob. Returns
	 * the names that are not scheduled afterwards.
	 */
	public static List<String> rescheduleAsRunningUser(List<String> jobNames) {
		Datetime pauseEnds = AutomationControl.pausedUntil();
		for (String name : jobNames) {
			ScheduledJobSelector.stopNamed(name);
		}
		scheduleAll();
		if (jobNames.contains(AutomationResumeJob.JOB_NAME) && pauseEnds != null) {
			AutomationResumeJob.scheduleAt(pauseEnds);
		}
		List<String> stoppedOnly = new List<String>();
		for (String name : jobNames) {
			if (!ScheduledJobSelector.isScheduled(name)) {
				stoppedOnly.add(name);
			}
		}
		return stoppedOnly;
	}

	// -------------------------------------------------------------------------------------
	// Rows
	// -------------------------------------------------------------------------------------

	/**
	 * Every job row by key (matched as job names are, ignoring case and spacing). State and Seen
	 * rows share the object and are not jobs (SettingsState), so they are left out.
	 */
	public static Map<String, BarnCRM_State__c> rows() {
		if (rowsByKey == null) {
			rowsByKey = new Map<String, BarnCRM_State__c>();
			for (BarnCRM_State__c row : [
				SELECT Id, Name, Switch__c, Last_Started__c, Last_Finished__c, Last_Outcome__c, Last_Message__c
				FROM BarnCRM_State__c
				WHERE Kind__c = NULL OR Kind__c = 'Job'
				WITH SYSTEM_MODE
				ORDER BY CreatedDate
				LIMIT 500
			]) {
				rowsByKey.put(rowKey(row.Name), row);
			}
		}
		return rowsByKey;
	}

	/** The row for this key, made (not saved) when there is none yet. */
	public static BarnCRM_State__c rowFor(String key) {
		BarnCRM_State__c row = rows().get(rowKey(key));
		if (row == null) {
			row = new BarnCRM_State__c(Name = key.left(80), Kind__c = 'Job');
			rowsByKey.put(rowKey(key), row);
		}
		return row;
	}

	/** Saves rows in system mode; a failure is logged, never thrown, so a run goes on. */
	public static void save(List<BarnCRM_State__c> changed) {
		if (changed == null || changed.isEmpty()) {
			return;
		}
		try {
			upsert as system changed;
		} catch (Exception failed) {
			ErrorLogger.log(failed, ERROR_CONTEXT);
		}
	}

	/** Forgets the rows and steps read, so the next question reads them again. */
	@NamespaceAccessible
	public static void forget() {
		rowsByKey = null;
		builtSteps = null;
	}

	private static String rowKey(String key) {
		return ScheduledJobSelector.nameKey(key);
	}
}
