/**
 * Core's access sync for every module, read from the catalog: the nightly
 * check asks every module with sets, Turn on only that module, a pass runs the module's own
 * step, a failing step never stops it, nothing runs while the module is off, and the install
 * gives the installer the admin sets. No module is needed: the catalog is supplied in memory.
 */
@IsTest(testFor='ApexClass:ModuleAccessSyncs, ApexClass:ModuleExtensions')
private class ModuleAccessSyncsTest {
	@TestSetup
	static void createAdmin() {
		TestUsers.admin();
	}

	private class StepFailedException extends Exception {
	}

	/** A module step that counts its runs, and can fail. */
	private class CountingStep implements ModuleAccessStep {
		public Integer runs = 0;
		public Boolean fails = false;

		public void afterSync() {
			runs++;
			if (fails) {
				throw new StepFailedException('Step failed');
			}
		}
	}

	/** Two example modules whose sets are not installed, and one with no sets. */
	private static void catalogOf() {
		ModuleExtensions.catalogOverride = new List<BarnCRM_Module__mdt>{
			new BarnCRM_Module__mdt(
				DeveloperName = 'Example_A',
				Access_By_Permission_Set__c = 'Example_A_Admin=BarnCRM_Admin',
				Access_By_Role__c = 'Example_A_Staff=Team_Member,Fundraising_Staff_Group'
			),
			new BarnCRM_Module__mdt(DeveloperName = 'Example_B', Access_By_Role__c = 'Example_B_Staff=Team_Member'),
			new BarnCRM_Module__mdt(DeveloperName = 'Example_None')
		};
	}

	private static Integer loggedFor(String context) {
		return [SELECT COUNT() FROM Error_Log__c WHERE Context__c = :context WITH SYSTEM_MODE];
	}

	/** Example_A and Example_B installed; a third module with sets, Example_C, is not. */
	private static void installedCatalog() {
		catalogOf();
		ModuleExtensions.catalogOverride.add(
			new BarnCRM_Module__mdt(DeveloperName = 'Example_C', Access_By_Role__c = 'Example_C_Staff=Team_Member')
		);
		ModuleDetectionService.installedOverride.put('Example_A', true);
		ModuleDetectionService.installedOverride.put('Example_B', true);
		ModuleDetectionService.installedOverride.put('Example_C', false);
	}

	/** What the queued link below saw, kept in statics: a queued job runs on a copy of itself. */
	private static String phaseAfterLink;
	private static String failureAfterLink;
	private static Boolean linkFinished = false;

	/** Runs the nightly run's next link inside a queued job, as the run's own `Link` does. */
	private class RunLink implements Queueable {
		private final NightlyRun run;
		RunLink(NightlyRun run) {
			this.run = run;
		}
		public void execute(QueueableContext context) {
			run.advance();
			phaseAfterLink = run.phase;
			failureAfterLink = run.failure;
			linkFinished = true;
		}
	}

	@IsTest
	static void theNightlyCheckAsksEveryInstalledModuleWithSetsInOneJob() {
		System.runAs(TestUsers.admin()) {
			installedCatalog();

			Test.startTest();
			new TabAccessService.NightlyCheck().execute(null);
			Test.stopTest();

			Assert.areEqual(
				new List<String>{ 'Example_A', 'Example_B' },
				ModuleAccessSyncs.requested,
				'Every installed module that names sets, in catalog order, and no other'
			);
			Assert.areEqual(1, ModuleAccessSyncs.walksQueued, 'One queued job walks them all');
			Assert.isFalse(TabAccessService.requested, 'The account tab sync is part of that job, not one of its own');
		}
	}

	@IsTest
	static void theAccessPageSkipsModulesThatAreNotInstalled() {
		System.runAs(TestUsers.admin()) {
			installedCatalog();

			Test.startTest();
			ModuleAccessSyncs.requestAll();
			Test.stopTest();

			Assert.isFalse(ModuleAccessSyncs.requested.contains('Example_C'), 'A module not installed is skipped');
			Assert.areEqual(2, ModuleAccessSyncs.requested.size(), 'The two installed modules are asked');
			Assert.areEqual(1, ModuleAccessSyncs.walksQueued, 'As one queued job');
		}
	}

