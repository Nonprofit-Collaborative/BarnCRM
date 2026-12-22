/**
 * Whose household a merged person's giving counts in. Ana Okafor is kept and Bea Lindqvist is
 * merged into Ana; each has a household. What counted in Bea's household because Bea gave it
 * counts in Ana's afterwards, in the totals and in the household soft credits too. Everything
 * else stays where it was: what was credited elsewhere on purpose, what an organization or a
 * household gave, and what Ana already had.
 *
 * The merges go through the platform's merge, as Salesforce's own screen and BarnCRM's Duplicate
 * Manager both do.
 */
@IsTest(
	testFor='ApexClass:MergedDonorHouseholds, ApexClass:MergedDonorHouseholdHandler, ApexClass:GivingPersonMergeExtension'
)
private without sharing class MergedDonorHouseholdsTest {
	private static final String LOG_CONTEXT = 'Household of giving after a merge';

	@TestSetup
	static void createTestUser() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			GivingTestDataFactory.insertDefaultFund();
		}
	}

	private static Contact ana() {
		return GivingTestDataFactory.insertHouseholdContact('The Okafor Family', 'Ana', 'Okafor');
	}

	private static Contact bea() {
		return GivingTestDataFactory.insertHouseholdContact('The Lindqvist Family', 'Bea', 'Lindqvist');
	}

	private static Commitment__c pledgeFrom(Id contactId) {
		Commitment__c pledge = new Commitment__c(
			Type__c = 'Pledge',
			Status__c = 'Active',
			Donor_Contact__c = contactId,
			Amount__c = 100,
			Frequency__c = 'Monthly',
			Start_Date__c = Date.today(),
			Expected_Total__c = 300,
			Payments_Planned__c = 3
		);
		insert pledge;
		return pledge;
	}

	private static Id householdOf(Gift__c gift) {
		return [SELECT Household__c FROM Gift__c WHERE Id = :gift.Id WITH SYSTEM_MODE].Household__c;
	}

	private static Integer countedIn(Id householdId) {
		return [SELECT COUNT() FROM Gift__c WHERE Household__c = :householdId WITH SYSTEM_MODE];
	}

	/** The people credited automatically on a gift. */
	private static Set<Id> creditedOn(Gift__c gift) {
		Set<Id> people = new Set<Id>();
		for (Soft_Credit__c credit : RecognitionTestData.creditsFor(gift.Id)) {
			if (credit.Is_Automatic__c) {
				people.add(credit.Contact__c);
			}
		}
		return people;
	}

	private static Integer jobsOf(String className) {
		return [
			SELECT COUNT()
			FROM AsyncApexJob
			WHERE ApexClass.Name = :className AND JobType = 'Queueable'
		];
	}

	@IsTest
	static void aMergedPersonsGivingCountsInTheKeptPersonsHousehold() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			RecognitionTestData.setAutomaticHouseholdCredits(true);
			GivingRollupTestData.installShippedRollups();
			Contact ana = ana();
			Contact chidi = RecognitionTestData.person('Chidi', 'Okafor', ana.AccountId);
			Contact bea = bea();
			Contact luis = RecognitionTestData.person('Luis', 'Lindqvist', bea.AccountId);
			Gift__c anas = GivingTestDataFactory.buildGift(ana.Id, 100);
			Gift__c beas = GivingTestDataFactory.buildGift(bea.Id, 50);
			insert new List<Gift__c>{ anas, beas };
			Commitment__c pledge = pledgeFrom(bea.Id);
			Assert.areEqual(new Set<Id>{ luis.Id }, creditedOn(beas), 'Before the merge Luis is credited on it');
			GivingRollupTestData.nextSave();

			Test.startTest();
			Database.merge(ana, bea.Id);
			Test.stopTest();

			Assert.areEqual(ana.AccountId, householdOf(beas), 'Bea\'s gift counts in Ana\'s household');
			Assert.areEqual(ana.AccountId, householdOf(anas), 'And Ana\'s own still does');
			Commitment__c followed = [SELECT Donor_Contact__c, Household__c FROM Commitment__c WHERE Id = :pledge.Id];
			Assert.areEqual(ana.Id, followed.Donor_Contact__c, 'The platform\'s merge moved the pledge to Ana');
			Assert.areEqual(ana.AccountId, followed.Household__c, 'And it counts in Ana\'s household');
			Decimal kept = GivingRollupTestData.account(ana.AccountId).Total_Giving__c;
			GivingTestDataFactory.assertRollupWrote(kept);
			Assert.areEqual(150, kept, 'Ana\'s household total has both gifts: 100 + 50');
			Decimal left = GivingRollupTestData.account(bea.AccountId).Total_Giving__c;
			Assert.isTrue(left == null || left == 0, 'The household Bea left has no giving: ' + left);
			Assert.areEqual(new Set<Id>{ chidi.Id }, creditedOn(beas), 'Chidi shares Ana\'s household. Luis does not.');
			Assert.areEqual(new Set<Id>{ chidi.Id }, creditedOn(anas), 'The credit on Ana\'s own gift is as it was');
		}
	}

	@IsTest
	static void givingThatIsNotTheMergedPersonsOwnHouseholdsStays() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact ana = ana();
			Contact bea = bea();
			Account grandparents = RecognitionTestData.household('The Lindqvist Grandparents');
			Account riverbend = RecognitionTestData.organization('Riverbend Manufacturing');
			Gift__c elsewhere = GivingTestDataFactory.buildGift(bea.Id, 10);
			Gift__c fromHousehold = GivingTestDataFactory.buildAccountGift(bea.AccountId, 20);
			Gift__c fromOrganization = GivingTestDataFactory.buildAccountGift(riverbend.Id, 30);
			Gift__c anasOlder = GivingTestDataFactory.buildGift(ana.Id, 40);
			insert new List<Gift__c>{ elsewhere, fromHousehold, fromOrganization, anasOlder };
			Database.update(
				new List<Gift__c>{
					new Gift__c(Id = elsewhere.Id, Household__c = grandparents.Id),
					new Gift__c(Id = fromOrganization.Id, Household__c = bea.AccountId),
					new Gift__c(Id = anasOlder.Id, Household__c = bea.AccountId)
				},
				AccessLevel.SYSTEM_MODE
			);
			GivingRollupTestData.nextSave();

			Test.startTest();
			Database.merge(ana, bea.Id);
			Test.stopTest();

			Assert.areEqual(grandparents.Id, householdOf(elsewhere), 'Credited to another household on purpose');
			Assert.areEqual(bea.AccountId, householdOf(fromHousehold), 'Given by the household itself');
			Assert.areEqual(bea.AccountId, householdOf(fromOrganization), 'Given by an organization');
			Assert.areEqual(bea.AccountId, householdOf(anasOlder), 'Ana\'s before the merge, so not changed by it');
		}
	}

	@IsTest
	static void aReceiptAlreadyIssuedDoesNotChange() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			System.runAs(ReceiptTestDataFactory.issuer()) {
				ReceiptTestDataFactory.setUpReceipting();
				Contact ana = ana();
				Contact bea = bea();
				Gift__c gift = ReceiptTestDataFactory.plainCashGift(bea.Id, 75, Date.newInstance(2026, 1, 5));
				insert gift;
				Id receiptId = ReceiptService.issueForGift(gift.Id).Id;
				Receipt__c before = receipt(receiptId);
				GivingRollupTestData.nextSave();

				Test.startTest();
				Database.merge(ana, bea.Id);
				Test.stopTest();

				Receipt__c after = receipt(receiptId);
				Assert.areEqual(before.Receipt_Number__c, after.Receipt_Number__c, 'The number');
				Assert.areEqual(before.Total_Amount__c, after.Total_Amount__c, 'The amount');
				Assert.areEqual(before.Issue_Date__c, after.Issue_Date__c, 'The date');
				Assert.areEqual(before.Status__c, after.Status__c, 'The status');
				Assert.areEqual(before.Household__c, after.Household__c, 'The household it was issued to');
				Assert.areEqual(before.Content_Document_Id__c, after.Content_Document_Id__c, 'The document');
				Gift__c moved = [SELECT Household__c, Receipt_Number__c, Amount__c FROM Gift__c WHERE Id = :gift.Id];
				Assert.areEqual(before.Receipt_Number__c, moved.Receipt_Number__c, 'The gift still names its receipt');
				Assert.areEqual(75, moved.Amount__c, 'And holds the amount on it');
				Assert.areEqual(ana.AccountId, moved.Household__c, 'A receipted gift follows like any other');
			}
		}
	}

	private static Receipt__c receipt(Id receiptId) {
		return [
			SELECT Receipt_Number__c, Total_Amount__c, Issue_Date__c, Status__c, Household__c, Content_Document_Id__c
			FROM Receipt__c
			WHERE Id = :receiptId
			WITH SYSTEM_MODE
		];
	}

	@IsTest
	static void aKeptPersonWhoTakesTheOtherHouseholdKeepsTheGivingThere() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact ana = ana();
			Contact bea = bea();
			Id anasHousehold = ana.AccountId;
			Gift__c anas = GivingTestDataFactory.buildGift(ana.Id, 100);
			Gift__c beas = GivingTestDataFactory.buildGift(bea.Id, 50);
			insert new List<Gift__c>{ anas, beas };
			GivingRollupTestData.nextSave();

			Test.startTest();
			// What choosing Bea's account on the merge screen saves.
			ana.AccountId = bea.AccountId;
			Database.merge(ana, bea.Id);
			Test.stopTest();

			Assert.areEqual(bea.AccountId, householdOf(beas), 'Bea\'s gift counts where Ana now lives');
			Assert.areEqual(
				anasHousehold,
				householdOf(anas),
				'Ana\'s own gift stays, as it does whenever a person changes household'
			);
		}
	}

	@IsTest
	static void aMergeFollowsHouseholdMemberships() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			RecognitionTestData.useJunctionMembership();
			Account okafors = RecognitionTestData.household('The Okafor Family');
			Account lindqvists = RecognitionTestData.household('The Lindqvist Family');
			Contact ana = RecognitionTestData.person('Ana', 'Okafor', null);
			Contact bea = RecognitionTestData.person('Bea', 'Lindqvist', null);
			Contact wei = RecognitionTestData.person('Wei', 'Lee', null);
			Contact bao = RecognitionTestData.person('Bao', 'Lee', null);
			RecognitionTestData.membership(okafors.Id, ana.Id, 'Head');
			RecognitionTestData.membership(lindqvists.Id, bea.Id, 'Head');
			Account lees = RecognitionTestData.household('The Lee Family');
			RecognitionTestData.membership(lees.Id, bao.Id, 'Head');
			Gift__c beas = GivingTestDataFactory.buildGift(bea.Id, 50);
			Gift__c baos = GivingTestDataFactory.buildGift(bao.Id, 60);
			insert new List<Gift__c>{ beas, baos };
			Assert.areEqual(lindqvists.Id, householdOf(beas), 'Set up: it counts in Bea\'s household');
			GivingRollupTestData.nextSave();

			Test.startTest();
			Database.merge(ana, bea.Id);
			Database.merge(wei, bao.Id);
			Test.stopTest();

			Assert.areEqual(
				HouseholdService.getHouseholdIdsFor(new Set<Id>{ ana.Id }).get(ana.Id),
				householdOf(beas),
				'It counts in the household that is Ana\'s'
			);
			Assert.areEqual(
				lees.Id,
				householdOf(baos),
				'Wei had no household and takes over Bao\'s membership, so nothing moves'
			);
		}
	}

	/** Needs real person accounts, so it returns early in an org without them. */
	@IsTest
	static void aMergeOfPeopleStoredAsAccountsDoesTheSame() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			if (PersonAccountTestShape.skipReason() != null) {
				return;
			}
			RecognitionTestData.useJunctionMembership();
			Account okafors = RecognitionTestData.household('The Okafor Family');
			Account lindqvists = RecognitionTestData.household('The Lindqvist Family');
			Account ana = realPerson('Ana', 'Okafor');
			Account bea = realPerson('Bea', 'Lindqvist');
			insert new List<Account>{ ana, bea };
			insert new List<Household_Member__c>{
				new Household_Member__c(Household__c = okafors.Id, Account__c = ana.Id, Is_Primary__c = true),
				new Household_Member__c(Household__c = lindqvists.Id, Account__c = bea.Id, Is_Primary__c = true)
			};
			Gift__c beas = GivingTestDataFactory.buildAccountGift(bea.Id, 50);
			insert beas;
			Assert.areEqual(lindqvists.Id, householdOf(beas), 'Set up: it counts in Bea\'s household');
			GivingRollupTestData.nextSave();

			Test.startTest();
			Database.merge(ana, bea.Id);
			Test.stopTest();

			Assert.areEqual(
				HouseholdService.getHouseholdIdsFor(new Set<Id>{ ana.Id }).get(ana.Id),
				householdOf(beas),
				'It counts in the household that is Ana\'s'
			);
		}
	}

	private static Account realPerson(String firstName, String lastName) {
		SObject person = Account.SObjectType.newSObject();
		person.put('RecordTypeId', OrgShapeDetector.creatablePersonRecordTypeId());
		person.put('FirstName', firstName);
		person.put('LastName', lastName);
		return TestDataFactory.organization((Account) person);
	}

	@IsTest
	static void aMergeOfOrganizationsMovesNothing() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact ana = ana();
			Account riverbend = RecognitionTestData.organization('Riverbend Manufacturing');
			Account duplicate = RecognitionTestData.organization('Riverbend Mfg');
			Gift__c plain = GivingTestDataFactory.buildAccountGift(duplicate.Id, 500);
			Gift__c credited = GivingTestDataFactory.buildAccountGift(duplicate.Id, 600);
			insert new List<Gift__c>{ plain, credited };
			Database.update(new Gift__c(Id = credited.Id, Household__c = ana.AccountId), AccessLevel.SYSTEM_MODE);
			GivingRollupTestData.nextSave();

			Test.startTest();
			Database.merge(riverbend, duplicate.Id);
			Test.stopTest();

			Assert.isNull(householdOf(plain), 'An organization has no household');
			Assert.areEqual(ana.AccountId, householdOf(credited), 'One credited to a household by hand stays there');
		}
	}

	@IsTest
	static void aDeleteThatIsNoMergeMovesNothing() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact bea = bea();
			Gift__c beas = GivingTestDataFactory.buildGift(bea.Id, 50);
			insert beas;
			GivingRollupTestData.nextSave();

			Test.startTest();
			delete bea;
			Test.stopTest();

			Assert.areEqual(bea.AccountId, householdOf(beas), 'The gift stays in the household it counted in');
		}
	}

	@IsTest
	static void twoPeopleWithLongHistoriesAreMergedAtOnce() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact ana = ana();
			Contact bea = bea();
			Contact wei = GivingTestDataFactory.insertHouseholdContact('The Lee Family', 'Wei', 'Lee');
			List<Gift__c> gifts = GivingTestDataFactory.buildGifts(bea.Id, 100, 5);
			gifts.addAll(GivingTestDataFactory.buildGifts(wei.Id, 100, 5));
			insert gifts;
			GivingRollupTestData.nextSave();

			Test.startTest();
			Database.merge(ana, new List<Id>{ bea.Id, wei.Id });
			Integer inTheMerge = countedIn(ana.AccountId);
			Test.stopTest();

			Assert.areEqual(200, inTheMerge, 'Up to this many are saved with the merge itself');
			Assert.areEqual(0, jobsOf('MergedDonorHouseholds'), 'So no job was needed');
		}
	}

	@IsTest
	static void aLongerHistoryIsSavedByAJob() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact ana = ana();
			Contact bea = bea();
			insert GivingTestDataFactory.buildGifts(bea.Id, 3, 5);
			GivingRollupTestData.nextSave();

			Test.startTest();
			MergedDonorHouseholds.savedInMergeCap = 2;
			Database.merge(ana, bea.Id);
			Integer inTheMerge = countedIn(ana.AccountId);
			Test.stopTest();

			Assert.areEqual(0, inTheMerge, 'The merge does not wait for them');
			Assert.areEqual(1, jobsOf('MergedDonorHouseholds'), 'One job saves them');
			Assert.areEqual(3, countedIn(ana.AccountId), 'And all of them follow');
		}
	}

	@IsTest
	static void moreGiftsThanAreFollowedIsReported() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact ana = ana();
			Contact bea = bea();
			List<Gift__c> gifts = GivingTestDataFactory.buildGifts(bea.Id, 3, 5);
			gifts[1].Gift_Date__c = Date.today().addDays(-400);
			insert gifts;
			GivingRollupTestData.nextSave();

			Test.startTest();
			MergedDonorHouseholds.followedCap = 2;
			Database.merge(ana, bea.Id);
			Test.stopTest();
			Test.getEventBus().deliver();

			Assert.areEqual(2, countedIn(ana.AccountId), 'The most recent follow');
			Assert.areEqual(bea.AccountId, householdOf(gifts[1]), 'The oldest does not');
			Assert.areEqual(
				BarnHelp.text('Giving', 'Giving_Merge_HouseholdOverflow', new List<Object>{ 2 }),
				[SELECT Message__c FROM Error_Log__c WHERE Context__c = :LOG_CONTEXT WITH SYSTEM_MODE LIMIT 1]
				.Message__c,
				'And the Error Log says so, with what to do'
			);
		}
	}

	/** Merging duplicates is often the work of somebody who may not see giving. */
	@IsTest
	static void somebodyWithoutGivingAccessMovesItToo() {
		Contact ana;
		Contact bea;
		Gift__c beas;
		User merging = TestDataFactory.createUser('NoGiving', new List<String>());
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			ana = ana();
			bea = bea();
			beas = GivingTestDataFactory.buildGift(bea.Id, 50);
			insert beas;
			// Salesforce lets only the owner, or somebody above them, merge a person away.
			update as system new List<SObject>{
				new Account(Id = ana.AccountId, OwnerId = merging.Id),
				new Account(Id = bea.AccountId, OwnerId = merging.Id),
				new Contact(Id = ana.Id, OwnerId = merging.Id),
				new Contact(Id = bea.Id, OwnerId = merging.Id)
			};
		}
		GivingRollupTestData.nextSave();

		System.runAs(merging) {
			Assert.isFalse(Schema.SObjectType.Gift__c.isUpdateable(), 'Set up: no access to gifts');
			Test.startTest();
			Database.merge(ana, bea.Id, true, AccessLevel.SYSTEM_MODE);
			Test.stopTest();
		}

		Assert.areEqual(ana.AccountId, householdOf(beas), 'Whose household it counts in is not about who merged');
	}

	@IsTest
	static void aRunOfMergesRecomputesTheCreditsOnceAtItsEnd() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			RecognitionTestData.setAutomaticHouseholdCredits(true);
			Contact ana = ana();
			Contact chidi = RecognitionTestData.person('Chidi', 'Okafor', ana.AccountId);
			Contact bea = bea();
			RecognitionTestData.person('Luis', 'Lindqvist', bea.AccountId);
			Gift__c beas = GivingTestDataFactory.buildGift(bea.Id, 50);
			insert beas;
			GivingRollupTestData.nextSave();

			Test.startTest();
			PersonMergeRun.start();
			Database.merge(ana, bea.Id);
			PersonMergeRun.stop();
			Integer jobsInTheRun = jobsOf('HouseholdSoftCreditRecompute');
			Set<Id> creditedInTheRun = creditedOn(beas);
			PersonMergeRun.finish(new Set<Id>{ ana.Id });
			Set<Id> touched = GivingPersonMergeExtension.householdsTouched(new Set<Id>{ ana.Id });
			Test.stopTest();

			Assert.areEqual(ana.AccountId, householdOf(beas), 'The gift followed within the run');
			Assert.areEqual(0, jobsInTheRun, 'The run queues no recompute of its own');
			Assert.areEqual(new Set<Id>{ chidi.Id }, creditedInTheRun, 'Saving the gift moved its own credits');
			Assert.areEqual(new Set<Id>{ ana.AccountId }, touched, 'The household the end of the run asks for');
			Assert.areEqual(new Set<Id>{ chidi.Id }, creditedOn(beas), 'And the recompute leaves them there');
		}
	}
}
