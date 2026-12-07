/**
 * Payments subscriptions in Giving:
 * the listener fills a recurring gift's processor ids once and records each failure, card update
 * and cancellation once as a Recurring Gift Event, which the health rules apply to the gift's
 * health; a successful charge resets the health with no event.
 */
@IsTest(testFor='ApexClass:GivingDonations, ApexClass:RecurringGiftUpkeep')
private class GivingSubscriptionsTest {
	@TestSetup
	static void makeData() {
		TestUsers.adminWith('Fundraising_Admin');
	}

	private static User admin() {
		return TestUsers.adminWith('Fundraising_Admin');
	}

	private static List<Commitment__c> recurring(Integer count) {
		List<Contact> people = new List<Contact>();
		for (Integer i = 0; i < count; i++) {
			people.add(TestDataFactory.person(new Contact(FirstName = 'Sam', LastName = 'Zzsub' + i)));
		}
		insert as user people;
		List<Commitment__c> gifts = new List<Commitment__c>();
		for (Contact person : people) {
			gifts.add(
				new Commitment__c(
					Type__c = 'Recurring',
					Status__c = 'Active',
					Donor_Contact__c = person.Id,
					Amount__c = 20,
					Frequency__c = 'Monthly',
					Start_Date__c = Date.today()
				)
			);
		}
		insert as user gifts;
		return gifts;
	}

	private static Map<String, Object> change(Id source, String event, String key) {
		return new Map<String, Object>{
			'subscriptionId' => 'sub_' + source,
			'customerId' => 'cus_' + source,
			'sourceRecordId' => source,
			'event' => event,
			'eventKey' => key,
			'eventDate' => Date.today(),
			'cardExpires' => event == 'cardUpdated' ? Date.newInstance(2034, 12, 31) : null,
			'detail' => 'From the processor'
		};
	}

	private static Object tell(List<Map<String, Object>> changes) {
		return new GivingDonations().call('subscriptionsChanged', new Map<String, Object>{ 'changes' => changes });
	}

	@IsTest
	static void fillsTheIdsAndRecordsEachChangeOnce() {
		System.runAs(admin()) {
			Commitment__c gift = recurring(1)[0];
			List<Map<String, Object>> changes = new List<Map<String, Object>>{
				change(gift.Id, 'chargeFailed', 'stripe:evt_1'),
				change(gift.Id, 'cardUpdated', 'stripe:evt_2')
			};

			Test.startTest();
			Object answer = tell(changes);
			tell(changes);
			Test.stopTest();

			Assert.areEqual(true, answer, 'the bulk form is handled');
			Commitment__c after = [
				SELECT Processor_Subscription_Id__c, Processor_Customer_Id__c, Failed_Charges__c, Card_Expires__c
				FROM Commitment__c
				WHERE Id = :gift.Id
			];
			Assert.areEqual('sub_' + gift.Id, after.Processor_Subscription_Id__c);
			Assert.areEqual('cus_' + gift.Id, after.Processor_Customer_Id__c);
			Assert.areEqual(1, after.Failed_Charges__c, 'a repeated change counts once');
			Assert.areEqual(Date.newInstance(2034, 12, 31), after.Card_Expires__c);
			Assert.areEqual(
				2,
				[SELECT COUNT() FROM Recurring_Gift_Event__c WHERE Commitment__c = :gift.Id],
				'one event per processor event'
			);
		}
	}

	@IsTest
	static void keepsIdsAlreadySetAndIgnoresUnknownNews() {
		System.runAs(admin()) {
			Commitment__c gift = recurring(1)[0];
			gift.Processor_Subscription_Id__c = 'sub_kept';
			update as user gift;
			Map<String, Object> unknown = change(gift.Id, 'somethingElse', 'stripe:evt_9');

			Test.startTest();
			tell(new List<Map<String, Object>>{ unknown, change(null, 'cancelled', 'stripe:x') });
			Test.stopTest();

			Commitment__c after = [
				SELECT Processor_Subscription_Id__c, Processor_Customer_Id__c
				FROM Commitment__c
				WHERE Id = :gift.Id
			];
			Assert.areEqual('sub_kept', after.Processor_Subscription_Id__c);
			Assert.areEqual('cus_' + gift.Id, after.Processor_Customer_Id__c);
			Assert.areEqual(0, [SELECT COUNT() FROM Recurring_Gift_Event__c]);
		}
	}

