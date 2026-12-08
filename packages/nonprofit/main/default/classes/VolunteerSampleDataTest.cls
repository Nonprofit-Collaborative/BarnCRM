/**
 * The Volunteers sample set, VolunteersSampleData.json, loaded and removed by Core's
 * SampleDataFile with VolunteersSampleDataHooks: the load builds jobs, a schedule, shifts,
 * sign-ups, hours in each status, skills, requirements and profiles for Core's sample people,
 * whichever way approval and attendance are set; the removal takes every one of them, reopening
 * Approved hours first, keeps what real people's records still need and names it in one Warning;
 * and Core finds the module by its file. Run as a BarnCRM admin holding Volunteers Admin, the
 * person who loads sample data.
 *
 * The stages are called directly, because a test runs only the first stage of a batch. The
 * sample people are made the way Core's loader makes them: contacts, flagged and keyed with the
 * keys the file names, in either membership mode.
 */
@IsTest(testFor='ApexClass:SampleDataFile, ApexClass:VolunteersSampleDataHooks')
private class VolunteerSampleDataTest {
	private static final String FILE = 'VolunteersSampleData';

	/** The removal's entries: hours, sign-ups, shifts, schedules, jobs, volunteer skills, requirements, skills. */
	private static final Integer REMOVE_ENTRIES = 8;

	/** The 24 of Core's sample people the file names, in key order. */
	private static final List<String> KEYS = new List<String>{
		'H001-1',
		'H001-2',
		'H001-3',
		'H002-1',
		'H002-2',
		'H002-3',
		'H002-4',
		'H002-5',
		'H002-6',
		'H003-1',
		'H003-2',
		'H004-1',
		'H004-2',
		'H005-1',
		'H005-2',
		'H006-1',
		'H006-2',
		'H006-3',
		'H007-1',
		'H007-2',
		'H007-3',
		'H007-4',
		'H008-1',
		'H008-2'
	};

	/** The reasons the file gives for what removal keeps. */
	private static final String KEPT_SIGNED_UP = 'A person outside the sample set is signed up for it.';
	private static final String KEPT_HOURS = 'A person outside the sample set has hours on it.';
	private static final String KEPT_HAS_IT = 'A person outside the sample set has it.';
	private static final String KEPT_ASKED = 'A job outside the sample set asks for it.';

	// A store value lasts one transaction, so every test method's transaction sets the record type.
	static {
		AccountKindsTestData.useRecordTypeTheUserCanUse();
	}

	@TestSetup
	static void makeAdmin() {
		System.runAs(TestUsers.adminWith(VolunteersTestData.ADMIN)) {
			AccountKindsTestData.useRecordTypeTheUserCanUse();
		}
	}

	private static User admin() {
		return TestUsers.adminWith(VolunteersTestData.ADMIN);
	}

	private static List<Contact> samplePeople(Integer howMany) {
		List<Contact> people = new List<Contact>();
		for (Integer i = 0; i < howMany; i++) {
			Contact person = HouseholdTestDataFactory.newContact('Sample', 'Person' + i);
			person.Sample_Data__c = true;
			person.Sample_Data_Key__c = KEYS[i];
			people.add(person);
		}
		insert people;
		return people;
	}

	private static SampleDataFile module() {
		return SampleDataFile.find(FILE);
	}

	private static void loadEverything() {
		SampleDataFile.LoadStages stages = new SampleDataFile.LoadStages(FILE);
		for (Integer stage = 0; stage < stages.stageCount(); stage++) {
			stages.runStage(stage);
		}
	}

	/**
	 * Every removal stage but the spare one per entry, which removes only what an earlier entry
	 * left in use (nothing here), since one transaction holds the queries of only so many stages.
	 */
	private static SampleDataFile.RemoveStages removeEverything() {
		SampleDataFile.RemoveStages stages = new SampleDataFile.RemoveStages(FILE);
		Integer stageCount = stages.stageCount() - REMOVE_ENTRIES;
		for (Integer stage = 0; stage < stageCount; stage++) {
			stages.runStage(stage);
		}
		return stages;
	}

	private static Map<String, Integer> hoursByStatus() {
		Map<String, Integer> counts = new Map<String, Integer>();
		for (AggregateResult row : [
			SELECT Status__c status, COUNT(Id) entries
			FROM Volunteer_Hours__c
			WHERE Volunteer_Job__r.Sample_Data__c = TRUE
			WITH SYSTEM_MODE
			GROUP BY Status__c
		]) {
			counts.put((String) row.get('status'), (Integer) row.get('entries'));
		}
		return counts;
	}

