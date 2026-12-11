/**
 * Payments' pass of the nightly Record Cleanup (P-03): processed events past Days to Keep
 * Payment Events go; newer ones, and every Received event, are kept; the setting defaults to 365
 * and a changed value is used.
 */
@IsTest(testFor='ApexClass:PaymentEventCleanup, ApexClass:PaymentEventQueueKey, ApexTrigger:PaymentEventTrigger')
private class PaymentEventCleanupTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(PaymentsTestData.ADMIN);
	}

	/** The ids the cleanup names now. */
	private static Set<Id> named() {
		Set<Id> ids = new Set<Id>();
		Database.QueryLocatorIterator found = new PaymentEventCleanup().expiredRecords().iterator();
		while (found.hasNext()) {
			ids.add(found.next().Id);
		}
		return ids;
	}

	/** Events by name, each with its status and created that many days ago. */
	private static Map<String, Payment_Event__c> events(
		Map<String, String> statusByName,
		Map<String, Integer> ageByName
	) {
		Map<String, Payment_Event__c> byName = new Map<String, Payment_Event__c>();
		for (String name : statusByName.keySet()) {
			byName.put(
				name,
				new Payment_Event__c(
					Processor__c = PaymentService.STRIPE,
					Status__c = statusByName.get(name),
					Event_Key__c = 'stripe:evt_' + name
				)
			);
		}
		insert as system byName.values();
		Datetime now = Datetime.now();
		for (String name : ageByName.keySet()) {
			Test.setCreatedDate(byName.get(name).Id, now.addDays(-ageByName.get(name)));
		}
		return byName;
	}

	private static String keyOf(Id eventId) {
		return [SELECT Queue_Key__c FROM Payment_Event__c WHERE Id = :eventId WITH SYSTEM_MODE].Queue_Key__c;
	}

	/** Only a Received event carries the Queue Key the processor reads by, however it got there. */
	@IsTest
	static void onlyAWaitingEventCarriesTheQueueKey() {
		System.runAs(PaymentsTestData.admin()) {
			Map<String, Payment_Event__c> events = events(
				new Map<String, String>{ 'waiting' => 'Received', 'applied' => 'Applied' },
				new Map<String, Integer>()
			);
			Id waiting = events.get('waiting').Id;
			Assert.areEqual('Received', keyOf(waiting), 'A received event waits.');
			Assert.isNull(keyOf(events.get('applied').Id), 'A processed one does not.');

			update as system new Payment_Event__c(Id = waiting, Status__c = 'Failed');
			Assert.isNull(keyOf(waiting), 'Processed, it no longer waits.');
			update as system new Payment_Event__c(Id = waiting, Status__c = 'Received');
			Assert.areEqual('Received', keyOf(waiting), 'Set back to Received by hand, it waits again.');
			Assert.areEqual(1, PaymentEventProcessor.waiting(10).size(), 'And the processor finds it.');
		}
	}

	@IsTest
	static void processedEventsGoAfterTheDefaultYear() {
		System.runAs(PaymentsTestData.admin()) {
			Map<String, Payment_Event__c> events = events(
				new Map<String, String>{
					'applied' => 'Applied',
					'ignored' => 'Ignored',
					'rejected' => 'Rejected',
					'failed' => 'Failed',
					'justInside' => 'Applied',
					'received' => 'Received',
					'lastHour' => 'Applied'
				},
				new Map<String, Integer>{
					'applied' => 366,
					'ignored' => 366,
					'rejected' => 366,
					'failed' => 366,
					'justInside' => 364,
					'received' => 400
				}
			);

			Test.startTest();
			Set<Id> named = named();
			Test.stopTest();

			Assert.areEqual(365, PaymentEventCleanup.keepDays(), 'The shipped default');
			for (String name : new List<String>{ 'applied', 'ignored', 'rejected', 'failed' }) {
				Assert.isTrue(named.contains(events.get(name).Id), 'A processed event past 365 days goes: ' + name);
			}
			Assert.isFalse(named.contains(events.get('justInside').Id), 'An event under 365 days stays');
			Assert.isFalse(named.contains(events.get('received').Id), 'A Received event is never deleted');
			Assert.isFalse(named.contains(events.get('lastHour').Id), 'The last hour, which the cap counts, stays');
			Assert.areEqual(4, named.size(), 'Only the four processed and old events go');
		}
	}

	@IsTest
	static void aChangedSettingIsUsedAndOutOfRangeFallsBack() {
		System.runAs(PaymentsTestData.admin()) {
			ModuleSettings.setForTest(PaymentEventCleanup.SETTING, 60);
			Map<String, Payment_Event__c> events = events(
				new Map<String, String>{ 'past' => 'Ignored', 'inside' => 'Ignored', 'received' => 'Received' },
				new Map<String, Integer>{ 'past' => 61, 'inside' => 59, 'received' => 61 }
			);

			Test.startTest();
			Set<Id> named = named();
			Test.stopTest();

			Assert.areEqual(60, PaymentEventCleanup.keepDays(), 'The saved value is used');
			Assert.isTrue(named.contains(events.get('past').Id), 'Past 60 days goes');
			Assert.isFalse(named.contains(events.get('inside').Id), 'Under 60 days stays');
			Assert.isFalse(named.contains(events.get('received').Id), 'Received stays');

			ModuleSettings.setForTest(PaymentEventCleanup.SETTING, 10);
			Assert.areEqual(365, PaymentEventCleanup.keepDays(), 'Below the 30-day minimum reads as the default');
		}
	}
}
