/**
 * Payments' Org Checkup: it reports a processor not
 * connected, a Stripe credential that fails a test call or holds a key for the other mode,
 * processing not scheduled (and schedules it) and events waiting; it is quiet when Payments is
 * turned off, and tells Core's Site check it needs a Site with the receiver set.
 */
@IsTest(testFor='ApexClass:PaymentsHealthCheckExtension')
private class PaymentsHealthCheckExtensionTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(PaymentsTestData.ADMIN);
	}

	private static Set<String> keys(List<HealthCheckService.Finding> findings) {
		// Read through JSON: the finding's fields are Core's and not namespace accessible.
		Set<String> found = new Set<String>();
		for (Object finding : (List<Object>) JSON.deserializeUntyped(JSON.serialize(findings))) {
			found.add(String.valueOf(((Map<String, Object>) finding).get('key')));
		}
		return found;
	}

	/** Perf review P-07: jobs at the earlier minutes still count, and scheduling moves them. */
	@IsTest
	static void jobsAtTheEarlierMinutesCountAndSchedulingMovesThem() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.stopProcessing();
			Test.startTest();
			for (Integer minute : PaymentEventProcessor.EARLIER_MINUTES) {
				ScheduledJobSelector.schedule(
					PaymentEventProcessor.jobName(minute),
					'0 ' + minute + ' * * * ?',
					new PaymentEventProcessor()
				);
			}
			Assert.isTrue(PaymentEventProcessor.isScheduled(), 'The earlier set counts as scheduled');
			PaymentEventProcessor.schedule();
			Test.stopTest();
			for (Integer minute : PaymentEventProcessor.EARLIER_MINUTES) {
				Assert.isFalse(
					ScheduledJobSelector.isScheduled(PaymentEventProcessor.jobName(minute)),
					'Moved: ' + minute
				);
			}
			for (Integer minute : PaymentEventProcessor.MINUTES) {
				Assert.isTrue(ScheduledJobSelector.isScheduled(PaymentEventProcessor.jobName(minute)), 'At ' + minute);
			}
		}
	}

	@IsTest
	static void missingSetupIsReportedAndFixed() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.stopProcessing();
			PaymentsHealthCheckExtension extension = new PaymentsHealthCheckExtension();
			Payment_Event__c waiting = PaymentsTestData.event(PaymentService.STRIPE, 'stripe:evt_w', '{}', null);
			Test.setCreatedDate(waiting.Id, Datetime.now().addHours(-2));

			Set<String> found = keys(extension.findings());
			Assert.isTrue(found.contains('payments_keys_missing'), 'No keys: ' + found);
			Assert.isTrue(found.contains(PaymentsHealthCheckExtension.FIX_SCHEDULE), 'Not scheduled');
			Assert.isTrue(found.contains('payments_waiting'), 'Waiting: ' + found);
			Assert.isFalse(found.contains('payments_cap_reached'), 'No cap hit yet: ' + found);
			Assert.isTrue(PaymentService.noteCapHit(), 'The receiver hit its cap');
			Assert.isTrue(keys(extension.findings()).contains('payments_cap_reached'), 'The cap hit is reported');

			Test.startTest();
			String done = extension.runFix(
				PaymentsHealthCheckExtension.FIX_SCHEDULE,
				extension.fixScope(PaymentsHealthCheckExtension.FIX_SCHEDULE)
			);
			Test.stopTest();
			Assert.isNotNull(done, 'Says what it did');
			Assert.isTrue(PaymentEventProcessor.isScheduled(), 'Scheduled');
			PaymentsTestData.connect(PaymentService.STRIPE);
			Assert.isFalse(keys(extension.findings()).contains('payments_keys_missing'), 'Connected');
		}
	}

	@IsTest
	static void aStripeKeyForTheOtherModeIsReported() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.connect(PaymentService.STRIPE);
			PaymentsTestData.mode(PaymentService.LIVE);
			PaymentsTestData.Processors mock = PaymentsTestData.processors()
				.answer('balance', 200, '{"object":"balance","livemode":false}');

			Test.startTest();
			Set<String> found = keys(new PaymentsHealthCheckExtension().findings());
			Test.stopTest();

			Assert.isTrue(found.contains('payments_mode_mismatch'), 'A test key in Live mode');
			Assert.isFalse(found.contains('payments_connection_failed'), 'It answered');
			Assert.isTrue(
				mock.last('balance').getEndpoint().startsWith(PaymentStripe.ENDPOINT),
				'A test call through the Named Credential'
			);
		}
	}

	@IsTest
	static void aStripeCredentialThatStoppedWorkingIsReported() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsTestData.connect(PaymentService.STRIPE);
			PaymentsTestData.processors().answer('balance', 401, '{"error":{"message":"Invalid API Key"}}');

			Test.startTest();
			Set<String> found = keys(new PaymentsHealthCheckExtension().findings());
			Test.stopTest();

			Assert.isTrue(found.contains('payments_connection_failed'), 'Reported: ' + found);
			Assert.isFalse(found.contains('payments_keys_missing'), 'It is connected');
			Assert.isFalse(found.contains('payments_mode_mismatch'), 'Nothing to compare');
		}
	}

	@IsTest
	static void theReceiverNeedsASiteWithItsGuestSet() {
		System.runAs(PaymentsTestData.admin()) {
			PaymentsHealthCheckExtension extension = new PaymentsHealthCheckExtension();
			Assert.isTrue(extension.servesPublicPages(), 'Processors send their news to the Site');
			Assert.areEqual(PaymentsHealthCheckExtension.GUEST_PERMISSION_SET, extension.guestPermissionSet());
			Assert.isNotNull(extension.fixLabel(PaymentsHealthCheckExtension.FIX_SCHEDULE), 'Labelled');
			Assert.isNull(extension.fixLabel('other'), 'Not its key');
			Assert.isNull(extension.fixScope('other'), 'Not its key');
			Assert.isNull(extension.runFix('other', null), 'Not its key');
		}
	}

	@IsTest
	static void quietWhenTurnedOff() {
		System.runAs(PaymentsTestData.admin()) {
			SettingsService.setForTest('Modules_Turned_Off__c', 'Payments');
			AutomationControl.clearCache();
			Assert.isTrue(new PaymentsHealthCheckExtension().findings().isEmpty(), 'Turned off');
		}
	}
}
