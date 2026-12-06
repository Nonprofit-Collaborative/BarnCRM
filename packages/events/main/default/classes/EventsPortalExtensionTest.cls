/**
 * Core finds the Events portal actions by name, and the extension refuses a name it does not
 * offer. The payment link action is tested with the payments (EventPaymentsTest).
 */
@IsTest(testFor='ApexClass:EventsPortalExtension')
private class EventsPortalExtensionTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Events_Admin');
	}

	private static User staff() {
		return TestUsers.adminWith('Events_Admin');
	}

	@IsTest
	static void coreFindsThePaymentLinkActionByName() {
		System.runAs(staff()) {
			Assert.isTrue(
				PortalActionExtensions.forAction(EventsPortalExtension.SEND_LINK) instanceof EventsPortalExtension,
				'The payment link action is offered'
			);
		}
	}

	@IsTest
	static void refusesAnUnknownActionAndAMissingPerson() {
		System.runAs(staff()) {
			Contact ana = TestDataFactory.person(new Contact(FirstName = 'Ana', LastName = 'Guest'));
			insert as user ana;
			EventsPortalExtension extension = new EventsPortalExtension();

			Test.startTest();
			try {
				extension.run('Events.Nope', ana.Id, ana.Id);
				Assert.fail('An unknown action is refused');
			} catch (System.IllegalArgumentException refused) {
				Assert.isNotNull(refused.getMessage(), 'Refused');
			}
			try {
				extension.run(EventsPortalExtension.SEND_LINK, null, ana.Id);
				Assert.fail('A person is needed');
			} catch (System.IllegalArgumentException refused) {
				Assert.isNotNull(refused.getMessage(), 'Refused');
			}
			Test.stopTest();
		}
	}
}
