/**
 * Golden money scenario: soft credits, donor totals and donor levels, with every total worked out
 * by hand. The same scenario is written out in docs/testing-guide/golden-money-scenarios.md.
 *
 * Ana and Luis Garcia share a household, and household members are credited automatically.
 *   Ana gives 250 and 100. Luis is credited for both, automatically.
 *   Riverbend Manufacturing gives 1,000, and Luis is credited for all of it by hand as the solicitor.
 *   Ana asks for 40 of her 250 back, and Luis's credit for it goes down by the same 40.
 * The donor level ladder: Friend from 100, Sustainer from 1,000, Leadership Circle from 5,000.
 * A minimum is inclusive and a maximum exclusive.
 */
@IsTest(testFor='ApexClass:SoftCreditService, ApexClass:DonorLevelService')
private class GoldenSoftCreditTotalsTest {
	private static final String CONTACT_SOFT_COUNT = 'Contact_Soft_Credit_Count';

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Fundraising_Admin');
	}

	@IsTest
	static void hardAndSoftCreditsAddUpAndPlaceEachDonorOnTheLadder() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			RecognitionTestData.setAutomaticHouseholdCredits(true);
			GivingTestDataFactory.insertDefaultFund();
			insert new List<Donor_Level__c>{
				new Donor_Level__c(Name = 'Friend', Minimum_Amount__c = 100, Maximum_Amount__c = 1000),
				new Donor_Level__c(Name = 'Sustainer', Minimum_Amount__c = 1000, Maximum_Amount__c = 5000),
				new Donor_Level__c(Name = 'Leadership Circle', Minimum_Amount__c = 5000)
			};
			Account garcias = RecognitionTestData.household('The Garcia Family');
			Contact ana = RecognitionTestData.person('Ana', 'Garcia', garcias.Id);
			Contact luis = RecognitionTestData.person('Luis', 'Garcia', garcias.Id);
			Account riverbend = RecognitionTestData.organization('Riverbend Manufacturing');

			Gift__c larger = RecognitionTestData.gift(ana.Id, null, 250);
			RecognitionTestData.gift(ana.Id, null, 100);
			Gift__c corporate = RecognitionTestData.gift(null, riverbend.Id, 1000);
			RecognitionTestData.manualCredit(corporate.Id, luis.Id, 'Solicitor', 1000);
			GiftService.refund(larger.Id, 40, 'Donor asked for part of it back');
			GivingRollupTestData.installShippedRollups();

			Test.startTest();
			GivingRollupTestData.recalculate(
				new Set<String>{
					GivingRollupTestData.CONTACT_TOTAL,
					GivingRollupTestData.CONTACT_COUNT,
					GivingRollupTestData.HOUSEHOLD_TOTAL,
					GivingRollupTestData.ACCOUNT_TOTAL,
					GivingRollupTestData.CONTACT_SOFT_TOTAL,
					CONTACT_SOFT_COUNT
				}
			);
			Test.stopTest();

			Contact anaTotals = GivingRollupTestData.person(ana.Id);
			Contact luisTotals = GivingRollupTestData.person(luis.Id);
			GivingTestDataFactory.assertRollupWrote(anaTotals.Total_Giving__c);
			GivingTestDataFactory.assertRollupWrote(luisTotals.Total_Soft_Credits__c);

			// Ana: 250 + 100 - 40 refunded = 310.
			Assert.areEqual(310, anaTotals.Total_Giving__c, 'Ana\'s total giving.');
			// Ana: the 250 and the 100 = 2 gifts; the refund is not a gift.
			Assert.areEqual(2, anaTotals.Gift_Count__c, 'Ana\'s gift count.');
			// The household gave what Ana gave: 250 + 100 - 40 = 310. Soft credits are not giving.
			Assert.areEqual(
				310,
				GivingRollupTestData.account(garcias.Id).Total_Giving__c,
				'The Garcia household total.'
			);
			Decimal riverbendTotal = GivingRollupTestData.account(riverbend.Id).Total_Giving__c;
			// Riverbend: one gift of 1,000 = 1,000.
			Assert.areEqual(1000, riverbendTotal, 'Riverbend\'s total giving.');

			// Luis: 250 + 100 (household member) + 1,000 (solicitor) - 40 (the refund) = 1,310.
			Assert.areEqual(1310, luisTotals.Total_Soft_Credits__c, 'Luis\'s total soft credits.');
			// Luis is credited on the 250, the 100 and the 1,000 = 3 gifts; the refund is not a gift.
			Assert.areEqual(3, luisTotals.Soft_Credit_Count__c, 'Luis\'s soft credit count.');

			Map<String, Id> rung = new Map<String, Id>();
			List<Donor_Level__c> ladder = DonorLevelSelector.selectActiveLevels();
			for (Donor_Level__c level : ladder) {
				rung.put(level.Name, level.Id);
			}
			// Ana: 100 <= 310 < 1,000, so Friend.
			Assert.areEqual(
				rung.get('Friend'),
				DonorLevelService.levelFor(anaTotals.Total_Giving__c, ladder),
				'Ana is a Friend.'
			);
			// Riverbend: 1,000 is the Sustainer minimum, which is inclusive, so Sustainer.
			Assert.areEqual(
				rung.get('Sustainer'),
				DonorLevelService.levelFor(riverbendTotal, ladder),
				'Riverbend is a Sustainer.'
			);
			// Luis gave nothing himself: 0 < 100, below the lowest minimum, so no level. The ladder
			// measures giving, and his 1,310 of soft credits does not count toward it.
			Assert.isNull(
				DonorLevelService.levelFor(GivingRollupTestData.valueOf(luisTotals.Total_Giving__c), ladder),
				'Luis is on no level.'
			);
		}
	}
}
