/**
 * Tests for CoexistenceService.
 *
 * Maria's org decides how people belong to households; detection only proposes the flexible
 * way while nobody has chosen. These tests cover the proposal, the refusal to overwrite a
 * choice already made, and the switches that would strand a person.
 */
@IsTest(testFor='ApexClass:CoexistenceService')
private class CoexistenceServiceTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	@IsTest
	static void membershipDefaultsToContactMode() {
		System.runAs(TestUsers.admin()) {
			System.assertEquals(
				CoexistenceService.MEMBERSHIP_CONTACT,
				CoexistenceService.getMembershipMode(),
				'Contact mode is the default until something changes it.'
			);
		}
	}

	@IsTest
	static void npspOrgKeepsTheSimpleWayAndSavesNothing() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
			shape.hasNpsp = true;
			OrgShapeDetector.overrideShape = shape;

			Test.startTest();
			String applied = CoexistenceService.applyDetectedMembershipIfUnset();
			Test.stopTest();

			System.assertEquals(CoexistenceService.MEMBERSHIP_CONTACT, applied, 'NPSP keeps contact membership.');
			System.assert(
				!CoexistenceService.membershipModeChosen(),
				'A blank already means the simple way, so nothing is written.'
			);
		}
	}

	@IsTest
	static void personAccountsOrgGetsJunctionMembership() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
			shape.hasPersonAccounts = true;
			OrgShapeDetector.overrideShape = shape;

			Test.startTest();
			String applied = CoexistenceService.applyDetectedMembershipIfUnset();
			Test.stopTest();

			System.assertEquals(CoexistenceService.MEMBERSHIP_JUNCTION, applied, 'Person Accounts need the junction.');
			System.assertEquals(
				CoexistenceService.MEMBERSHIP_JUNCTION,
				CoexistenceService.getMembershipMode(),
				'The proposal is saved, not only returned.'
			);
		}
	}

	@IsTest
	static void nonprofitCloudOrgGetsJunctionMembership() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
			shape.hasIndustriesNonprofit = true;
			OrgShapeDetector.overrideShape = shape;

			Test.startTest();
			String wouldChoose = CoexistenceService.membershipDetectionWouldChoose();
			String applied = CoexistenceService.applyDetectedMembershipIfUnset();
			Test.stopTest();

			System.assertEquals(CoexistenceService.MEMBERSHIP_JUNCTION, wouldChoose, 'What detection would write.');
			System.assertEquals(CoexistenceService.MEMBERSHIP_JUNCTION, applied, 'And what it writes.');
		}
	}

	@IsTest
	static void anExplicitContactChoiceSurvivesDetection() {
		System.runAs(TestUsers.admin()) {
			// Maria's org has Person Accounts switched on but stores everyone as a contact, and
			// she chose the simple way of belonging on purpose. Detection never overrides that.
			SettingsService.saveValues(
				new Map<String, Object>{
					CoexistenceService.KEY_MEMBERSHIP_MODE => CoexistenceService.MEMBERSHIP_CONTACT
				}
			);
			OrgShapeDetector.OrgShape shape = new OrgShapeDetector.OrgShape();
			shape.hasPersonAccounts = true;
			OrgShapeDetector.overrideShape = shape;

			Test.startTest();
			String applied = CoexistenceService.applyDetectedMembershipIfUnset();
			Test.stopTest();

			System.assertEquals(
				CoexistenceService.MEMBERSHIP_CONTACT,
				applied,
				'Detection proposes the flexible way only where nobody has chosen.'
			);
			System.assertEquals(
				CoexistenceService.MEMBERSHIP_CONTACT,
				CoexistenceService.getMembershipMode(),
				'And the way of belonging Maria chose is left alone.'
			);
		}
	}

	@IsTest
	static void switchingToTheSimpleWayIsRefusedWhileMembershipRecordsExist() {
		System.runAs(TestUsers.admin()) {
			// In the flexible way, saving a person creates their household and the membership
			// record joining them to it. The simple way cannot see that record, so switching
			// would make the household read as empty.
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_JUNCTION);
			insert HouseholdTestDataFactory.newContact('Maria', 'Garcia');
			System.assertEquals(
				1,
				CoexistenceService.countPeopleWithMembershipRecords(),
				'Maria belongs to her household through a membership record.'
			);

			Test.startTest();
			String refusal = attemptMembershipMode(CoexistenceService.MEMBERSHIP_CONTACT);
			Test.stopTest();

			System.assertNotEquals(null, refusal, 'The switch is refused rather than saved.');
			System.assert(
				refusal.contains('1 people'),
				'The message says how many people would be affected: ' + refusal
			);
			System.assert(refusal.contains('migration'), 'And that a migration is what it would take: ' + refusal);
			System.assertEquals(
				CoexistenceService.MEMBERSHIP_JUNCTION,
				CoexistenceService.getMembershipMode(),
				'Nothing was written on the way to being refused.'
			);
		}
	}

	@IsTest
	static void switchingToTheFlexibleWayIsRefusedWhilePeopleAreLinkedStraightToAHousehold() {
		System.runAs(TestUsers.admin()) {
			// In the simple way, a person sits on their household account. Automatic creation
			// in the flexible way leaves such a person alone, so they would never get a
			// membership record and would belong to no household the flexible way can see.
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			Account household = HouseholdTestDataFactory.newHousehold('The Garcia Family');
			Database.insert(household, AccessLevel.SYSTEM_MODE);
			Contact maria = HouseholdTestDataFactory.newContact('Maria', 'Garcia');
			maria.AccountId = household.Id;
			insert as system maria;

			Test.startTest();
			String refusal = attemptMembershipMode(CoexistenceService.MEMBERSHIP_JUNCTION);
			Test.stopTest();

			System.assertNotEquals(null, refusal, 'The switch is refused rather than saved.');
			System.assert(
				refusal.contains('1 people'),
				'The message says how many people would be affected: ' + refusal
			);
			System.assertEquals(
				CoexistenceService.MEMBERSHIP_CONTACT,
				CoexistenceService.getMembershipMode(),
				'Nothing was written on the way to being refused.'
			);
		}
	}

	@IsTest
	static void theHealthCheckFixIsRefusedWithTheSameReason() {
		System.runAs(TestUsers.admin()) {
			// The Org Checkup button goes through applyJunctionMembership, which has to carry
			// the reason back as this class's own exception for the panel to show it.
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			Account household = HouseholdTestDataFactory.newHousehold('The Garcia Family');
			Database.insert(household, AccessLevel.SYSTEM_MODE);
			Contact maria = HouseholdTestDataFactory.newContact('Maria', 'Garcia');
			maria.AccountId = household.Id;
			insert as system maria;

			String refusal;
			try {
				CoexistenceService.applyJunctionMembership();
			} catch (CoexistenceService.CoexistenceException e) {
				refusal = e.getMessage();
			}

			System.assertNotEquals(null, refusal, 'The fix is refused rather than applied.');
			System.assert(refusal.contains('1 people'), 'With the count: ' + refusal);
		}
	}

	@IsTest
	static void anOrgWithNoHouseholdDataMaySwitchEitherWay() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			System.assertEquals(
				null,
				attemptMembershipMode(CoexistenceService.MEMBERSHIP_JUNCTION),
				'A fresh org may choose the flexible way.'
			);
			System.assertEquals(
				null,
				attemptMembershipMode(CoexistenceService.MEMBERSHIP_CONTACT),
				'And back to the simple way, because there is nobody to strand.'
			);
			Test.stopTest();

			System.assertEquals(
				CoexistenceService.MEMBERSHIP_CONTACT,
				CoexistenceService.getMembershipMode(),
				'The last choice is the one in force.'
			);
		}
	}

	/**
	 * Tries to save the given way of belonging the way the settings console does, and
	 * returns the reason it was refused, or null when it was saved.
	 */
	private static String attemptMembershipMode(String mode) {
		try {
			SettingsService.saveValues(new Map<String, Object>{ CoexistenceService.KEY_MEMBERSHIP_MODE => mode });
			return null;
		} catch (SettingsService.SettingsException refused) {
			return refused.getMessage();
		}
	}

	@IsTest
	static void junctionMembershipCanBeAppliedOnItsOwn() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			CoexistenceService.applyJunctionMembership();
			Test.stopTest();

			System.assertEquals(
				CoexistenceService.MEMBERSHIP_JUNCTION,
				CoexistenceService.getMembershipMode(),
				'The membership fix moves household membership to the junction.'
			);
		}
	}

	@IsTest
	static void aCountPastTheCapReadsMoreThanTheCap() {
		System.runAs(TestUsers.admin()) {
			System.assertEquals('0', CoexistenceService.shownCount(0));
			System.assertEquals(
				String.valueOf(CoexistenceService.COUNT_CAP),
				CoexistenceService.shownCount(CoexistenceService.COUNT_CAP),
				'At the cap the count is exact.'
			);
			System.assertEquals(
				String.format(
					System.Label.Core_HealthCheck_OrphansMoreThan,
					new List<Object>{ CoexistenceService.COUNT_CAP.format() }
				),
				CoexistenceService.shownCount(CoexistenceService.COUNT_CAP + 1),
				'The counts stop one past the cap, so a large org is refused, not failed.'
			);
		}
	}
}
