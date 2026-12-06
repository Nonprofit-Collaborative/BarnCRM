/** Who must not be emailed: the one opt-out answer every kind of message uses. */
@IsTest(testFor='ApexClass:MessageLog')
private class MessageLogTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void optOutsAndUnreachableAddresses() {
		System.runAs(TestUsers.admin()) {
			Contact open = TestDataFactory.person(new Contact(LastName = 'Zzopen', Email = 'open@example.org'));
			Contact optedOut = TestDataFactory.person(
				new Contact(LastName = 'Zzout', Email = 'out@example.org', HasOptedOutOfEmail = true)
			);
			Contact noAddress = TestDataFactory.person(new Contact(LastName = 'Zznone'));
			insert as user new List<Contact>{ open, optedOut, noAddress };
			Set<Id> everyone = new Set<Id>{ open.Id, optedOut.Id, noAddress.Id };

			Test.startTest();
			Set<Id> out = MessageLog.optedOutOfEmail(everyone);
			Set<Id> unreachable = MessageLog.cannotBeEmailed(everyone);
			Test.stopTest();

			Assert.areEqual(new Set<Id>{ optedOut.Id }, out, 'only Email Opt Out counts as an opt-out');
			Assert.areEqual(
				new Set<Id>{ optedOut.Id, noAddress.Id },
				unreachable,
				'an opt-out or a missing address cannot be emailed'
			);
			Assert.isTrue(MessageLog.optedOutOfEmail(null).isEmpty(), 'nothing asked, nothing found');
			Assert.isTrue(MessageLog.cannotBeEmailed(new Set<Id>()).isEmpty(), 'nothing asked, nothing found');
		}
	}
}