	@IsTest
	static void theWalkSyncsTheTabsThenEachModuleInTurnOneStepAJob() {
		System.runAs(TestUsers.admin()) {
			installedCatalog();
			CountingStep stepA = new CountingStep();
			CountingStep stepB = new CountingStep();
			ModuleExtensions.stubForTest(ModuleAccessStep.class, 'Example_A', stepA, true);
			ModuleExtensions.stubForTest(ModuleAccessStep.class, 'Example_B', stepB, true);
			ModuleAccessSyncs.AllJob job = new ModuleAccessSyncs.AllJob(
				true,
				new List<String>{ 'Example_A', 'Example_B' },
				0,
				null,
				null
			);
			Integer jobs = 0;
			Integer moduleRunsAfterFirst;

			Test.startTest();
			// A test cannot chain queued jobs, so each job's successor is run here in turn.
			while (job != null && jobs < 10) {
				job.execute(null);
				jobs++;
				if (jobs == 1) {
					moduleRunsAfterFirst = stepA.runs + stepB.runs;
				}
				job = job.following;
			}
			Test.stopTest();

			Assert.areEqual(0, moduleRunsAfterFirst, 'The first job syncs the account tabs only');
			Assert.areEqual(3, jobs, 'The tabs, then one job per module, each queuing the next');
			Assert.areEqual(1, stepA.runs, 'Example_A synced once');
			Assert.areEqual(1, stepB.runs, 'Example_B synced once');
		}
	}

	@IsTest
	static void aWalkAtTheChainDepthLimitGoesOnFromAScheduledJob() {
		System.runAs(TestUsers.admin()) {
			ModuleAccessSyncs.AllJob rest = new ModuleAccessSyncs.AllJob(
				false,
				new List<String>{ 'Example_A' },
				0,
				null,
				null
			);

			Test.startTest();
			ModuleAccessSyncs.stackDepthForTest = 4;
			Boolean belowLimit = ModuleAccessSyncs.atChainDepthLimit();
			ModuleAccessSyncs.stackDepthForTest = 5;
			Boolean atLimit = ModuleAccessSyncs.atChainDepthLimit();
			Id triggerId = ModuleAccessSyncs.scheduleRestart(rest);
			Test.stopTest();

			Assert.isFalse(belowLimit, 'Below five the walk queues its next job');
			Assert.isTrue(atLimit, 'At five, the lowest limit any org has, it stops queuing');
			Assert.isNotNull(triggerId, 'The rest is scheduled');
			Assert.areEqual(
				1,
				// The org's own scheduled jobs show in a test too, so only this one is counted.
				[
					SELECT COUNT()
					FROM CronTrigger
					WHERE Id = :triggerId AND CronJobDetail.Name LIKE 'BarnCRM Module Access Sync %'
				],
				'A one-time job carries the walk on'
			);
		}
	}

	@IsTest
	static void theScheduledRestartQueuesTheRestAndRemovesItself() {
		System.runAs(TestUsers.admin()) {
			ModuleAccessSyncs.AllJob rest = new ModuleAccessSyncs.AllJob(
				false,
				new List<String>{ 'Example_A' },
				0,
				null,
				null
			);
			Id triggerId = ModuleAccessSyncs.scheduleRestart(rest);

			Test.startTest();
			new ModuleAccessSyncs.WalkRestart(rest).execute(new RestartContext(triggerId));
			Test.stopTest();

			Assert.areEqual(
				0,
				[SELECT COUNT() FROM CronTrigger WHERE Id = :triggerId],
				'The spent job removes its own trigger'
			);
		}
	}

	private class RestartContext implements SchedulableContext {
		private final Id triggerId;

		RestartContext(Id triggerId) {
			this.triggerId = triggerId;
		}

		public Id getTriggerId() {
			return triggerId;
		}
	}

	@IsTest
	static void theNightlyStepRunsInsideTheRunsQueuedLink() {
		System.runAs(TestUsers.admin()) {
			installedCatalog();
			NightlyRun.chain = false;
			List<NightlyStep> steps = new List<NightlyStep>{
				new NightlyStep(TabAccessService.STEP_KEY, 'Access', 0, 0, new TabAccessService.NightlyCheck())
			};
			NightlyJobs.overrideStepsForTest(steps);
			NightlyJobs.forget();
			NightlyJobs.overrideStepsForTest(steps);
			NightlyRun run = new NightlyRun();
			run.begin();
			run.advance();
			Assert.areEqual(NightlyRun.RUN, run.phase, 'The access step is due');

			Test.startTest();
			// A queued job may queue only one more, which the step must not go past.
			System.enqueueJob(new RunLink(run));
			Test.stopTest();

			Assert.isTrue(linkFinished, 'The link ran to its end');
			Assert.isNull(failureAfterLink, 'The step did not fail');
			Assert.areEqual(NightlyRun.WAIT, phaseAfterLink, 'The link lived on to wait for the step');
			Assert.areEqual(1, ModuleAccessSyncs.walksQueued, 'The step queued one job');
			Assert.isFalse(TabAccessService.requested, 'And no separate tab job');
			Assert.areEqual(
				new List<String>{ 'Example_A', 'Example_B' },
				ModuleAccessSyncs.requested,
				'For both installed modules'
			);
		}
	}

