/**
 * The Fundraising sample set, GivingSampleData.json, loaded and removed by Core's SampleDataFile
 * with GivingSampleDataHooks. Each test loads the shipped file cut down to the records of a few
 * sample people (every record whose donor or parent is not among them is left out, as the
 * loader itself leaves it out), so the records are the real ones and a test inserts a few dozen
 * gifts rather than seven hundred.
 *
 * The stages are called directly, because an Apex test runs only the first stage of a batch.
 * The sample people are made the way Core's loader makes them: flagged and keyed, the
 * organization of the record type the org chose for organizations.
 */
@IsTest(testFor='ApexClass:SampleDataFile, ApexClass:GivingSampleDataHooks')
private class GivingSampleDataTest {
	private static final String FILE = 'GivingSampleData';

	/** The sample people whose records the cut-down file keeps; O005 is an organization. */
	private static final List<String> PERSON_KEYS = new List<String>{
		'H112-1',
		'H132-2',
		'H067-1',
		'H006-1',
		'H001-2',
		'H004-1',
		'H004-2'
	};
	private static final String ORGANIZATION_KEY = 'O005';

	/** What the cut-down file holds for these people. */
	private static final Integer GIFTS = 33;
	private static final Integer ALLOCATIONS = 35;

	/** The removal's entries: asks, refunds and matches, gifts, commitments, appeals, funds. */
	private static final Integer REMOVE_ENTRIES = 6;

	// A store value lasts one transaction, so every test method's transaction sets the record type.
	static {
		AccountKindsTestData.useRecordTypeTheUserCanUse();
	}

	@TestSetup
	static void createTestUser() {
		System.runAs(admin()) {
			AccountKindsTestData.useRecordTypeTheUserCanUse();
		}
	}

	private static User admin() {
		return TestUsers.adminWith('Fundraising_Admin');
	}

	/** The people, each in a household of their own key, and the organization. */
	private static void insertSamplePeople() {
		Map<String, Account> households = new Map<String, Account>();
		for (String key : PERSON_KEYS) {
			String householdKey = key.substringBefore('-');
			households.put(
				householdKey,
				TestDataFactory.household(
					new Account(
						Name = 'Sample ' + householdKey,
						Sample_Data__c = true,
						Sample_Data_Key__c = householdKey
					)
				)
			);
		}
		Account organization = TestDataFactory.organization(AccountKindsTestData.organization('Sample Company'));
		organization.Sample_Data__c = true;
		organization.Sample_Data_Key__c = ORGANIZATION_KEY;
		List<Account> accounts = new List<Account>(households.values());
		accounts.add(organization);
		insert accounts;
		List<Contact> people = new List<Contact>();
		for (String key : PERSON_KEYS) {
			people.add(
				TestDataFactory.person(
					new Contact(
						FirstName = 'Person',
						LastName = 'Sample ' + key,
						AccountId = households.get(key.substringBefore('-')).Id,
						Sample_Data__c = true,
						Sample_Data_Key__c = key
					)
				)
			);
		}
		insert people;
	}

	/** The shipped file, parsed. */
	private static Map<String, Object> shipped() {
		StaticResource resource = [SELECT Body FROM StaticResource WHERE Name = :FILE WITH SYSTEM_MODE LIMIT 1];
		return (Map<String, Object>) JSON.deserializeUntyped(resource.Body.toString());
	}

	/** The shipped file cut down to the people's records, ready to change before it is used. */
	private static Map<String, Object> trimmed() {
		Set<String> people = new Set<String>(PERSON_KEYS);
		people.add(ORGANIZATION_KEY);
		Set<String> keys = new Set<String>();
		Map<String, Object> root = shipped();
		for (Object rawStep : (List<Object>) root.get('steps')) {
			Map<String, Object> step = (Map<String, Object>) rawStep;
			if (step.get('records') == null) {
				continue;
			}
			List<Object> kept = new List<Object>();
			for (Object rawRecord : (List<Object>) step.get('records')) {
				Map<String, Object> record = (Map<String, Object>) rawRecord;
				if (linksResolve(record, people, keys)) {
					kept.add(record);
					keys.add((String) record.get('key'));
				}
			}
			step.put('records', kept);
		}
		return root;
	}

