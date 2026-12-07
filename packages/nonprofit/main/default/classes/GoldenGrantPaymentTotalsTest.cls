/**
 * Golden money scenario: grant payments and a restricted grant's balance, with every total worked
 * out by hand. The same scenario is written out in docs/testing-guide/golden-money-scenarios.md.
 *
 * The Lakeside Foundation awards 25,000, restricted, for 1 January 2027 to 31 December 2028, paid
 * in three payments: 10,000 on 1 January 2027, 10,000 on 1 July 2027 and 5,000 on 1 January 2028.
 * The first and third arrive; the second is cancelled. Of the restricted money received, 4,000
 * and 2,500 are spent and 1,000 is released from the restriction.
 */
@IsTest(testFor='ApexClass:GrantPaymentService, ApexClass:GrantFundService')
private class GoldenGrantPaymentTotalsTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWithInstalledModules();
	}

	private static GrantPaymentService.Row row(Date dueDate, Decimal amount) {
		GrantPaymentService.Row payment = new GrantPaymentService.Row();
		payment.dueDate = dueDate;
		payment.amount = amount;
		return payment;
	}

	private static Grant__c totals(Id grantId) {
		return [
			SELECT
				Amount_Awarded__c,
				Amount_Received__c,
				Amount_Scheduled__c,
				Restricted_Received__c,
				Restricted_Spent__c,
				Restricted_Released__c,
				Restricted_Balance__c
			FROM Grant__c
			WHERE Id = :grantId
			WITH SYSTEM_MODE
		];
	}

	@IsTest
	static void paymentsAndTheRestrictedLedgerAddUp() {
		System.runAs(TestUsers.adminWithInstalledModules()) {
			Account funder = GrantTestData.funder('Lakeside Foundation');
			Grant__c grant = GrantTestData.grant('Literacy', funder.Id, GrantService.STAGE_AWARDED);
			grant.Amount_Awarded__c = 25000;
			grant.Restricted__c = true;
			grant.Award_Start_Date__c = Date.newInstance(2027, 1, 1);
			grant.Award_End_Date__c = Date.newInstance(2028, 12, 31);
			insert grant;

			// 10,000 + 10,000 + 5,000 = 25,000, the amount awarded, which the schedule must equal.
			GrantPaymentService.saveSchedule(
				grant.Id,
				null,
				new List<GrantPaymentService.Row>{
					row(Date.newInstance(2027, 1, 1), 10000),
					row(Date.newInstance(2027, 7, 1), 10000),
					row(Date.newInstance(2028, 1, 1), 5000)
				}
			);
			List<Grant_Payment__c> payments = [
				SELECT Id
				FROM Grant_Payment__c
				WHERE Grant__c = :grant.Id
				WITH SYSTEM_MODE
				ORDER BY Due_Date__c
			];
			// Scheduled before anything arrives: 10,000 + 10,000 + 5,000 = 25,000.
			Assert.areEqual(25000, totals(grant.Id).Amount_Scheduled__c, 'The whole award is scheduled.');

			Test.startTest();
			GrantPaymentService.markReceived(payments[0].Id);
			GrantPaymentService.markReceived(payments[2].Id);
			update new Grant_Payment__c(Id = payments[1].Id, Status__c = GrantPaymentService.STATUS_CANCELLED);
			insert new List<Restricted_Fund_Entry__c>{
				new Restricted_Fund_Entry__c(Grant__c = grant.Id, Type__c = 'Spent', Amount__c = 4000),
				new Restricted_Fund_Entry__c(Grant__c = grant.Id, Type__c = 'Spent', Amount__c = 2500),
				new Restricted_Fund_Entry__c(Grant__c = grant.Id, Type__c = 'Released', Amount__c = 1000)
			};
			Test.stopTest();

			Grant__c saved = totals(grant.Id);
			// Received: 10,000 (1 January 2027) + 5,000 (1 January 2028) = 15,000.
			Assert.areEqual(15000, saved.Amount_Received__c, 'Payments received.');
			// Scheduled once the July payment is cancelled: 25,000 - 10,000 = 15,000.
			Assert.areEqual(15000, saved.Amount_Scheduled__c, 'Payments still scheduled or received.');
			// Not yet scheduled: 25,000 awarded - 15,000 scheduled = 10,000, for staff to plan again.
			Assert.areEqual(10000, saved.Amount_Awarded__c - saved.Amount_Scheduled__c, 'Awarded but unscheduled.');
			// Restricted received: each received payment writes its own entry, 10,000 + 5,000 = 15,000.
			Assert.areEqual(15000, saved.Restricted_Received__c, 'Restricted money received.');
			// Spent: 4,000 + 2,500 = 6,500.
			Assert.areEqual(6500, saved.Restricted_Spent__c, 'Restricted money spent.');
			// Released: 1,000.
			Assert.areEqual(1000, saved.Restricted_Released__c, 'Restricted money released.');
			// Balance: 15,000 received - 6,500 spent - 1,000 released = 7,500.
			Assert.areEqual(7500, saved.Restricted_Balance__c, 'The restricted balance.');
		}
	}
}
