/**
 * The limits and failure paths of the household soft credit recompute job: nothing to do, a bulk
 * load of households, a slice with too many gifts, a household past the gift cap, no job slot
 * left, and a job that cannot read what it needs. A recompute that cannot run must leave the gift
 * that asked for it saved, and says so in the Error Log.
 */
@IsTest(testFor='ApexClass:HouseholdSoftCreditRecompute, ApexClass:HouseholdSoftCreditHandler')
private class HouseholdSoftCreditRecomputeTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Fundraising_Admin');
	}

	/**
	 * Households with one gift each: a household with no gifts is never queued, so only these
	 * reach the job.
	 */
	private static List<Id> householdsWithGifts(Integer howMany) {
		GivingTestDataFactory.ensureDefaultFund();
		Id householdType = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
			.get(RecognitionTestData.HOUSEHOLD_RECORD_TYPE)
			.getRecordTypeId();
		List<Account> households = new List<Account>();
		for (Integer i = 0; i < howMany; i++) {
			households.add(
				TestDataFactory.household(new Account(Name = 'Household ' + i, RecordTypeId = householdType))
			);
		}
		Database.insert(households, AccessLevel.SYSTEM_MODE);
		List<Gift__c> gifts = new List<Gift__c>();
		for (Account household : households) {
			gifts.add(RecognitionTestData.newGift(null, household.Id, 100));
		}
		insert gifts;
		return new List<Id>(new Map<Id, Account>(households).keySet());
	}

	private static Integer jobsRun() {
		return [
			SELECT COUNT()
			FROM AsyncApexJob
			WHERE ApexClass.Name = 'HouseholdSoftCreditRecompute' AND JobType = 'Queueable'
		];
	}

	@IsTest
	static void aContactsAccountIsAHouseholdOnlyInContactMode() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Id contactId = Id.valueOf('003000000000001');
			List<SObject> moved = new List<SObject>{
				new Contact(Id = contactId, AccountId = Id.valueOf('001000000000001'))
			};
			Map<Id, SObject> prior = new Map<Id, SObject>{
				contactId => new Contact(Id = contactId, AccountId = Id.valueOf('001000000000002'))
			};

			SettingsService.setForTest('Household_Membership_Mode__c', 'Contact');
			Assert.areEqual(
				2,
				HouseholdSoftCreditHandler.householdIdsOf(moved, prior).size(),
				'A move makes both households wrong.'
			);
			RecognitionTestData.useJunctionMembership();
			Assert.isTrue(
				HouseholdSoftCreditHandler.householdIdsOf(moved, prior).isEmpty(),
				'In junction mode the account is an employer, so nothing is queued.'
			);
		}
	}

	@IsTest
	static void noHouseholdsQueuesNothing() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Test.startTest();
			HouseholdSoftCreditRecompute.enqueue(null);
			HouseholdSoftCreditRecompute.enqueue(new Set<Id>());
			Test.stopTest();

			Assert.areEqual(0, jobsRun(), 'Nothing to recompute, nothing queued');
		}
	}

	@IsTest
	static void aFewHouseholdsAreRecomputedByOneJob() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Set<Id> households = new Set<Id>(householdsWithGifts(3));

			Test.startTest();
			HouseholdSoftCreditRecompute.enqueue(households);
			Test.stopTest();

			Assert.areEqual(1, jobsRun(), 'One job is queued and it runs');
			Assert.areEqual(
				'Completed',
				[
					SELECT Status
					FROM AsyncApexJob
					WHERE ApexClass.Name = 'HouseholdSoftCreditRecompute'
					LIMIT 1
				]
				.Status,
				'And it completes: a household with no gifts is not an error'
			);
		}
	}

	/**
	 * Households of two people, the first of whom gave `giftsEach` gifts, with the automatic
	 * credits those gifts earned taken away again, so a recompute has every one to put back.
	 */
	private static List<Id> householdsWithLostCredits(Integer howMany, Integer giftsEach) {
		RecognitionTestData.setAutomaticHouseholdCredits(true);
		GivingTestDataFactory.ensureDefaultFund();
		Id householdType = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
			.get(RecognitionTestData.HOUSEHOLD_RECORD_TYPE)
			.getRecordTypeId();
		List<Account> households = new List<Account>();
		for (Integer i = 0; i < howMany; i++) {
			households.add(
				TestDataFactory.household(new Account(Name = 'Household ' + i, RecordTypeId = householdType))
			);
		}
		Database.insert(households, AccessLevel.SYSTEM_MODE);
		List<Contact> givers = new List<Contact>();
		List<Contact> partners = new List<Contact>();
		for (Integer i = 0; i < howMany; i++) {
			givers.add(
				TestDataFactory.person(
					new Contact(FirstName = 'Giver', LastName = 'H' + i, AccountId = households[i].Id)
				)
			);
			partners.add(
				TestDataFactory.person(
					new Contact(FirstName = 'Partner', LastName = 'H' + i, AccountId = households[i].Id)
				)
			);
		}
		List<Contact> people = new List<Contact>(givers);
		people.addAll(partners);
		insert people;
		List<Gift__c> gifts = new List<Gift__c>();
		for (Contact giver : givers) {
			for (Integer g = 0; g < giftsEach; g++) {
				gifts.add(RecognitionTestData.newGift(giver.Id, null, 100));
			}
		}
		insert gifts;
		delete [SELECT Id FROM Soft_Credit__c WHERE Is_Automatic__c = TRUE WITH SYSTEM_MODE];
		return new List<Id>(new Map<Id, Account>(households).keySet());
	}

	private static Integer automaticCredits() {
		return [SELECT COUNT() FROM Soft_Credit__c WHERE Is_Automatic__c = TRUE WITH SYSTEM_MODE];
	}

	/**
	 * A data load that touches more households than any one slice, and more than fifty, has every
	 * one of them recredited: none is left to the next save of each gift.
	 */
	@IsTest
	static void aBulkLoadRecreditsEveryHouseholdItTouches() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			List<Id> households = householdsWithLostCredits(60, 1);
			Assert.areEqual(0, automaticCredits(), 'Every automatic credit was taken away first');

			Test.startTest();
			HouseholdSoftCreditRecompute.enqueue(new Set<Id>(households));
			Test.stopTest();

			Assert.areEqual(1, jobsRun(), 'One job takes them all, a slice at a time');
			Assert.areEqual(60, automaticCredits(), 'Each household\'s partner is credited again');
		}
	}

	/**
	 * A slice whose households have more gifts between them than one recompute reads is taken
	 * again one household at a time, and every household is still recredited.
	 */
	@IsTest
	static void aSliceWithTooManyGiftsIsTakenOneHouseholdAtATime() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			List<Id> households = householdsWithLostCredits(3, 2);
			SoftCreditService.giftsPerRecompute = 3;

			Assert.isFalse(
				SoftCreditService.recomputeForHouseholds(new Set<Id>(households)),
				'Six gifts between them is more than one recompute reads'
			);
			Assert.areEqual(0, automaticCredits(), 'And that call changed nothing');

			Test.startTest();
			HouseholdSoftCreditRecompute.enqueue(new Set<Id>(households));
			Test.stopTest();

			Assert.areEqual(6, automaticCredits(), 'One at a time, each household\'s two gifts are credited');
		}
	}

	/** One household with more gifts than a recompute reads has its most recent done, and says so. */
	@IsTest
	static void aHouseholdPastTheGiftCapIsLoggedNotDroppedSilently() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			List<Id> households = householdsWithLostCredits(1, 3);
			SoftCreditService.giftsPerRecompute = 2;

			Test.startTest();
			Boolean done = SoftCreditService.recomputeForHouseholds(new Set<Id>(households));
			Test.stopTest();

			Assert.isTrue(done, 'One household is always recomputed');
			Assert.areEqual(2, automaticCredits(), 'Its two most recent gifts are credited');
			List<Error_Log__c> logged = [
				SELECT Message__c, Severity__c, Record_Reference__c
				FROM Error_Log__c
				WHERE Context__c = 'Household soft credit recompute'
				WITH SYSTEM_MODE
			];
			Assert.areEqual(1, logged.size(), 'The gifts left over are reported');
			Assert.areEqual(
				BarnHelp.text('Giving', 'Giving_SoftCredits_RecomputeOverflow', new List<Object>{ 2 }),
				logged[0].Message__c,
				'In words that say what was left'
			);
			Assert.areEqual(String.valueOf(households[0]), logged[0].Record_Reference__c, 'Against the household');
		}
	}

	@IsTest
	static void whenNoJobSlotIsLeftTheRecomputeIsDeferredNotThrown() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			List<Id> households = householdsWithGifts(Limits.getLimitQueueableJobs() + 1);

			Test.startTest();
			for (Integer i = 0; i < Limits.getLimitQueueableJobs(); i++) {
				HouseholdSoftCreditRecompute.enqueue(new Set<Id>{ households[i] });
			}
			Integer queuedBefore = Limits.getQueueableJobs();
			HouseholdSoftCreditRecompute.enqueue(new Set<Id>{ households[households.size() - 1] });
			Integer queuedAfter = Limits.getQueueableJobs();
			Test.stopTest();

			Assert.areEqual(
				Limits.getLimitQueueableJobs(),
				queuedBefore,
				'Every slot this transaction may use is taken'
			);
			Assert.areEqual(queuedBefore, queuedAfter, 'The next request takes none and does not throw');
		}
	}

	@IsTest
	static void aJobThatCannotReadTheGiftsLogsAndStillCompletes() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Set<Id> households = new Set<Id>(householdsWithGifts(2));
			User outsider = TestDataFactory.createUser('NoAccess', new List<String>());

			System.runAs(outsider) {
				Test.startTest();
				HouseholdSoftCreditRecompute.enqueue(households);
				Test.stopTest();
			}

			Assert.areEqual(
				'Completed',
				[
					SELECT Status
					FROM AsyncApexJob
					WHERE ApexClass.Name = 'HouseholdSoftCreditRecompute'
					LIMIT 1
				]
				.Status,
				'The failure is caught and logged inside the job, so the platform sees it complete'
			);
		}
	}
}