	private static Boolean linksResolve(Map<String, Object> record, Set<String> people, Set<String> keys) {
		for (Object value : record.values()) {
			if (!(value instanceof Map<String, Object>)) {
				continue;
			}
			Map<String, Object> spec = (Map<String, Object>) value;
			Boolean missing =
				(spec.containsKey('sample') && !people.contains((String) spec.get('sample'))) ||
				(spec.containsKey('ref') && !keys.contains((String) spec.get('ref')));
			if (missing && spec.get('optional') != true) {
				return false;
			}
		}
		return true;
	}

	/** The record of this key in the file, to change before it is used. */
	private static Map<String, Object> record(Map<String, Object> root, String key) {
		for (Object rawStep : (List<Object>) root.get('steps')) {
			for (
				Object rawRecord : (List<Object>) ((Map<String, Object>) rawStep).get('records') ?? new List<Object>()
			) {
				Map<String, Object> record = (Map<String, Object>) rawRecord;
				if (record.get('key') == key) {
					return record;
				}
			}
		}
		return null;
	}

	private static void use(Map<String, Object> root) {
		SampleDataFile.useForTest(FILE, JSON.serialize(root));
	}

	private static void loadEverything() {
		SampleDataFile.LoadStages stages = new SampleDataFile.LoadStages(FILE);
		Integer stageCount = stages.stageCount();
		for (Integer stage = 0; stage < stageCount; stage++) {
			stages.runStage(stage);
		}
	}

	/**
	 * Every removal stage but the spare one per entry: with nothing kept, the others delete the
	 * whole set, and one transaction holds the queries of only so many stages.
	 */
	private static void removeEverything() {
		SampleDataFile.RemoveStages stages = new SampleDataFile.RemoveStages(FILE);
		Integer stageCount = stages.stageCount() - REMOVE_ENTRIES;
		for (Integer stage = 0; stage < stageCount; stage++) {
			stages.runStage(stage);
		}
	}

	private static Gift__c gift(String key) {
		return [
			SELECT
				Id,
				Amount__c,
				Status__c,
				Gift_Date__c,
				Donor_Account__c,
				Donor_Contact__c,
				Original_Gift__c,
				Matched_Gift__c,
				Refund_Reason__c,
				Stock_Symbol__c,
				Stock_Shares__c
			FROM Gift__c
			WHERE External_Id__c = :('SAMPLE-' + key)
			WITH SYSTEM_MODE
		];
	}

	private static Integer sampleGifts() {
		return [SELECT COUNT() FROM Gift__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE];
	}

	private static Integer keptWarnings() {
		return [SELECT COUNT() FROM Error_Log__c WHERE Context__c = 'SampleDataFile' WITH SYSTEM_MODE];
	}

	// ------------------------------------------------------------------------- the shipped file

	@IsTest
	static void theShippedFileIsTheGivingSetInChunks() {
		System.runAs(admin()) {
			SampleDataFile module = SampleDataFile.find(FILE);

			Assert.areEqual('Giving', module.moduleName(), 'The name Core knows the module by');
			Assert.areEqual('Gifts', module.countLabel(), 'What the card counts');
			Assert.areEqual(0, module.countLoaded(), 'Nothing is loaded yet');
			Assert.isFalse(module.hasSampleRecords(), 'And nothing is there to remove');
			Assert.areEqual(
				21,
				new SampleDataFile.LoadStages(FILE).stageCount(),
				'Funds, two appeal levels, commitments and asks; 706 gifts in chunks of 100; the linked gifts; ' +
				'749 allocations in chunks of 200; soft credits, tributes and the overdue step'
			);
		}
	}

	// ------------------------------------------------------------------------- the load

