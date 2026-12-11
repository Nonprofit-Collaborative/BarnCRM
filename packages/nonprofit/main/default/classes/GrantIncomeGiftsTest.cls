/**
 * Grant payments told to Fundraising: a payment that becomes Received is told as Paid (the
 * funder's, with method Grant, its amount and received date); one that leaves Received, or a
 * received one deleted, is told as Removed; an expected payment is not told at all.
 */
@IsTest(testFor='ApexClass:GrantIncomeGifts, ApexClass:GrantPaymentReceivedHandler')
private class GrantIncomeGiftsTest {
	/** Fundraising's IncomeGifts as a test sees it. */
	private class FakeGifts implements Callable {
		List<Map<String, Object>> told = new List<Map<String, Object>>();

		public Object call(String action, Map<String, Object> args) {
			Assert.areEqual('record', action, 'Grants only records');
			for (Object one : (List<Object>) args.get('gifts')) {
				told.add((Map<String, Object>) one);
			}
			return null;
		}
	}

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(GrantTestData.ADMIN);
	}

	private static Grant__c award(Id funderId) {
		Grant__c grant = GrantTestData.grant('Literacy', funderId, GrantService.STAGE_AWARDED);
		grant.Amount_Awarded__c = 1000;
		insert grant;
		return grant;
	}

	@IsTest
	static void receivedIsToldAsPaidAndLeavingReceivedOrDeletingAsRemoved() {
		System.runAs(TestUsers.adminWith(GrantTestData.ADMIN)) {
			FakeGifts fake = new FakeGifts();
			GrantIncomeGifts.giftsForTest = fake;
			Account funder = GrantTestData.funder('Lakeside Foundation');
			Grant__c grant = award(funder.Id);
			Grant_Payment__c payment = new Grant_Payment__c(
				Grant__c = grant.Id,
				Due_Date__c = Date.newInstance(2027, 1, 1),
				Amount__c = 400,
				Status__c = GrantPaymentService.STATUS_EXPECTED
			);
			insert payment;
			Assert.areEqual(0, fake.told.size(), 'An expected payment is not money yet');

			// Updates carry only what changes: the grant it belongs to cannot be written again.
			Id paymentId = payment.Id;
			payment = new Grant_Payment__c(Id = paymentId);
			payment.Status__c = GrantPaymentService.STATUS_RECEIVED;
			payment.Received_Date__c = Date.newInstance(2027, 1, 5);
			update payment;
			Assert.areEqual(1, fake.told.size());
			Map<String, Object> paid = fake.told[0];
			Assert.areEqual('Paid', paid.get('status'));
			Assert.areEqual('Grants', paid.get('source'));
			Assert.areEqual(payment.Id, paid.get('key'));
			Assert.areEqual(400, paid.get('amount'));
			Assert.areEqual(Date.newInstance(2027, 1, 5), paid.get('giftDate'));
			Assert.areEqual(funder.Id, paid.get('accountId'), 'The funder is the donor');
			Assert.areEqual('Grant', paid.get('paymentMethod'));

			payment.Status__c = GrantPaymentService.STATUS_EXPECTED;
			update payment;
			Assert.areEqual('Removed', fake.told[1].get('status'), 'Leaving Received removes the gift');

			payment.Status__c = GrantPaymentService.STATUS_RECEIVED;
			update payment;
			fake.told.clear();
			delete payment;
			Assert.areEqual(1, fake.told.size());
			Assert.areEqual('Removed', fake.told[0].get('status'), 'A received payment deleted removes its gift');
		}
	}
}