	@IsTest
	static void turningOnAsksOnlyThatModule() {
		System.runAs(TestUsers.admin()) {
			catalogOf();

			Test.startTest();
			ModuleAccessSyncs.requestFor('example_b');
			ModuleAccessSyncs.requestFor('Example_None');
			ModuleAccessSyncs.requestFor('Example_Absent');
			Test.stopTest();

			Assert.areEqual(
				new List<String>{ 'Example_B' },
				ModuleAccessSyncs.requested,
				'Only the module turned on, and only when it names sets'
			);
		}
	}

	@IsTest
	static void aPassRunsTheModuleStepAndAFailureIsLogged() {
		System.runAs(TestUsers.admin()) {
			catalogOf();
			CountingStep step = new CountingStep();
			step.fails = true;
			ModuleExtensions.stubForTest(ModuleAccessStep.class, 'Example_A', step, true);

			Test.startTest();
			Boolean more = ModuleAccessSyncs.syncOnce('Example_A');
			Test.stopTest();

			Assert.isFalse(more, 'Sets that are not installed leave nothing to give');
			Assert.areEqual(1, step.runs, 'The module step ran once after the pass');
			Assert.areEqual(1, loggedFor('Example_AAccessSync'), 'Its failure is logged');
		}
	}

	@IsTest
	static void givesNothingWhileTheModuleIsOff() {
		System.runAs(TestUsers.admin()) {
			catalogOf();
			CountingStep step = new CountingStep();
			ModuleExtensions.stubForTest(ModuleAccessStep.class, 'Example_A', step, true);
			TestDataFactory.putSetting('Modules_Turned_Off__c', 'Example_A');

			Test.startTest();
			Boolean more = ModuleAccessSyncs.syncOnce('Example_A');
			Test.stopTest();

			Assert.isFalse(more, 'Nothing to do');
			Assert.areEqual(0, step.runs, 'Not even the module step');
		}
	}

	@IsTest
	static void theAdminSetsAreThoseGivenToBarnCrmAdminHolders() {
		// runs-as: deploying user (pure logic over in-memory catalog rows, no DML or SOQL)
		catalogOf();
		Assert.areEqual(
			new List<String>{ 'Example_A_Admin' },
			ModuleAccessSyncs.adminSets('Example_A'),
			'The installer gets what BarnCRM Admin holders get'
		);
		Assert.isTrue(ModuleAccessSyncs.adminSets('Example_B').isEmpty(), 'Roles only: none');
	}

	@IsTest
	static void theInstallQueuesTheInstallerGrantAndTheSync() {
		System.runAs(TestUsers.admin()) {
			catalogOf();
			CountingStep step = new CountingStep();
			ModuleExtensions.stubForTest(ModuleAccessStep.class, 'Example_A', step, true);

			Test.startTest();
			ModuleAccessSyncs.setUp('Example_A', UserInfo.getUserId());
			Test.stopTest();

			Assert.areEqual(new List<String>{ 'Example_A' }, ModuleAccessSyncs.requested, 'Queued');
			Assert.areEqual(1, step.runs, 'The queued job ran the sync after the grant');
		}
	}

	@IsTest
	static void theWrittenMapsAreRead() {
		// runs-as: deploying user (pure parsing of a text value, no data access)
		Map<String, List<String>> bySet = ModuleExtensions.parseMap(
			' A_Admin = BarnCRM_Admin ; A_Staff=Team_Member, Fundraising_Staff_Group;;=Lost'
		);
		Assert.areEqual(new List<String>{ 'A_Admin', 'A_Staff' }, new List<String>(bySet.keySet()));
		Assert.areEqual(
			new List<String>{ 'Team_Member', 'Fundraising_Staff_Group' },
			bySet.get('A_Staff'),
			'Holders trimmed, in written order'
		);
		Assert.isTrue(ModuleExtensions.parseMap(null).isEmpty(), 'Empty means none');
	}
}
