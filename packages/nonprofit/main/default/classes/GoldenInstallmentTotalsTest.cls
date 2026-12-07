/**
 * Golden money scenario: a pledge paid in installments, with every total worked out by hand. The
 * same scenario is written out in docs/testing-guide/golden-money-scenarios.md.
 *
 * Ana Nolan pledges 1,000 in three monthly payments of 333.33 from 15 January 2027. Three even
 * payments of 333.33 make 999.99, so the last payment carries the extra cent. She then pays the
 * first payment in full and 200 toward the second.
 */
@IsTest(testFor='ApexClass:CommitmentService, ApexClass:GiftCommitmentHandler')
private class GoldenInstallmentTotalsTest {
	// Totals are recalculated in the save in every test: a stored value lasts one transaction.
	static {
		RollupTestSupport.recalculateInTheSave();
	}

	@TestSetup
	static void makeData() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			GivingTestDataFactory.insertDefaultFund();
			GivingTestDataFactory.insertHouseholdContact('The Nolan Family', 'Ana', 'Nolan');
			GivingRollupTestData.installShippedRollups();
		}
	}

	private static Commitment__c pledgeOf(Id donorId) {
		return new Commitment__c(
			Type__c = 'Pledge',
			Status__c = 'Active',
			Donor_Contact__c = donorId,
			Expected_Total__c = 1000,
			Amount__c = 333.33,
			Frequency__c = 'Monthly',
			Start_Date__c = Date.newInstance(2027, 1, 15),
			Payments_Planned__c = 3
		);
	}

	@IsTest
	static void theScheduleHoldsThePledgeToTheCent() {
		// runs-as: deploying user (pure logic: builds an unsaved schedule, no DML or SOQL)
		List<Scheduled_Payment__c> plan = CommitmentService.buildSchedule(pledgeOf(null));

		Assert.areEqual(3, plan.size(), 'Three payments.');
		// First payment: the even amount, 333.33.
		Assert.areEqual(333.33, plan[0].Expected_Amount__c, 'The first payment.');
		// Second payment: the even amount, 333.33.
		Assert.areEqual(333.33, plan[1].Expected_Amount__c, 'The second payment.');
		// Last payment: 1,000 - 333.33 - 333.33 = 333.34.
		Assert.areEqual(333.34, plan[2].Expected_Amount__c, 'The last payment carries the extra cent.');
		// 333.33 + 333.33 + 333.34 = 1,000, the pledge.
		Assert.areEqual(
			1000,
			plan[0].Expected_Amount__c + plan[1].Expected_Amount__c + plan[2].Expected_Amount__c,
			'The schedule adds up to the pledge.'
		);
		// 15 January, then 15 February, then 15 March.
		Assert.areEqual(
			new List<Date>{
				Date.newInstance(2027, 1, 15),
				Date.newInstance(2027, 2, 15),
				Date.newInstance(2027, 3, 15)
			},
			new List<Date>{ plan[0].Due_Date__c, plan[1].Due_Date__c, plan[2].Due_Date__c },
			'One payment a month.'
		);
	}

	@IsTest
	static void paymentsReduceThePledgeBalanceOnThePledgeThePersonAndTheHousehold() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact ana = [SELECT Id, AccountId FROM Contact WHERE LastName = 'Nolan' LIMIT 1];
			Commitment__c pledge = pledgeOf(ana.Id);
			insert pledge;
			GivingRollupTestData.nextSave();

			// Both payments are saved together, as an import saves them; each links to the
			// earliest payment not yet claimed, so the first pays payment 1 and the second
			// payment 2. Two saves in one test method share one transaction's limits, so the
			// second would queue its totals, and the pledge's new balance would reach Ana only
			// on a second queue run, which a test cannot chain.
			Gift__c first = GivingTestDataFactory.buildGift(ana.Id, 333.33);
			first.Gift_Date__c = Date.newInstance(2027, 1, 15);
			first.Commitment__c = pledge.Id;
			Gift__c second = GivingTestDataFactory.buildGift(ana.Id, 200);
			second.Gift_Date__c = Date.newInstance(2027, 2, 15);
			second.Commitment__c = pledge.Id;
			Test.startTest();
			insert new List<Gift__c>{ first, second };
			GivingRollupTestData.nextSave();
			Test.stopTest();

			Commitment__c saved = [
				SELECT Expected_Total__c, Paid_To_Date__c, Balance__c
				FROM Commitment__c
				WHERE Id = :pledge.Id
				WITH SYSTEM_MODE
			];
			// Paid: 333.33 + 200 = 533.33.
			Assert.areEqual(533.33, saved.Paid_To_Date__c, 'Paid to date.');
			// Still owed: 1,000 - 533.33 = 466.67.
			Assert.areEqual(466.67, saved.Balance__c, 'The pledge balance.');

			List<Scheduled_Payment__c> payments = [
				SELECT Expected_Amount__c, Paid_Amount__c, Status__c
				FROM Scheduled_Payment__c
				WHERE Commitment__c = :pledge.Id
				WITH SYSTEM_MODE
				ORDER BY Sequence__c
			];
			Assert.areEqual(3, payments.size(), 'Three payments were scheduled.');
			// Last payment as saved: 1,000 - 333.33 - 333.33 = 333.34.
			Assert.areEqual(333.34, payments[2].Expected_Amount__c, 'The saved last payment.');
			// First payment: 333.33 paid of 333.33 expected, so Paid.
			Assert.areEqual('Paid', payments[0].Status__c, 'The first payment is paid.');
			Assert.areEqual(333.33, payments[0].Paid_Amount__c, 'The first payment\'s paid amount.');
			// Second payment: 200 paid of 333.33 expected, so Partially paid, with 133.33 to go.
			Assert.areEqual('Partially paid', payments[1].Status__c, 'The second payment is partly paid.');
			Assert.areEqual(200, payments[1].Paid_Amount__c, 'The second payment\'s paid amount.');

			Contact person = GivingRollupTestData.person(ana.Id);
			GivingTestDataFactory.assertRollupWrote(person.Pledge_Balance__c);
			// Ana owes what the pledge owes: 1,000 - 533.33 = 466.67.
			Assert.areEqual(466.67, person.Pledge_Balance__c, 'Ana\'s pledge balance.');
			// And so does her household: 466.67.
			Assert.areEqual(
				466.67,
				GivingRollupTestData.account(ana.AccountId).Pledge_Balance__c,
				'The household\'s pledge balance.'
			);
		}
	}
}