	private static Integer sampleRecordsLeft() {
		return [SELECT COUNT() FROM Volunteer_Job__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE] +
			[SELECT COUNT() FROM Skill__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE] +
			[
				SELECT COUNT()
				FROM Volunteer_Shift__c
				WHERE Volunteer_Job__r.Sample_Data__c = TRUE
				WITH SYSTEM_MODE
			] +
			[
				SELECT COUNT()
				FROM Shift_Schedule__c
				WHERE Job__r.Sample_Data__c = TRUE
				WITH SYSTEM_MODE
			] +
			[
				SELECT COUNT()
				FROM Volunteer_Hours__c
				WHERE Contact__r.Sample_Data__c = TRUE
				WITH SYSTEM_MODE
			] +
			[
				SELECT COUNT()
				FROM Volunteer_Skill__c
				WHERE Contact__r.Sample_Data__c = TRUE
				WITH SYSTEM_MODE
			] +
			[
				SELECT COUNT()
				FROM Volunteer_Requirement__c
				WHERE Contact__r.Sample_Data__c = TRUE
				WITH SYSTEM_MODE
			];
	}

	private static void assertTheWholeSet() {
		Assert.areEqual(3, [SELECT COUNT() FROM Volunteer_Job__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE]);
		Assert.areEqual(4, [SELECT COUNT() FROM Skill__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE]);
		Assert.areEqual(4, [SELECT COUNT() FROM Job_Skill__c WHERE Job__r.Sample_Data__c = TRUE WITH SYSTEM_MODE]);
		Assert.areEqual(
			1,
			[
				SELECT COUNT()
				FROM Shift_Schedule__c
				WHERE Job__r.Sample_Data__c = TRUE
				WITH SYSTEM_MODE
			]
		);
		Assert.areEqual(
			36,
			[SELECT COUNT() FROM Volunteer_Signup__c WHERE Status__c = 'Attended' WITH SYSTEM_MODE],
			'Three people attended each of the twelve past shifts'
		);
		Assert.areEqual(
			8,
			[
				SELECT COUNT()
				FROM Volunteer_Signup__c
				WHERE Status__c IN ('Signed up', 'Confirmed')
				WITH SYSTEM_MODE
			],
			'Two people are booked on each of the four upcoming shifts'
		);
		Map<String, Integer> statuses = hoursByStatus();
		Assert.areEqual(4, statuses.get(VolunteerHoursService.STATUS_SUBMITTED), 'Four wait');
		Assert.areEqual(2, statuses.get(VolunteerHoursService.STATUS_REJECTED), 'Two rejected');
		Assert.areEqual(54, statuses.get(VolunteerHoursService.STATUS_APPROVED), 'The rest count');
		Assert.areEqual(
			0,
			[
				SELECT COUNT()
				FROM Volunteer_Hours__c
				WHERE Status__c = :VolunteerHoursService.STATUS_REJECTED AND Rejection_Reason__c = NULL
				WITH SYSTEM_MODE
			],
			'A rejected entry says why'
		);
		Assert.areEqual(60, module().countLoaded(), 'The card counts entries: one per attendance and 24 garden ones');
		Assert.areEqual(24, [SELECT COUNT() FROM Volunteer_Skill__c WITH SYSTEM_MODE]);
		Assert.areEqual(8, [SELECT COUNT() FROM Volunteer_Requirement__c WITH SYSTEM_MODE]);
		Assert.areEqual(
			22,
			[
				SELECT COUNT()
				FROM Contact
				WHERE
					Sample_Data__c = TRUE
					AND Volunteer_Status__c = 'Active'
					AND Volunteer_Since__c != NULL
					AND Availability_Days__c != NULL
				WITH SYSTEM_MODE
			],
			'Every sample volunteer but two is Active, with a start date and free days'
		);
		Assert.areEqual(
			2,
			[SELECT COUNT() FROM Contact WHERE Volunteer_Status__c = 'Inactive' WITH SYSTEM_MODE],
			'Two have stopped'
		);
		Volunteer_Shift__c first = [
			SELECT Start_Time__c
			FROM Volunteer_Shift__c
			WHERE Volunteer_Job__r.Sample_Data__c = TRUE AND Shift_Schedule__c = NULL
			WITH SYSTEM_MODE
			ORDER BY Start_Time__c
			LIMIT 1
		];
		Assert.areEqual(
			ShiftScheduleService.toOrgDatetime(OrgDate.today().addDays(-28), Time.newInstance(9, 0, 0, 0)),
			first.Start_Time__c,
			'A shift starts at its hour in the org\'s time zone, whoever loads the set'
		);
	}