	@IsTest
	static void theLoadBuildsGiftsAllocationsCreditsAndTributes() {
		System.runAs(admin()) {
			insertSamplePeople();
			use(trimmed());

			Test.startTest();
			loadEverything();
			Test.stopTest();

			SampleDataFile module = SampleDataFile.find(FILE);
			Assert.areEqual(GIFTS, module.countLoaded(), 'The card counts the sample gifts');
			Assert.areEqual(8, [SELECT COUNT() FROM Fund__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE]);
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Fund__c WHERE Sample_Data__c = TRUE AND Is_Default__c = TRUE WITH SYSTEM_MODE],
				'No sample fund claims the default'
			);
			Assert.areEqual(7, [SELECT COUNT() FROM Appeal__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE]);
			Assert.areEqual(
				'Annual Fund',
				[SELECT Parent_Appeal__r.Name FROM Appeal__c WHERE Name = 'Spring Appeal' WITH SYSTEM_MODE]
				.Parent_Appeal__r.Name,
				'A child appeal is loaded under its parent'
			);
			Assert.areEqual(
				ALLOCATIONS,
				[SELECT COUNT() FROM Gift_Allocation__c WHERE Gift__r.Sample_Data__c = TRUE WITH SYSTEM_MODE],
				'Every gift has exactly the allocations the file gives it, and no default one besides'
			);
			Assert.areEqual(
				7,
				[
						SELECT COUNT_DISTINCT(Fund__c) funds
						FROM Gift_Allocation__c
						WHERE Gift__r.Sample_Data__c = TRUE
						WITH SYSTEM_MODE
					][0]
					.get('funds'),
				'The allocations spread across the set\'s funds'
			);
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Soft_Credit__c WHERE Is_Automatic__c = FALSE WITH SYSTEM_MODE],
				'The credit entered by hand loads as one staff entered'
			);
			Tribute__c tribute = [SELECT Honoree_Contact__r.Sample_Data_Key__c FROM Tribute__c WITH SYSTEM_MODE];
			Assert.areEqual('H004-2', tribute.Honoree_Contact__r.Sample_Data_Key__c, 'The tribute names its honoree');
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Gift__c WHERE Receipt_Number__c != NULL WITH SYSTEM_MODE],
				'A receipted gift cannot be deleted, so the set never receipts one'
			);
			Assert.isNotNull(gift('G0498').Donor_Account__c, 'An organization\'s gift is credited to the account');
			Assert.isNull(gift('G0498').Donor_Contact__c, 'And names no person');
		}
	}

	@IsTest
	static void refundsMatchesStockAndDatesLoadAsTheFileSays() {
		System.runAs(admin()) {
			insertSamplePeople();
			use(trimmed());

			Test.startTest();
			loadEverything();
			Test.stopTest();

			Gift__c original = gift('G0704');
			Gift__c reversal = gift('G0705');
			Assert.areEqual('Refunded', original.Status__c, 'The original keeps its amount and takes the status');
			Assert.areEqual(original.Id, reversal.Original_Gift__c, 'The negative gift names the gift it reverses');
			Assert.areEqual(-1450, reversal.Amount__c, 'It carries the money back out');
			Assert.isFalse(String.isBlank(reversal.Refund_Reason__c), 'The reason is on the negative gift');
			Assert.areEqual(
				OrgDate.today().addDays(-33),
				reversal.Gift_Date__c,
				'Dates are counted back from the day the set is loaded'
			);

			Gift__c employee = gift('G0158');
			Gift__c employer = gift('G0712');
			Assert.areEqual(employee.Id, employer.Matched_Gift__c, 'The match names the gift');
			Assert.areEqual(employer.Id, employee.Matched_Gift__c, 'The matching rules wrote the other side');
			Assert.isTrue(
				[SELECT COUNT() FROM Soft_Credit__c WHERE Gift__c = :employer.Id WITH SYSTEM_MODE] > 0,
				'The employee is credited on the match'
			);

			Gift__c stock = gift('G0024');
			Assert.areEqual('EXMP', stock.Stock_Symbol__c);
			Assert.areEqual(29.6736, stock.Stock_Shares__c);
		}
	}

	@IsTest
	static void commitmentsGetTheirInstallmentsAndThePastDueOnesAreOverdue() {
		System.runAs(admin()) {
			insertSamplePeople();
			use(trimmed());

			Test.startTest();
			loadEverything();
			Test.stopTest();

			Commitment__c pledge = [
				SELECT Id, Amount__c, Sample_Data__c
				FROM Commitment__c
				WHERE Donor_Contact__r.Sample_Data_Key__c = 'H112-1'
				WITH SYSTEM_MODE
			];
			Assert.areEqual(2100, pledge.Amount__c);
			Assert.isTrue(pledge.Sample_Data__c, 'The pledge is flagged for removal');
			Assert.areEqual(
				12,
				[SELECT COUNT() FROM Scheduled_Payment__c WHERE Commitment__c = :pledge.Id WITH SYSTEM_MODE],
				'The commitment trigger generated the twelve installments the pledge planned'
			);
			Assert.areEqual(
				8,
				[SELECT COUNT() FROM Gift__c WHERE Commitment__c = :pledge.Id WITH SYSTEM_MODE],
				'The gifts naming the pledge pay it'
			);
			Assert.isTrue(
				[
					SELECT COUNT()
					FROM Scheduled_Payment__c
					WHERE Commitment__r.Donor_Contact__r.Sample_Data_Key__c = 'H067-1' AND Status__c = 'Overdue'
					WITH SYSTEM_MODE
				] > 0,
				'The lapsed monthly donor\'s missed installments are Overdue'
			);
			Assert.areEqual(0, CommitmentService.markOverdue(), 'The load already marked every past-due one');
		}
	}

	@IsTest
	static void asksLoadWithTheirStagesAndAStageTheOrgRemovedFallsBack() {
		System.runAs(admin()) {
			insertSamplePeople();
			Map<String, Object> root = trimmed();
			Map<String, Object> removed = (Map<String, Object>) record(root, 'A001').get('Stage__c');
			removed.put('input', 'A Stage The Org Removed');
			// An ask for a person who is not in the org is left out, not a failed load.
			Map<String, Object> stranger = record(root, 'A011').clone();
			stranger.put('key', 'A999');
			stranger.put('Donor_Contact__c', new Map<String, Object>{ 'sample' => 'H999-9' });
			((List<Object>) ((Map<String, Object>) ((List<Object>) root.get('steps'))[4]).get('records')).add(stranger);
			use(root);

			Test.startTest();
			loadEverything();
			Test.stopTest();

			Assert.areEqual(2, [SELECT COUNT() FROM Ask__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE]);
			Ask__c open = [
				SELECT Stage__c, Outcome__c, Target_Date__c, Stage_Changed_Date__c
				FROM Ask__c
				WHERE Outcome__c = 'Open'
				WITH SYSTEM_MODE
			];
			Assert.areEqual(AskRules.stages()[0], open.Stage__c, 'A stage the org no longer has gives its first');
			Assert.areEqual(OrgDate.today().addDays(90), open.Target_Date__c, 'A target still to come');
			Assert.areEqual(OrgDate.today().addDays(-12), open.Stage_Changed_Date__c);
			Ask__c won = [
				SELECT Stage__c, Commitment__r.Donor_Contact__r.Sample_Data_Key__c, Closed_Date__c, Fund__r.Name
				FROM Ask__c
				WHERE Outcome__c = 'Won'
				WITH SYSTEM_MODE
			];
			Assert.areEqual(
				AskRules.matchStage('Asked', AskRules.stages()),
				won.Stage__c,
				'A stage the org has is kept'
			);
			Assert.areEqual(
				'H112-1',
				won.Commitment__r.Donor_Contact__r.Sample_Data_Key__c,
				'A won ask links the pledge that closed it'
			);
			Assert.areEqual(OrgDate.today().addDays(-254), won.Closed_Date__c);
			Assert.areEqual('Building Fund', won.Fund__r.Name);
		}
	}

	// ------------------------------------------------------------------------- the default fund

	@IsTest
	static void withNoDefaultFundTheSampleGeneralFundIsCreatedAndUsed() {
		System.runAs(admin()) {
			insertSamplePeople();
			use(trimmed());

			Test.startTest();
			loadEverything();
			Test.stopTest();

			Fund__c general = [
				SELECT Id, Sample_Data__c, Is_Default__c
				FROM Fund__c
				WHERE Name = 'General Fund'
				WITH SYSTEM_MODE
			];
			Assert.isTrue(general.Sample_Data__c, 'It is flagged for removal');
			Assert.isFalse(general.Is_Default__c, 'It never claims the default');
			Assert.isTrue(
				[SELECT COUNT() FROM Gift_Allocation__c WHERE Fund__c = :general.Id WITH SYSTEM_MODE] > 0,
				'The sample gifts meant for it go to it'
			);
		}
	}

	@IsTest
	static void anOrgsDefaultFundStandsInForTheSampleGeneralFundAndSurvivesRemoval() {
		System.runAs(admin()) {
			insertSamplePeople();
			Fund__c ownFund = GivingTestDataFactory.buildFund('General Fund', true);
			insert ownFund;
			use(trimmed());
			loadEverything();

			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Fund__c WHERE Name = 'General Fund' WITH SYSTEM_MODE],
				'The org never has two funds named General Fund'
			);
			Assert.areEqual(7, [SELECT COUNT() FROM Fund__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE]);
			Assert.isTrue(
				[SELECT COUNT() FROM Gift_Allocation__c WHERE Fund__c = :ownFund.Id WITH SYSTEM_MODE] > 0,
				'The gifts meant for the sample General Fund go to the org\'s default fund'
			);

			Test.startTest();
			removeEverything();
			Test.stopTest();

			Fund__c kept = [SELECT Sample_Data__c, Is_Default__c FROM Fund__c WHERE Id = :ownFund.Id WITH SYSTEM_MODE];
			Assert.isFalse(kept.Sample_Data__c, 'The org\'s fund is not flagged sample');
			Assert.isTrue(kept.Is_Default__c, 'And it is still the default');
			Assert.areEqual(0, [SELECT COUNT() FROM Fund__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE]);
			Assert.areEqual(0, sampleGifts());
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Gift_Allocation__c WHERE Fund__c = :ownFund.Id WITH SYSTEM_MODE],
				'The sample allocations went with their gifts'
			);
		}
	}

	@IsTest
	static void theUncategorizedStartingFundIsNotAStandIn() {
		System.runAs(admin()) {
			insertSamplePeople();
			Fund__c uncategorized = GivingTestDataFactory.buildFund(Label.Giving_Fund_DefaultName, true);
			insert uncategorized;
			use(trimmed());

			Test.startTest();
			loadEverything();
			Test.stopTest();

			Fund__c general = [SELECT Id, Sample_Data__c FROM Fund__c WHERE Name = 'General Fund' WITH SYSTEM_MODE];
			Assert.isTrue(general.Sample_Data__c, 'The sample General Fund is created beside it');
			Assert.isTrue(
				[SELECT COUNT() FROM Gift_Allocation__c WHERE Fund__c = :general.Id WITH SYSTEM_MODE] > 0,
				'The gifts meant for it go to it, not to Uncategorized'
			);
			Assert.isTrue(
				[SELECT Is_Default__c FROM Fund__c WHERE Id = :uncategorized.Id WITH SYSTEM_MODE].Is_Default__c,
				'Uncategorized stays the default'
			);
		}
	}

	@IsTest
	static void aDefaultFundSetOnlyInGivingSettingsIsAlsoReused() {
		System.runAs(admin()) {
			insertSamplePeople();
			Fund__c ownFund = GivingTestDataFactory.buildFund('Our general fund', false);
			insert ownFund;
			ModuleSettings.setForTest('Giving_Default_Fund', String.valueOf(ownFund.Id));
			use(trimmed());

			Test.startTest();
			loadEverything();
			Test.stopTest();

			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Fund__c WHERE Name = 'General Fund' WITH SYSTEM_MODE],
				'No sample General Fund beside the fund the setting names'
			);
			Assert.isTrue(
				[SELECT COUNT() FROM Gift_Allocation__c WHERE Fund__c = :ownFund.Id WITH SYSTEM_MODE] > 0,
				'The sample gifts go to the fund the setting names'
			);
		}
	}

	// ------------------------------------------------------------------------- removal

	@IsTest
	static void removalTakesTheWholeSetInOrderAndLeavesThePeopleAndYourRecords() {
		System.runAs(admin()) {
			insertSamplePeople();
			use(trimmed());
			loadEverything();

			// The load and the checks after stopTest share one set of limits, which came within a
			// few queries of the limit (and over it in an installed org with its own Organization
			// record type): your own records are made in the removal's set instead, which has room.
			Test.startTest();
			Fund__c ownFund = GivingTestDataFactory.buildFund('Our own fund', true);
			insert ownFund;
			Contact ownDonor = GivingTestDataFactory.insertHouseholdContact('The Real Family', 'Ada', 'Real');
			Gift__c ownGift = GivingTestDataFactory.buildGift(ownDonor.Id, 40);
			insert ownGift;
			Id original = gift('G0704').Id;
			Id reversal = gift('G0705').Id;
			SampleDataFile.RemoveStages stages = new SampleDataFile.RemoveStages(FILE);
			Assert.areEqual(12, stages.stageCount(), 'One chunk of 100 for each of the six entries, and a spare each');
			stages.runStage(0);
			Assert.areEqual(0, [SELECT COUNT() FROM Ask__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE], 'Asks first');
			Assert.areEqual(GIFTS, sampleGifts(), 'Before any gift');
			stages.runStage(1);
			Assert.areEqual(0, [SELECT COUNT() FROM Gift__c WHERE Id = :reversal WITH SYSTEM_MODE], 'Then the refund');
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Gift__c WHERE Id = :original WITH SYSTEM_MODE],
				'Before the gift it points back at'
			);
			stages.runStage(2);
			Assert.areEqual(0, sampleGifts(), 'Then every other gift');
			Assert.areEqual(
				2,
				[SELECT COUNT() FROM Commitment__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE],
				'The commitments wait for every gift to go'
			);
			for (Integer stage = 3; stage < REMOVE_ENTRIES; stage++) {
				stages.runStage(stage);
			}
			stages.finish();
			Test.stopTest();

			Assert.areEqual(0, keptWarnings(), 'Nothing was refused, so nothing is logged as kept');
			Assert.areEqual(0, sampleGifts());
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Gift_Allocation__c WHERE Gift__r.Sample_Data__c = TRUE WITH SYSTEM_MODE]
			);
			Assert.areEqual(0, [SELECT COUNT() FROM Tribute__c WITH SYSTEM_MODE], 'Tributes go with their gift');
			Assert.areEqual(0, [SELECT COUNT() FROM Scheduled_Payment__c WITH SYSTEM_MODE], 'Installments go too');
			Assert.areEqual(0, [SELECT COUNT() FROM Commitment__c WITH SYSTEM_MODE]);
			Assert.areEqual(0, [SELECT COUNT() FROM Appeal__c WITH SYSTEM_MODE]);
			Assert.areEqual(0, [SELECT COUNT() FROM Fund__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE]);
			Assert.areEqual(1, [SELECT COUNT() FROM Gift__c WHERE Id = :ownGift.Id WITH SYSTEM_MODE], 'Yours stays');
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Fund__c WHERE Id = :ownFund.Id WITH SYSTEM_MODE],
				'So does your fund'
			);
			Assert.areEqual(
				PERSON_KEYS.size(),
				[SELECT COUNT() FROM Contact WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE],
				'The people are Core\'s, removed after the gifts'
			);
			Assert.isFalse(SampleDataFile.find(FILE).hasSampleRecords(), 'The card sees nothing left');
			Assert.isTrue(
				[SELECT COUNT() FROM AsyncApexJob WHERE ApexClass.Name = 'SampleDataRemoveBatch'] >= 1,
				'The removal hands on to the module before Giving, or to Core\'s own'
			);
		}
	}

	@IsTest
	static void enqueueLoadStartsTheStageBatch() {
		System.runAs(admin()) {
			insertSamplePeople();
			use(trimmed());

			Test.startTest();
			SampleDataFile.find(FILE).enqueueLoad();
			Test.stopTest();

			Assert.areEqual(
				8,
				[SELECT COUNT() FROM Fund__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE],
				'The stage batch runs the funds first'
			);
		}
	}

	@IsTest
	static void enqueueRemoveStartsTheRemovalBatch() {
		System.runAs(admin()) {
			insertSamplePeople();
			use(trimmed());
			loadEverything();

			Test.startTest();
			SampleDataFile.find(FILE).enqueueRemove();
			Test.stopTest();

			Assert.isTrue(
				[SELECT COUNT() FROM AsyncApexJob WHERE ApexClass.Name = 'SampleDataRemoveBatch'] >= 1,
				'The removal runs in Core\'s removal batch'
			);
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Ask__c WHERE Sample_Data__c = TRUE WITH SYSTEM_MODE],
				'The test ran its first stage, which takes the asks'
			);
			Assert.areEqual(GIFTS, sampleGifts(), 'And no gift yet');
		}
	}

	// ------------------------------------------------------------------------- the hook

	@IsTest
	static void theHookRestoresTheCallersAllocationRuleAndRefusesAnUnknownAction() {
		System.runAs(admin()) {
			GivingSampleDataHooks hooks = new GivingSampleDataHooks();
			GiftService.suppressDefaultAllocations = true;
			hooks.run('noDefaultAllocations', new List<SObject>());
			Assert.isTrue(GiftService.suppressDefaultAllocations, 'Stood down for the insert');
			hooks.run('noDefaultAllocations', null);
			Assert.isTrue(GiftService.suppressDefaultAllocations, 'The caller had it stood down already');

			GiftService.suppressDefaultAllocations = false;
			hooks.run('noDefaultAllocations', new List<SObject>());
			hooks.run('noDefaultAllocations', null);
			Assert.isFalse(GiftService.suppressDefaultAllocations, 'Back on after the insert');

			Assert.isNull(hooks.run('ownDefaultFund', null), 'No default fund, nothing to reuse');
			try {
				hooks.run('noSuchAction', null);
				Assert.fail('An action the hook does not know is an error');
			} catch (IllegalArgumentException expected) {
				Assert.areEqual('noSuchAction', expected.getMessage());
			}
		}
	}
}