	@IsTest
	static void aRunOfManyChangesIsOneWrite() {
		System.runAs(admin()) {
			List<Commitment__c> gifts = recurring(41);
			List<Map<String, Object>> changes = new List<Map<String, Object>>();
			for (Integer i = 1; i < gifts.size(); i++) {
				changes.add(change(gifts[i].Id, 'chargeSucceeded', 'stripe:evt_' + i));
			}

			Test.startTest();
			tell(new List<Map<String, Object>>{ change(gifts[0].Id, 'chargeSucceeded', 'stripe:evt_0') });
			Integer oneDml = Limits.getDmlStatements();
			Integer oneQueries = Limits.getQueries();
			tell(changes);
			Integer manyDml = Limits.getDmlStatements() - oneDml;
			Integer manyQueries = Limits.getQueries() - oneQueries;
			Test.stopTest();

			// Other modules' Commitment handlers add their own cost per run (a full org measured
			// 9 statements for forty changes against 3 for one), so the check is that forty
			// changes cost far less than one write per change, not an absolute ceiling.
			Assert.isTrue(
				manyDml < changes.size() / 2 && manyQueries < changes.size() / 2,
				'not one write per change: dml ' +
					manyDml +
					' vs ' +
					oneDml +
					', queries ' +
					manyQueries +
					' vs ' +
					oneQueries
			);
			Assert.areEqual(0, [SELECT COUNT() FROM Recurring_Gift_Event__c], 'a successful charge writes no event');
			Assert.areEqual(41, [SELECT COUNT() FROM Commitment__c WHERE Failed_Charges__c = 0]);
		}
	}

	@IsTest
	static void aSuccessfulChargeResetsHealthWithoutAnEvent() {
		System.runAs(admin()) {
			List<Commitment__c> gifts = recurring(2);
			Map<String, Object> failed = change(gifts[0].Id, 'chargeFailed', 'stripe:evt_f1');
			failed.put('eventDate', Date.today().addDays(-2));
			Map<String, Object> cancelled = change(gifts[0].Id, 'cancelled', 'stripe:evt_c1');
			cancelled.put('eventDate', Date.today().addDays(-1));
			Map<String, Object> laterFailure = change(gifts[1].Id, 'chargeFailed', 'stripe:evt_f2');
			laterFailure.put('eventDate', Date.today().addDays(1));
			Map<String, Object> earlierSuccess = change(gifts[1].Id, 'chargeSucceeded', 'stripe:evt_s2');

			Test.startTest();
			tell(new List<Map<String, Object>>{ failed, cancelled });
			tell(new List<Map<String, Object>>{ change(gifts[0].Id, 'chargeSucceeded', 'stripe:evt_s1') });
			tell(new List<Map<String, Object>>{ laterFailure, earlierSuccess });
			Test.stopTest();

			Map<Id, Commitment__c> after = new Map<Id, Commitment__c>(
				[SELECT Failed_Charges__c, Processor_Cancelled__c FROM Commitment__c WHERE Id IN :gifts]
			);
			Assert.areEqual(0, after.get(gifts[0].Id).Failed_Charges__c, 'the success resets the failures');
			Assert.isNull(after.get(gifts[0].Id).Processor_Cancelled__c, 'and clears the cancellation');
			Assert.areEqual(1, after.get(gifts[1].Id).Failed_Charges__c, 'a failure after the success still counts');
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Recurring_Gift_Event__c WHERE Event_Type__c = 'Charge Succeeded'],
				'successes are kept as gifts and payments only'
			);
			Assert.areEqual(3, [SELECT COUNT() FROM Recurring_Gift_Event__c], 'failures and cancellations are kept');
		}
	}
}
