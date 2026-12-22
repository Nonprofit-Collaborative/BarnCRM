/**
 * The Erase person action's controller: a refusal reaches the screen as its own message, and a
 * preview and an erasure pass straight through to `PersonErasure`.
 */
@IsTest(testFor='ApexClass:PersonErasureController')
private class PersonErasureControllerTest {
	@TestSetup
	static void createTestUsers() {
		TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Erase_People' });
		TestUsers.admin();
	}

	/** An installed extension that fails in a way the erasure does not translate itself. */
	private class BrokenExtension implements PersonErasureExtension {
		public Set<Schema.SObjectField> fieldsToKeep(Schema.SObjectType personType) {
			throw new NullPointerException();
		}

		public List<PersonErasure.Change> erase(Id personId) {
			return new List<PersonErasure.Change>();
		}
	}

	@IsTest
	static void anUnexpectedFailureReachesTheScreenAsTheGenericMessageAndIsLogged() {
		System.runAs(TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Erase_People' })) {
			Contact person = jordan();
			ModuleExtensions.stubForTest(PersonErasureExtension.class, 'Test', new BrokenExtension(), false);

			Test.startTest();
			for (Boolean erasing : new List<Boolean>{ false, true }) {
				try {
					if (erasing) {
						PersonErasureController.erase(person.Id, 'Jordan Lee', 'PR-2');
					} else {
						PersonErasureController.preview(person.Id);
					}
					Assert.fail('A broken extension stops the action');
				} catch (AuraHandledException failed) {
					Assert.areEqual(
						BarnHelp.text('Core', 'Core_Households_ErrorUnexpected'),
						failed.getMessage(),
						'The screen is not given a stack trace'
					);
				}
			}

			Test.stopTest();

			// The two failures read the same way, so they are counted on one entry.
			Decimal failures = (Decimal) [
					SELECT SUM(Occurrences__c) total
					FROM Error_Log__c
					WHERE Context__c = 'PersonErasureController'
				][0]
				.get('total');
			Assert.areEqual(2, failures.intValue(), 'Each failure is in the Error Log for the administrator');
			Assert.areEqual(0, [SELECT COUNT() FROM Erasure__c], 'And nothing was recorded as erased');
		}
	}

	@IsTest
	static void somethingThatIsNotAPersonIsRefusedInItsOwnWords() {
		System.runAs(TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Erase_People' })) {
			ModuleExtensions.stubForTest(PersonErasureExtension.class, 'None', null, true);
			Contact person = jordan();
			try {
				PersonErasureController.preview(UserInfo.getUserId());
				Assert.fail('A user is not a person to erase');
			} catch (AuraHandledException refused) {
				Assert.areEqual(BarnHelp.text('Core', 'Core_Erase_NotAPerson'), refused.getMessage(), 'Its own words');
			}
		}
	}

	private static Contact jordan() {
		HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
		Contact person = TestDataFactory.person(new Contact(FirstName = 'Jordan', LastName = 'Lee'));
		insert person;
		return person;
	}

	@IsTest
	static void previewsThenErases() {
		System.runAs(TestUsers.withPermissionSets(new List<String>{ TestUsers.CORE_ADMIN, 'BarnCRM_Erase_People' })) {
			ModuleExtensions.stubForTest(PersonErasureExtension.class, 'None', null, true);
			Contact person = jordan();

			PersonErasure.Result preview = PersonErasureController.preview(person.Id);
			// The screen previews and erases in two requests, each with its own limits.
			Test.startTest();
			PersonErasure.Result done = PersonErasureController.erase(person.Id, 'Jordan Lee', 'PR-1');
			Test.stopTest();

			Assert.areEqual('Jordan Lee', preview.personName, 'The preview names the person to type');
			Assert.isFalse(preview.erased, 'The preview erased nothing');
			Assert.isTrue(done.erased, 'Erased');
			Assert.isNotNull(done.erasureId, 'With its audit record');
		}
	}

	@IsTest
	static void aRefusalReachesTheScreenAsItsOwnMessage() {
		System.runAs(TestUsers.admin()) {
			ModuleExtensions.stubForTest(PersonErasureExtension.class, 'None', null, true);
			Contact person = jordan();
			try {
				PersonErasureController.erase(person.Id, 'Jordan Lee', null);
				Assert.fail('Refused without the permission');
			} catch (AuraHandledException refused) {
				Assert.areEqual(
					BarnHelp.text('Core', 'Core_Erase_NoPermission'),
					refused.getMessage(),
					'Its own words'
				);
			}
		}
	}

	/** Editing a person is not enough: staff who own the record still need Erase People. */
	@IsTest
	static void staffWhoMayEditThePersonCannotPreviewOrErase() {
		User staff = TestUsers.standardUserWith('EraseStaff', new List<String>{ 'BarnCRM_Staff' });
		List<String> refusals = new List<String>();
		Id personId;

		Test.startTest();
		System.runAs(staff) {
			ModuleExtensions.stubForTest(PersonErasureExtension.class, 'None', null, true);
			personId = jordan().Id;
			for (Boolean erasing : new List<Boolean>{ false, true }) {
				try {
					if (erasing) {
						PersonErasureController.erase(personId, 'Jordan Lee', 'PR-3');
					} else {
						PersonErasureController.preview(personId);
					}
				} catch (AuraHandledException refused) {
					refusals.add(refused.getMessage());
				}
			}
		}
		Test.stopTest();

		String noPermission = BarnHelp.text('Core', 'Core_Erase_NoPermission');
		Assert.areEqual(new List<String>{ noPermission, noPermission }, refusals, 'Both are refused in plain words');
		System.runAs(TestUsers.admin()) {
			Contact person = [SELECT FirstName, LastName FROM Contact WHERE Id = :personId];
			Assert.areEqual('Jordan Lee', person.FirstName + ' ' + person.LastName, 'The person is untouched');
			Assert.areEqual(0, [SELECT COUNT() FROM Erasure__c], 'And no erasure was recorded');
		}
	}
}
