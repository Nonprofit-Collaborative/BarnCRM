/**
 * Golden money scenario: gifts, allocations and fund totals, with every total worked out by
 * hand. The same scenario is written out in docs/testing-guide/golden-money-scenarios.md, so the
 * figures here and the figures a person checks in the org are the same figures.
 *
 * Ana Nolan gives three gifts and asks for part of one back:
 *   Gift 1: 100, all to General (the default fund).
 *   Gift 2: 250, split 150 to Building and 100 to General.
 *   Gift 3: 40, still Pending, so it counts nowhere yet.
 *   Refund: 50 of Gift 2, which takes 30 from Building and 20 from General (each fund gives back
 *   its share: 150 / 250 x 50 = 30 and 100 / 250 x 50 = 20).
 */
@IsTest(testFor='ApexClass:GiftService, ApexClass:RollupService')
private class GoldenGiftFundTotalsTest {
	@TestSetup
	static void makeData() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			GivingTestDataFactory.insertDefaultFund();
			Fund__c building = GivingTestDataFactory.buildFund('Building', false);
			insert building;
			GivingTestDataFactory.insertHouseholdContact('The Nolan Family', 'Ana', 'Nolan');
		}
	}

	@IsTest
	static void giftsSplitsAndARefundAddUpOnThePersonTheHouseholdAndEachFund() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact ana = [SELECT Id, AccountId FROM Contact WHERE LastName = 'Nolan' LIMIT 1];
			Id generalId = [SELECT Id FROM Fund__c WHERE Name = 'General' WITH SYSTEM_MODE LIMIT 1].Id;
			Id buildingId = [SELECT Id FROM Fund__c WHERE Name = 'Building' WITH SYSTEM_MODE LIMIT 1].Id;

			Gift__c first = GivingTestDataFactory.buildGift(ana.Id, 100);
			insert first;
			GivingRollupTestData.nextSave();

			Gift__c second = GivingTestDataFactory.buildGift(ana.Id, 250);
			try {
				GiftService.suppressDefaultAllocations = true;
				insert second;
			} finally {
				GiftService.suppressDefaultAllocations = false;
			}
			insert new List<Gift_Allocation__c>{
				GivingTestDataFactory.buildAllocation(second.Id, buildingId, 150),
				GivingTestDataFactory.buildAllocation(second.Id, generalId, 100)
			};
			GivingRollupTestData.nextSave();

			Gift__c pending = GivingTestDataFactory.buildGift(ana.Id, 40);
			pending.Status__c = 'Pending';
			insert pending;
			GivingRollupTestData.nextSave();

			Id refundId = GiftService.refund(second.Id, 50, 'Donor asked for part of it back');
			GivingRollupTestData.installShippedRollups();

			Test.startTest();
			GivingRollupTestData.recalculate(
				new Set<String>{
					GivingRollupTestData.CONTACT_TOTAL,
					GivingRollupTestData.CONTACT_COUNT,
					GivingRollupTestData.CONTACT_LARGEST,
					GivingRollupTestData.HOUSEHOLD_TOTAL,
					GivingRollupTestData.FUND_TOTAL,
					GivingRollupTestData.FUND_COUNT
				}
			);
			Test.stopTest();

			Map<Id, Decimal> refundByFund = new Map<Id, Decimal>();
			for (Gift_Allocation__c allocation : [
				SELECT Fund__c, Amount__c
				FROM Gift_Allocation__c
				WHERE Gift__c = :refundId
				WITH SYSTEM_MODE
			]) {
				refundByFund.put(allocation.Fund__c, allocation.Amount__c);
			}
			// 150 / 250 x 50 = 30 back from Building.
			Assert.areEqual(-30, refundByFund.get(buildingId), 'Building gives back its share of the refund.');
			// 100 / 250 x 50 = 20 back from General.
			Assert.areEqual(-20, refundByFund.get(generalId), 'General gives back its share of the refund.');

			Contact person = GivingRollupTestData.person(ana.Id);
			GivingTestDataFactory.assertRollupWrote(person.Total_Giving__c);
			// 100 + 250 - 50 refunded = 300; the 40 is Pending and not yet received.
			Assert.areEqual(300, person.Total_Giving__c, 'Ana\'s total giving.');
			// Gift 1 + Gift 2 = 2 gifts; a refund is not a gift and a Pending gift is not yet one.
			Assert.areEqual(2, person.Gift_Count__c, 'Ana\'s gift count.');
			// The larger of 100 and 250 = 250, the gift as given before the refund.
			Assert.areEqual(250, person.Largest_Gift__c, 'Ana\'s largest gift.');

			// The household holds what Ana holds: 100 + 250 - 50 = 300.
			Assert.areEqual(
				300,
				GivingRollupTestData.account(ana.AccountId).Total_Giving__c,
				'The Nolan household total.'
			);

			Fund__c general = GivingRollupTestData.fund(generalId);
			Fund__c building = GivingRollupTestData.fund(buildingId);
			// General: 100 from Gift 1 + 100 from Gift 2 - 20 refunded = 180.
			Assert.areEqual(180, general.Total_Raised__c, 'General fund total.');
			// Building: 150 from Gift 2 - 30 refunded = 120.
			Assert.areEqual(120, building.Total_Raised__c, 'Building fund total.');
			// 180 General + 120 Building = 300, the same as Ana's total: every dollar is in one fund.
			Assert.areEqual(
				person.Total_Giving__c,
				general.Total_Raised__c + building.Total_Raised__c,
				'The funds add up to the giving.'
			);
			// General was given to by Gift 1 and Gift 2 = 2.
			Assert.areEqual(2, general.Gift_Count__c, 'General fund gift count.');
			// Building was given to by Gift 2 only = 1.
			Assert.areEqual(1, building.Gift_Count__c, 'Building fund gift count.');
		}
	}
}