	// ------------------------------------------------------------------------- the load

	@IsTest
	static void theLoadBuildsTheWholeSetWithHoursInEveryStatus() {
		System.runAs(admin()) {
			samplePeople(24);

			Test.startTest();
			loadEverything();
			Test.stopTest();

			assertTheWholeSet();
			Assert.isTrue(
				[SELECT COUNT() FROM Volunteer_Shift__c WHERE Shift_Schedule__c != NULL WITH SYSTEM_MODE] > 0,
				'The schedule created its own shifts ahead, as any schedule does'
			);
		}
	}

	@IsTest
	static void theSameSetLoadsWithApprovalAndAttendanceHoursTurnedOff() {
		System.runAs(admin()) {
			VolunteersTestData.volunteerSettings(false, false);
			samplePeople(24);

			Test.startTest();
			loadEverything();
			Test.stopTest();

			assertTheWholeSet();
		}
	}

	@IsTest
	static void withNoSamplePeopleTheJobsStillLoadAndNothingIsBooked() {
		System.runAs(admin()) {
			Assert.areEqual('Volunteers', module().moduleName(), 'The name startAfter looks for');
			Assert.areEqual('Volunteer hours entries', module().countLabel(), 'The card has its wording');
			Assert.areEqual(0, module().countLoaded(), 'Nothing loaded yet');
			Assert.isFalse(module().hasSampleRecords(), 'No sample job or skill yet');

			Test.startTest();
			loadEverything();
			new SampleDataFile.LoadStages(FILE).finish();
			Test.stopTest();

			Assert.areEqual(3, [SELECT COUNT() FROM Volunteer_Job__c WITH SYSTEM_MODE], 'The jobs load');
			Assert.areEqual(0, [SELECT COUNT() FROM Volunteer_Signup__c WITH SYSTEM_MODE], 'Nobody to book');
			Assert.areEqual(0, [SELECT COUNT() FROM Volunteer_Hours__c WITH SYSTEM_MODE], 'Nobody to credit');
		}
	}

	// ------------------------------------------------------------------------- removal

