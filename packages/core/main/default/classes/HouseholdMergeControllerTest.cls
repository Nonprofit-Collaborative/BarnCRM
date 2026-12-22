/**
 * What the merge and split screen calls, including the read only check.
 */
@IsTest(testFor='ApexClass:HouseholdMergeController')
private class HouseholdMergeControllerTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void theScreenIsToldWhenThePersonCanEdit() {
		System.runAs(TestUsers.admin()) {
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			Account household = HouseholdTestDataFactory.newHousehold('The Garcia Family');
			Database.insert(household, AccessLevel.SYSTEM_MODE);

			Test.startTest();
			Boolean canEdit = HouseholdMergeController.canEdit(household.Id);
			Test.stopTest();

			Assert.isTrue(canEdit, 'The person who created it can edit it');
			Assert.isFalse(HouseholdMergeController.canEdit(null), 'Nothing is not editable');
		}
	}

	@IsTest
	static void previewReachesTheScreen() {
		System.runAs(TestUsers.admin()) {
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			Account survivor = HouseholdTestDataFactory.newHousehold('The Garcia Family');
			Account victim = HouseholdTestDataFactory.newHousehold('Garcia Household');
			Database.insert(new List<Account>{ survivor, victim }, AccessLevel.SYSTEM_MODE);

			Test.startTest();
			HouseholdMergeService.MergePreview preview = HouseholdMergeController.preview(survivor.Id, victim.Id);
			Test.stopTest();

			Assert.areEqual(survivor.Id, preview.survivorId, 'The survivor comes back');
			Assert.isTrue(preview.canEdit, 'The person who created both may merge them');
			Assert.isFalse(preview.fields.isEmpty(), 'There is something to compare');
		}
	}

	@IsTest
	static void mergeFromTheScreenReturnsTheSurvivor() {
		System.runAs(TestUsers.admin()) {
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			Contact maria = HouseholdTestDataFactory.newContact('Ms.', 'Maria', 'Garcia');
			Contact wei = HouseholdTestDataFactory.newContact('Mr.', 'Wei', 'Lee');
			insert new List<Contact>{ maria, wei };
			Id survivorId = [SELECT AccountId FROM Contact WHERE Id = :maria.Id].AccountId;
			Id victimId = [SELECT AccountId FROM Contact WHERE Id = :wei.Id].AccountId;

			Test.startTest();
			HouseholdMergeService.MergeResult result = HouseholdMergeController.mergeHouseholds(
				survivorId,
				victimId,
				new Map<String, String>()
			);
			Test.stopTest();

			Assert.areEqual(survivorId, result.survivorId, 'The screen is sent to the survivor');
			Assert.areEqual(
				2,
				[SELECT Member_Count__c FROM Account WHERE Id = :survivorId].Member_Count__c,
				'Both people are in it'
			);
		}
	}

	@IsTest
	static void splitFromTheScreenReturnsTheNewHousehold() {
		System.runAs(TestUsers.admin()) {
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			Contact maria = HouseholdTestDataFactory.newContact('Ms.', 'Maria', 'Garcia');
			insert maria;
			Id householdId = [SELECT AccountId FROM Contact WHERE Id = :maria.Id].AccountId;
			Contact wei = HouseholdTestDataFactory.newContact('Mr.', 'Wei', 'Lee');
			wei.AccountId = householdId;
			insert wei;

			Test.startTest();
			Id created = HouseholdMergeController.splitHousehold(householdId, new List<Id>{ wei.Id }, null);
			Test.stopTest();

			Assert.isNotNull(created, 'The screen is sent to the household that was created');
			Assert.areEqual(created, [SELECT AccountId FROM Contact WHERE Id = :wei.Id].AccountId, 'Wei is in it');
		}
	}

	@IsTest
	static void aRefusalReachesTheScreenAsSomethingAPersonCanRead() {
		System.runAs(TestUsers.admin()) {
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			Account household = HouseholdTestDataFactory.newHousehold('The Garcia Family');
			Account organization = TestDataFactory.organization(new Account(Name = 'Bay Area Food Bank'));
			Database.insert(new List<Account>{ household, organization }, AccessLevel.SYSTEM_MODE);

			String message;
			Test.startTest();
			try {
				HouseholdMergeController.mergeHouseholds(household.Id, organization.Id, new Map<String, String>());
			} catch (Exception e) {
				message = e.getMessage();
			}
			Test.stopTest();

			Assert.areEqual(
				BarnHelp.text('Core', 'Core_HouseholdMerge_ErrorNotHousehold'),
				message,
				'The screen shows the same words the guide quotes'
			);
		}
	}

	/**
	 * A failure the package did not expect reaches the screen as the plain message, and the
	 * platform's wording goes to the Error Log. The comparison's reads strip what a person
	 * cannot read rather than fail, so no user's access produces one any more:
	 * the test raises it.
	 */
	@IsTest
	static void aPlatformFailureReachesTheScreenInPlainWords() {
		System.runAs(TestUsers.admin()) {
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			Account survivor = HouseholdTestDataFactory.newHousehold('The Garcia Family');
			Account victim = HouseholdTestDataFactory.newHousehold('Garcia Household');
			Database.insert(new List<Account>{ survivor, victim }, AccessLevel.SYSTEM_MODE);
			HouseholdMergeController.previewFailureForTest = new QueryException(
				'Insufficient permissions: secure query included inaccessible field'
			);

			String message;
			Test.startTest();
			try {
				HouseholdMergeController.preview(survivor.Id, victim.Id);
			} catch (Exception e) {
				message = e.getMessage();
			}
			Test.stopTest();

			Assert.areEqual(
				BarnHelp.text('Core', 'Core_Households_ErrorUnexpected'),
				message,
				'The person is told something went wrong, in words meant for them'
			);
			Assert.areEqual(
				1,
				[
					SELECT COUNT()
					FROM Error_Log__c
					WHERE Context__c = :Label.Core_HouseholdMerge_ErrorContext
				],
				'What actually happened is in the Error Log for the administrator'
			);
		}
	}

	/** Two households, owned by this person, so that sharing never decides the outcome. */
	private static List<Account> householdsOwnedBy(User owner) {
		HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
		List<Account> households = new List<Account>{
			HouseholdTestDataFactory.newHousehold('The Garcia Family'),
			HouseholdTestDataFactory.newHousehold('Garcia Household')
		};
		for (Account household : households) {
			household.OwnerId = owner.Id;
		}
		Database.insert(households, AccessLevel.SYSTEM_MODE);
		return households;
	}

	@IsTest
	static void staffMergeTwoHouseholdsFromTheScreen() {
		System.runAs(TestUsers.admin()) {
			User staff = TestUsers.minimumAccessUserWith('HmcStaff', new List<String>{ 'BarnCRM_Staff' });
			List<Account> households = householdsOwnedBy(staff);
			Boolean canEdit;
			HouseholdMergeService.MergeResult result;

			Test.startTest();
			System.runAs(staff) {
				canEdit = HouseholdMergeController.canEdit(households[0].Id);
				result = HouseholdMergeController.mergeHouseholds(
					households[0].Id,
					households[1].Id,
					new Map<String, String>()
				);
			}
			Test.stopTest();

			Assert.isTrue(canEdit, 'Staff are offered the merge on a household they may edit');
			Assert.areEqual(households[0].Id, result.survivorId, 'The screen is sent to the survivor');
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Account WHERE Id = :households[1].Id AND IsDeleted = FALSE],
				'The other household was merged away'
			);
		}
	}

	@IsTest
	static void aReaderCanNeitherMergeNorSplit() {
		System.runAs(TestUsers.admin()) {
			User reader = TestUsers.peopleReaderWith('HmcReader', new List<String>{ 'BarnCRM_Read_Only' });
			List<Account> households = householdsOwnedBy(TestUsers.admin());
			Contact maria = HouseholdTestDataFactory.newContact('Ms.', 'Maria', 'Garcia');
			maria.AccountId = households[0].Id;
			insert maria;
			Boolean canEdit;
			List<String> refusals = new List<String>();

			Test.startTest();
			System.runAs(reader) {
				canEdit = HouseholdMergeController.canEdit(households[0].Id);
				try {
					HouseholdMergeController.mergeHouseholds(
						households[0].Id,
						households[1].Id,
						new Map<String, String>()
					);
				} catch (AuraHandledException refused) {
					refusals.add(refused.getMessage());
				}
				try {
					HouseholdMergeController.splitHousehold(households[0].Id, new List<Id>{ maria.Id }, null);
				} catch (AuraHandledException refused) {
					refusals.add(refused.getMessage());
				}
			}
			Test.stopTest();

			String noEdit = BarnHelp.text('Core', 'Core_HouseholdMerge_ErrorNoEditAccess');
			Assert.isFalse(canEdit, 'The screen offers a reader nothing');
			Assert.areEqual(new List<String>{ noEdit, noEdit }, refusals, 'Both are refused in plain words');
			Assert.areEqual(
				2,
				[SELECT COUNT() FROM Account WHERE Id IN :households AND IsDeleted = FALSE],
				'Both households are still there'
			);
			Assert.areEqual(
				households[0].Id,
				[SELECT AccountId FROM Contact WHERE Id = :maria.Id].AccountId,
				'Nobody was moved'
			);
		}
	}
}
