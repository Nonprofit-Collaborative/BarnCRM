/**
 * Archive rules: the rule panel through its controller, the typed count
 * that turns a schedule on, the permission refusal, and the nightly step that starts due rules.
 *
 * The big object is replaced by `ArchiveStoreMemory`, and each link is run in turn by the test,
 * since an Apex test can neither write a big object nor chain queueables.
 */
@IsTest(testFor='ApexClass:ArchiveRuleService, ApexClass:ArchiveController, ApexClass:ArchiveRulesStep')
private class ArchiveRuleServiceTest {
	@TestSetup
	// runs-as: deploying user (creates the test users themselves)
	static void createUsers() {
		TestUsers.adminWith('Archive_Admin');
		archivist();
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

	private static User archivist() {
		return TestUsers.withPermissionSets(
			new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Bulk_Delete', 'Archive_Admin' }
		);
	}

	/** Runs start without the backup before them: these tests drive the archive alone. */
	private static void skipBackups() {
		TestDataFactory.defaultSettings();
		TestDataFactory.putSetting('Skip_Backup_Before_Archive__c', true);
	}

	private static void makePeople(Integer howMany) {
		DataProtectedFields.useTargetsForTest(new Map<String, Set<String>>());
		BigObjectArchiveJob.childObjectsForTest = new Set<String>{ 'Contact' };
		List<Contact> people = new List<Contact>{
			TestDataFactory.person(new Contact(LastName = 'Staff Person', Title = 'Staff'))
		};
		for (Integer index = 0; index < howMany; index++) {
			people.add(TestDataFactory.person(new Contact(LastName = 'Archived ' + index, Title = 'Volunteer')));
		}
		insert people;
	}

	/** Runs every queued link until the chain ends. */
	private static void drain() {
		Integer ran = 0;
		while (!BigObjectArchiveJob.queuedForTest.isEmpty()) {
			Queueable next = (Queueable) BigObjectArchiveJob.queuedForTest.remove(0);
			next.execute(null);
			ran++;
			System.Assert.isTrue(ran < 50, 'The chain ends');
		}
	}

	@IsTest
	static void rulePanelSavesPreviewsAndRuns() {
		System.runAs(TestUsers.adminWith('Archive_Admin')) {
			makePeople(2);
			skipBackups();
		}
		ArchiveStoreMemory.install();
		BigObjectArchiveJob.queuedForTest = new List<Object>();
		System.runAs(archivist()) {
			Saved_Query__c query = new Saved_Query__c(
				Name = 'Volunteers',
				Object_Name__c = 'Contact',
				Query_JSON__c = VOLUNTEERS
			);
			insert as user query;
			ArchiveRuleService.Panel panel = ArchiveController.getRules();
			System.Assert.areEqual(1, panel.candidates.size(), 'The person own query is a candidate');
			System.Assert.areEqual(0, panel.rules.size(), 'No rule yet');
			System.Assert.areEqual(3, panel.destinations.size(), 'Three destinations');

			ArchiveRules.Rule weekly = new ArchiveRules.Rule();
			weekly.destination = ArchiveRules.BIG_OBJECT;
			weekly.frequency = ArchiveRules.WEEKLY;
			weekly.weekday = 2;
			try {
				ArchiveController.saveRule(query.Id, JSON.serialize(weekly), 5);
				System.Assert.fail('Turning a schedule on needs the current count');
			} catch (AuraHandledException expected) {
				System.Assert.isTrue(expected.getMessage().contains('2'), 'Names the count: ' + expected.getMessage());
			}
			panel = ArchiveController.saveRule(query.Id, JSON.serialize(weekly), 2);
			System.Assert.areEqual(1, panel.rules.size(), 'Now a rule');
			System.Assert.areEqual(ArchiveRules.WEEKLY, panel.rules[0].rule.frequency, 'Weekly');
			System.Assert.isNotNull(panel.rules[0].nextRun, 'A next run day');

			// Read as JSON: the preview's count is Core's `@AuraEnabled` field.
			Map<String, Object> preview = (Map<String, Object>) JSON.deserializeUntyped(
				JSON.serialize(ArchiveController.previewRule(query.Id))
			);
			System.Assert.areEqual(2, preview.get('count'), 'The preview counts');

			// The run and what follows get their own limits, as a person's later clicks would.
			Test.startTest();
			panel = ArchiveController.runRule(query.Id, 2);
			drain();
			panel = ArchiveController.getRules();
			System.Assert.areEqual(1, panel.runs.size(), 'The run is listed');
			System.Assert.areEqual(2, panel.runs[0].moved, 'Two moved');
			System.Assert.areEqual(2, panel.archivedCount, 'Counted');

			panel = ArchiveController.saveRule(query.Id, null, null);
			System.Assert.areEqual(0, panel.rules.size(), 'Taken off');
			try {
				ArchiveController.runRule(query.Id, 1);
				System.Assert.fail('Not a rule any more');
			} catch (AuraHandledException expected) {
				System.Assert.isTrue(String.isNotBlank(expected.getMessage()), 'Refused');
			}
			Test.stopTest();
		}
	}

	/**
	 * Emptying the Recycle Bin after each run is turned on with the typed count, kept on the rule,
	 * and done by the big object run, whose log says so. (A test cannot see the bin emptied.)
	 */
	@IsTest
	static void aRuleThatEmptiesTheRecycleBinNeedsTheCountAndSaysSo() {
		System.runAs(TestUsers.adminWith('Archive_Admin')) {
			makePeople(2);
			skipBackups();
		}
		ArchiveStoreMemory.install();
		BigObjectArchiveJob.queuedForTest = new List<Object>();
		System.runAs(archivist()) {
			Saved_Query__c query = new Saved_Query__c(
				Name = 'Volunteers',
				Object_Name__c = 'Contact',
				Query_JSON__c = VOLUNTEERS
			);
			insert as user query;
			ArchiveRules.Rule emptying = new ArchiveRules.Rule();
			emptying.destination = ArchiveRules.BIG_OBJECT;
			emptying.emptyRecycleBin = true;
			try {
				ArchiveController.saveRule(query.Id, JSON.serialize(emptying), null);
				System.Assert.fail('Emptying the Recycle Bin needs the current count');
			} catch (AuraHandledException expected) {
				System.Assert.areEqual(
					BarnHelp.text('AdminData', 'Core_ArchiveRules_ErrorEmptyBinConfirm', new List<Object>{ '2' }),
					expected.getMessage()
				);
			}
			ArchiveRuleService.Panel panel = ArchiveController.saveRule(query.Id, JSON.serialize(emptying), 2);
			System.Assert.isTrue(panel.rules[0].rule.emptyRecycleBin, 'Kept on the rule');
			// Saved again unchanged, nothing new is turned on, so no count is asked.
			ArchiveController.saveRule(query.Id, JSON.serialize(emptying), null);

			Test.startTest();
			ArchiveController.runRule(query.Id, 2);
			drain();
			panel = ArchiveController.getRules();
			Test.stopTest();

			System.Assert.areEqual(2, panel.runs[0].moved, 'Two moved');
			System.Assert.isTrue(
				panel.runs[0]
					.log
					.contains(
						String.format(BarnHelp.text('Core', 'Core_Archive_LogEmptied'), new List<Object>{ '2', '0' })
					),
				'The log says the deleted records were emptied from the Recycle Bin: ' + panel.runs[0].log
			);
		}
	}

	@IsTest
	static void aRuleStillRunningIsNotStartedAgain() {
		System.runAs(TestUsers.adminWith('Archive_Admin')) {
			makePeople(2);
			skipBackups();
		}
		ArchiveStoreMemory.install();
		BigObjectArchiveJob.queuedForTest = new List<Object>();
		String running = BarnHelp.text('AdminData', 'Core_ArchiveRules_ErrorRunning');
		System.runAs(archivist()) {
			ArchiveRules.Rule settings = new ArchiveRules.Rule();
			settings.destination = ArchiveRules.BIG_OBJECT;
			Saved_Query__c query = new Saved_Query__c(
				Name = 'Old Volunteers',
				Object_Name__c = 'Contact',
				Query_JSON__c = ArchiveRules.withRule(VOLUNTEERS, settings)
			);
			insert as user query;
			Test.startTest();
			ArchiveRuleService.Panel panel = ArchiveController.runRule(query.Id, 2);
			System.Assert.isTrue(panel.rules[0].running, 'The panel knows the rule is running');
			try {
				ArchiveController.runRule(query.Id, 2);
				System.Assert.fail('A second Run Now waits for the first');
			} catch (AuraHandledException expected) {
				System.Assert.isTrue(expected.getMessage().contains(running), expected.getMessage());
			}
			System.Assert.isFalse(ArchiveRuleService.runDueRule(query.Id), 'The nightly run does not start it either');
			try {
				new ArchiveToBigObject().start(new ArchiveRun(query.Id, query.Name, query.Query_JSON__c, 'Contact', 2));
				System.Assert.fail('Nor the destination itself');
			} catch (ArchiveRules.ArchiveRuleException expected) {
				System.Assert.areEqual(running, expected.getMessage(), 'In plain words');
			}
			drain();
			System.Assert.isFalse(ArchiveController.getRules().rules[0].running, 'Free once the run ends');
			Test.stopTest();
		}
	}

	@IsTest
	static void refusesPeopleWithoutThePermissions() {
		System.runAs(TestUsers.standardUserWith('Staff', new List<String>{ 'BarnCRM_Staff' })) {
			try {
				ArchiveController.getRules();
				System.Assert.fail('Staff may not use archive rules');
			} catch (AuraHandledException expected) {
				System.Assert.isTrue(String.isNotBlank(expected.getMessage()), 'Refused with a reason');
			}
		}
	}

	@IsTest
	static void nightlyStepStartsDueRules() {
		System.runAs(TestUsers.adminWith('Archive_Admin')) {
			makePeople(2);
			skipBackups();
		}
		ArchiveStoreMemory store = ArchiveStoreMemory.install();
		BigObjectArchiveJob.queuedForTest = new List<Object>();
		System.runAs(archivist()) {
			ArchiveRules.Rule settings = new ArchiveRules.Rule();
			settings.destination = ArchiveRules.BIG_OBJECT;
			settings.frequency = ArchiveRules.DAILY;
			Saved_Query__c query = new Saved_Query__c(
				Name = 'Old Volunteers',
				Object_Name__c = 'Contact',
				Query_JSON__c = ArchiveRules.withRule(VOLUNTEERS, settings)
			);
			insert as user query;
			System.Assert.areEqual(
				new Set<Id>{ query.Id },
				ArchiveRuleService.dueRuleIds(OrgDate.today()),
				'Due daily'
			);
			NightlyStep step = ArchiveRulesStep.step();
			System.Assert.areEqual(ArchiveRulesStep.JOB_NAME, step.key, 'The step key');
			System.Assert.isTrue(step.hasSwitch(), 'The step has a switch');
			// The step starts a batch of the due rules; each chunk starts one rule's run.
			Test.startTest();
			step.run();
			Test.stopTest();
			drain();
		}
		System.Assert.areEqual(2, store.rowsByKey.size(), 'The daily rule ran');
		System.Assert.areEqual(1, [SELECT COUNT() FROM Contact WITH SYSTEM_MODE], 'Its records went');
		System.runAs(archivist()) {
			Id ruleId = [SELECT Id FROM Saved_Query__c WITH SYSTEM_MODE LIMIT 1].Id;
			System.Assert.isFalse(ArchiveRuleService.runDueRule(ruleId), 'Nothing matches now');
		}
	}

	private static Saved_Query__c dailyRule(String name, Id ownerId) {
		ArchiveRules.Rule settings = new ArchiveRules.Rule();
		settings.destination = ArchiveRules.BIG_OBJECT;
		settings.frequency = ArchiveRules.DAILY;
		return new Saved_Query__c(
			Name = name,
			Object_Name__c = 'Contact',
			Query_JSON__c = ArchiveRules.withRule(VOLUNTEERS, settings),
			OwnerId = ownerId
		);
	}

	@IsTest
	static void aScheduledRuleWhoseOwnerLeftOrLostAccessIsSkipped() {
		User leaver;
		User staff;
		System.runAs(TestUsers.adminWith('Archive_Admin')) {
			leaver = TestUsers.onRunningProfileWith(
				'Leaver',
				new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Bulk_Delete' }
			);
			// Find and Export reads saved queries, so the rule can be theirs (Salesforce refuses
			// an owner who cannot read the record); it still lacks Bulk Delete and archive admin.
			staff = TestUsers.standardUserWith(
				'Staffer',
				new List<String>{ 'BarnCRM_Staff', 'BarnCRM_Record_Finder_And_Export' }
			);
		}
		Saved_Query__c leaverRule = dailyRule('Leaver Rule', leaver.Id);
		Saved_Query__c staffRule = dailyRule('Staff Rule', staff.Id);
		System.runAs(TestUsers.adminWith('Archive_Admin')) {
			makePeople(2);
			insert as system new List<Saved_Query__c>{ leaverRule, staffRule };
		}
		System.runAs(TestUsers.setupRunner()) {
			update as system new User(Id = leaver.Id, IsActive = false);
		}
		System.Assert.isFalse(
			[SELECT IsActive FROM User WHERE Id = :leaver.Id WITH SYSTEM_MODE].IsActive,
			'The leaver has left'
		);
		ArchiveStoreMemory store = ArchiveStoreMemory.install();
		BigObjectArchiveJob.queuedForTest = new List<Object>();
		System.runAs(archivist()) {
			System.Assert.isNull(
				ArchiveRuleService.ownerProblem(UserInfo.getUserId(), ArchiveRules.BIG_OBJECT),
				'A person who holds every permission may have the rule run'
			);
		}
		// The nightly run is the administrator who scheduled it, who sees every rule (rules are
		// private to their owners, and system mode keeps the class's sharing).
		System.runAs(TestUsers.setupRunner()) {
			System.Assert.isFalse(ArchiveRuleService.runDueRule(leaverRule.Id), 'An inactive owner: skipped');
			System.Assert.isFalse(ArchiveRuleService.runDueRule(staffRule.Id), 'An owner without access: skipped');
			Test.getEventBus().deliver();
		}
		System.Assert.isTrue(BigObjectArchiveJob.queuedForTest.isEmpty(), 'Neither run started');
		System.Assert.isTrue(store.rowsByKey.isEmpty(), 'Nothing archived');
		System.Assert.areEqual(3, [SELECT COUNT() FROM Contact WITH SYSTEM_MODE], 'Nothing deleted');
		Map<String, String> logByRule = new Map<String, String>();
		for (Data_Job__c job : [
			SELECT Status__c, Run_Log__c, Operation_JSON__c
			FROM Data_Job__c
			WHERE Operation__c = :BigObjectArchiveJob.OPERATION_ARCHIVE
			WITH SYSTEM_MODE
		]) {
			System.Assert.areEqual(ImportBatchService.STATUS_FAILED, job.Status__c, 'A skipped run shows as Failed');
			logByRule.put(
				(String) ((Map<String, Object>) JSON.deserializeUntyped(job.Operation_JSON__c)).get('name'),
				job.Run_Log__c
			);
		}
		String inactive = BarnHelp.text('AdminData', 'Core_ArchiveRules_SkipInactive', new List<Object>{ 'X' })
			.substringAfter('X');
		// A run that did not reach the owner check says why only in the Error Log.
		List<String> logged = new List<String>();
		for (Error_Log__c entry : [
			SELECT Context__c, Message__c, Technical_Detail__c
			FROM Error_Log__c
			WITH SYSTEM_MODE
		]) {
			logged.add(entry.Context__c + ': ' + entry.Message__c + ' ' + entry.Technical_Detail__c);
		}
		System.Assert.isTrue(
			logByRule.containsKey('Leaver Rule') && logByRule.get('Leaver Rule').contains(inactive),
			'Says the owner is inactive: ' + logByRule + ' Error Log: ' + String.join(logged, ' | ')
		);
		String noAccess = BarnHelp.text('AdminData', 'Core_ArchiveRules_SkipPermissions', new List<Object>{ 'X', 'Y' })
			.substringBetween('X', 'Y');
		System.Assert.isTrue(logByRule.get('Staff Rule').contains(noAccess), 'Says what the owner lacks: ' + logByRule);
		System.Assert.areEqual(
			2,
			[
				SELECT COUNT()
				FROM Error_Log__c
				WHERE Severity__c = :ErrorLogger.SEVERITY_WARNING AND Context__c = 'ArchiveRuleService'
				WITH SYSTEM_MODE
			],
			'Each skip is on the Error Log too'
		);
	}
}