	@IsTest
	static void removalTakesEverySampleRecordAndLeavesRealOnesAlone() {
		System.runAs(admin()) {
			VolunteersTestData.volunteerSettings(false, true);
			List<Contact> people = samplePeople(24);
			loadEverything();
			Contact realPerson = VolunteersTestData.contact('Real', null);
			Volunteer_Job__c realJob = VolunteersTestData.job('Real job');
			insert VolunteersTestData.newHours(realPerson.Id, realJob.Id, 2);
			Skill__c realSkill = new Skill__c(Name = 'Real skill', Active__c = true);
			insert realSkill;
			insert new Volunteer_Skill__c(Contact__c = realPerson.Id, Skill__c = realSkill.Id, Type__c = 'Skill');

			Test.startTest();
			removeEverything();
			Test.stopTest();

			Assert.areEqual(0, sampleRecordsLeft(), 'Every Volunteers sample record is gone');
			Assert.isFalse(module().hasSampleRecords(), 'Nothing is left to take');
			Assert.areEqual(0, removalLog().size(), 'Nothing was kept');
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Volunteer_Hours__c WHERE Volunteer_Job__c = :realJob.Id WITH SYSTEM_MODE],
				'A real entry, Approved, is untouched'
			);
			Assert.areEqual(1, [SELECT COUNT() FROM Volunteer_Skill__c WITH SYSTEM_MODE], 'The real skill stays');
			Assert.areEqual(
				people.size(),
				[SELECT COUNT() FROM Contact WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE],
				'The people are Core\'s to remove, after Volunteers'
			);
		}
	}

	/** The removal's Error Log entries. */
	private static List<Error_Log__c> removalLog() {
		return [
			SELECT Message__c, Severity__c
			FROM Error_Log__c
			WHERE Context__c = 'SampleDataFile'
			WITH SYSTEM_MODE
			ORDER BY CreatedDate, Id
		];
	}

	private static String nameOf(Id recordId) {
		return (String) Database.query('SELECT Name FROM ' + recordId.getSObjectType() + ' WHERE Id = :recordId')[0]
			.get('Name');
	}

	private static Volunteer_Job__c sampleJob(String name) {
		Volunteer_Job__c job = new Volunteer_Job__c(Name = name, Active__c = true, Sample_Data__c = true);
		insert job;
		return job;
	}

	@IsTest
	static void aRealPersonsSignupOrHoursOnASampleShiftKeepTheShiftAndItsJob() {
		System.runAs(admin()) {
			Contact sampler = samplePeople(1)[0];
			Contact realPerson = VolunteersTestData.contact('Real', null);
			Volunteer_Job__c job = sampleJob('Sample job');
			Volunteer_Shift__c booked = VolunteersTestData.newShift(job.Id, VolunteersTestData.SHIFT_START, 3);
			Volunteer_Shift__c worked = VolunteersTestData.newShift(
				job.Id,
				VolunteersTestData.SHIFT_START.addDays(1),
				3
			);
			Volunteer_Shift__c sampleOnly = VolunteersTestData.newShift(
				job.Id,
				VolunteersTestData.SHIFT_START.addDays(2),
				3
			);
			insert new List<Volunteer_Shift__c>{ booked, worked, sampleOnly };
			Volunteer_Signup__c realSignup = VolunteersTestData.newSignup(booked.Id, realPerson.Id);
			insert new List<Volunteer_Signup__c>{
				realSignup,
				VolunteersTestData.newSignup(booked.Id, sampler.Id),
				VolunteersTestData.newSignup(sampleOnly.Id, sampler.Id)
			};
			Volunteer_Hours__c realHours = VolunteersTestData.newHours(realPerson.Id, job.Id, 2);
			realHours.Volunteer_Shift__c = worked.Id;
			insert realHours;
			// A second sample job nothing real points at, with a shift a sample person was on.
			Volunteer_Job__c spare = sampleJob('Spare sample job');
			Volunteer_Shift__c spareShift = VolunteersTestData.newShift(spare.Id, VolunteersTestData.SHIFT_START, 3);
			insert spareShift;
			insert VolunteersTestData.newSignup(spareShift.Id, sampler.Id);
			// A module before Volunteers that starts no batch, so the hand-on stays out of this test.
			SampleDataModules.moduleOverride = new List<SampleDataModule>{ new StubModule(), module() };

			removeEverything().finish();
			// The Warning is published as an event; deliver it before reading the log.
			Test.getEventBus().deliver();

			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Volunteer_Job__c WHERE Id = :spare.Id WITH SYSTEM_MODE],
				'The rest is removed: a sample job nothing real points at goes'
			);
			List<Error_Log__c> log = removalLog();
			Assert.areEqual(1, log.size(), 'One entry, and no refused delete: ' + log);
			Assert.areEqual(ErrorLogger.SEVERITY_WARNING, log[0].Severity__c);
			String warning = log[0].Message__c;
			Assert.isTrue(
				warning.contains(nameOf(booked.Id) + ': ' + KEPT_SIGNED_UP),
				'It names the booked shift and why: ' + warning
			);
			Assert.isTrue(
				warning.contains(nameOf(worked.Id) + ': ' + KEPT_HOURS),
				'It names the worked shift and why: ' + warning
			);
			// The job matches both of its keep clauses; the reason named is the last one's.
			Assert.isTrue(
				warning.contains(job.Name + ': ' + KEPT_HOURS),
				'It names the job kept with them and why: ' + warning
			);
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Volunteer_Signup__c WHERE Id = :realSignup.Id WITH SYSTEM_MODE],
				'The real sign-up stays'
			);
			Assert.areEqual(
				2,
				[SELECT COUNT() FROM Volunteer_Shift__c WHERE Id IN (:booked.Id, :worked.Id) WITH SYSTEM_MODE],
				'The shifts a real person is on stay'
			);
			Assert.areEqual(
				worked.Id,
				[SELECT Volunteer_Shift__c FROM Volunteer_Hours__c WHERE Id = :realHours.Id WITH SYSTEM_MODE]
				.Volunteer_Shift__c,
				'The real entry still names its shift'
			);
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Volunteer_Signup__c WHERE Contact__c = :sampler.Id WITH SYSTEM_MODE],
				'The sample person\'s sign-ups go, on a kept shift too'
			);
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Volunteer_Shift__c WHERE Id = :sampleOnly.Id WITH SYSTEM_MODE],
				'A shift only sample people were on goes'
			);
			Assert.areEqual(1, [SELECT COUNT() FROM Volunteer_Job__c WHERE Id = :job.Id WITH SYSTEM_MODE]);
			Assert.isTrue(
				module().hasSampleRecords(),
				'The kept job still counts, so Core keeps Remove sample data offered'
			);

			// Once the real records are moved, selecting Remove sample data again finishes it.
			Test.startTest();
			delete [SELECT Id FROM Volunteer_Signup__c WHERE Id = :realSignup.Id WITH SYSTEM_MODE];
			delete [SELECT Id FROM Volunteer_Hours__c WHERE Id = :realHours.Id WITH SYSTEM_MODE];
			removeEverything();
			Test.stopTest();

			Assert.areEqual(0, [SELECT COUNT() FROM Volunteer_Job__c WHERE Id = :job.Id WITH SYSTEM_MODE]);
			Assert.isFalse(module().hasSampleRecords(), 'Nothing is left once the retry has run');
		}
	}

	@IsTest
	static void aRealPersonsVolunteerSkillOnASampleSkillKeepsTheSkill() {
		System.runAs(admin()) {
			Contact sampler = samplePeople(1)[0];
			Contact realPerson = VolunteersTestData.contact('Real', null);
			Skill__c skill = new Skill__c(Name = 'Sample skill', Active__c = true, Sample_Data__c = true);
			insert skill;
			Volunteer_Skill__c realRow = new Volunteer_Skill__c(
				Contact__c = realPerson.Id,
				Skill__c = skill.Id,
				Type__c = 'Skill'
			);
			insert new List<Volunteer_Skill__c>{
				realRow,
				new Volunteer_Skill__c(Contact__c = sampler.Id, Skill__c = skill.Id, Type__c = 'Skill')
			};

			// A real job asking for a second sample skill keeps it too; a third goes.
			Skill__c asked = new Skill__c(Name = 'Asked skill', Active__c = true, Sample_Data__c = true);
			Skill__c unused = new Skill__c(Name = 'Unused skill', Active__c = true, Sample_Data__c = true);
			insert new List<Skill__c>{ asked, unused };
			Volunteer_Job__c realJob = VolunteersTestData.job('Real job');
			insert new Job_Skill__c(Job__c = realJob.Id, Skill__c = asked.Id);

			// Volunteers as the only module, so what follows is Core's removal whichever modules this org has.
			SampleDataModules.moduleOverride = new List<SampleDataModule>{ module() };

			Test.startTest();
			removeEverything().finish();
			Test.stopTest();

			Assert.areEqual(
				1,
				[SELECT COUNT() FROM AsyncApexJob WHERE ApexClass.Name = 'SampleDataRemoveBatch'],
				'The removal carries on to Core\'s'
			);
			List<Error_Log__c> log = removalLog();
			Assert.areEqual(1, log.size(), 'One entry, and no refused delete: ' + log);
			Assert.areEqual(ErrorLogger.SEVERITY_WARNING, log[0].Severity__c);
			Assert.isTrue(
				log[0].Message__c.contains(skill.Name + ': ' + KEPT_HAS_IT),
				'It names the skill and why: ' + log[0].Message__c
			);
			Assert.isTrue(
				log[0].Message__c.contains(asked.Name + ': ' + KEPT_ASKED),
				'It names the skill a job asks for and why: ' + log[0].Message__c
			);
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Skill__c WHERE Id = :unused.Id WITH SYSTEM_MODE],
				'The rest is removed: a sample skill nothing real holds goes'
			);
			Assert.areEqual(1, [SELECT COUNT() FROM Skill__c WHERE Id = :asked.Id WITH SYSTEM_MODE], 'Kept');
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Volunteer_Skill__c WHERE Id = :realRow.Id WITH SYSTEM_MODE],
				'The real person\'s skill stays'
			);
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Volunteer_Skill__c WHERE Contact__c = :sampler.Id WITH SYSTEM_MODE],
				'The sample person\'s skill goes'
			);
			Assert.areEqual(1, [SELECT COUNT() FROM Skill__c WHERE Id = :skill.Id WITH SYSTEM_MODE], 'Kept');
		}
	}

	@IsTest
	static void twoHundredFiftyOneApprovedSampleEntriesAreReopenedAndRemoved() {
		System.runAs(admin()) {
			VolunteersTestData.volunteerSettings(false, true);
			Contact person = samplePeople(1)[0];
			Volunteer_Job__c job = sampleJob('Sample job');
			List<Volunteer_Hours__c> entries = new List<Volunteer_Hours__c>();
			for (Integer i = 0; i < 251; i++) {
				entries.add(VolunteersTestData.newHours(person.Id, job.Id, 1));
			}
			insert entries;
			Assert.areEqual(251, hoursByStatus().get(VolunteerHoursService.STATUS_APPROVED));

			Test.startTest();
			Integer stageCount = new SampleDataFile.RemoveStages(FILE).stageCount();
			removeEverything();
			Test.stopTest();

			Assert.areEqual(
				REMOVE_ENTRIES + 3,
				stageCount,
				'Two chunks of hours and one of jobs, and a spare stage for each entry'
			);
			Assert.areEqual(0, sampleRecordsLeft(), 'Every entry and the job are gone');
			Assert.areEqual(0, removalLog().size(), 'None was refused');
		}
	}

	@IsTest
	static void personAccountsAndJunctionModeAreSafe() {
		System.runAs(admin()) {
			HouseholdTestDataFactory.junctionSettingsWithoutAutomaticHouseholds();
			Account realPerson = VolunteersTestData.personAccount('Okafor');
			Volunteer_Job__c realJob = VolunteersTestData.job('Real job');
			if (realPerson != null) {
				Volunteer_Hours__c entry = VolunteersTestData.newHours(null, realJob.Id, 2);
				entry.Account__c = realPerson.Id;
				insert entry;
			}
			samplePeople(24);
			loadEverything();
			Assert.areEqual(60, module().countLoaded(), 'Loaded on contacts');

			Test.startTest();
			removeEverything();
			Test.stopTest();

			Assert.areEqual(0, sampleRecordsLeft(), 'Removed in junction mode too');
			Assert.areEqual(
				realPerson == null ? 0 : 1,
				[SELECT COUNT() FROM Volunteer_Hours__c WHERE Volunteer_Job__c = :realJob.Id WITH SYSTEM_MODE],
				'A person account\'s own entry is never sample data'
			);
		}
	}

	// ------------------------------------------------------------------------- batches and hand-on

	@IsTest
	static void enqueueLoadStartsTheStageBatch() {
		System.runAs(admin()) {
			Test.startTest();
			module().enqueueLoad();
			Test.stopTest();

			Assert.areEqual(1, [SELECT COUNT() FROM AsyncApexJob WHERE ApexClass.Name = 'SampleDataStageBatch']);
			Assert.areEqual(4, [SELECT COUNT() FROM Skill__c WITH SYSTEM_MODE], 'Its first stage loads the skills');
		}
	}

	@IsTest
	static void enqueueRemoveStartsTheRemovalBatch() {
		System.runAs(admin()) {
			Test.startTest();
			module().enqueueRemove();
			Test.stopTest();

			// With nothing to remove it finishes at once and hands on, so two batches may run.
			Assert.isTrue(
				[SELECT COUNT() FROM AsyncApexJob WHERE ApexClass.Name = 'SampleDataRemoveBatch'] >= 1,
				'The Volunteers removal runs in Core\'s removal batch'
			);
		}
	}

	@IsTest
	static void theRemovalHandsOnToTheModuleBefore() {
		System.runAs(admin()) {
			// The module before Volunteers, its removal's next step whatever this org installs.
			SampleDataModules.moduleOverride = new List<SampleDataModule>{ new StubModule(), module() };

			Test.startTest();
			new SampleDataFile.RemoveStages(FILE).finish();
			Test.stopTest();

			Assert.isTrue(removeEnqueued, 'The module before Volunteers removes its records next');
		}
	}

	@IsTest
	static void theHookRefusesAnUnknownActionAndReopensNothingForNoIds() {
		System.runAs(admin()) {
			VolunteersSampleDataHooks hooks = new VolunteersSampleDataHooks();
			Assert.isNull(hooks.run('reopenApprovedHours', null), 'After a chunk there is nothing to reopen');
			try {
				hooks.run('noSuchAction', null);
				Assert.fail('An action the hook does not know is an error');
			} catch (IllegalArgumentException expected) {
				Assert.areEqual('noSuchAction', expected.getMessage());
			}
		}
	}

	/** A module loaded before Volunteers that records whether its removal was started. */
	private class StubModule implements SampleDataModule {
		public String moduleName() {
			return 'Stub';
		}
		public String countLabel() {
			return 'Stubs';
		}
		public Integer countLoaded() {
			return 0;
		}
		public Boolean hasSampleRecords() {
			return false;
		}
		public void enqueueLoad() {
			return;
		}
		public void enqueueRemove() {
			removeEnqueued = true;
		}
	}

	private static Boolean removeEnqueued = false;
}
