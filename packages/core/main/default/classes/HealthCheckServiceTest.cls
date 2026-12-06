/**
 * Tests for HealthCheckService, one per finding path.
 *
 * Org shape is forced through the detector's test override so that every path runs on every
 * org shape in the CI matrix, and the two access counts through the service's own override,
 * so that a finding is asserted against numbers the test chose rather than against whoever
 * happens to hold a permission set in the org the tests run in.
 */
@IsTest(testFor='ApexClass:HealthCheckService')
private class HealthCheckServiceTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	/** Stands an extension in for the module whose class has this name, beside the others. */
	private static void stub(String className, HealthCheckExtension extension) {
		ModuleExtensions.stubForTest(
			HealthCheckExtension.class,
			className.removeEnd('HealthCheckExtension'),
			extension,
			false
		);
	}

	@IsTest
	static void npspOrgReportsNpspDetectedAndRecommendsIt() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, false, false, false);

			Test.startTest();
			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();
			Test.stopTest();

			HealthCheckService.Finding orgShape = find(findings, 'org_shape');
			System.assertNotEquals(null, orgShape, 'The report always opens with the org shape.');
			System.assert(
				orgShape.getDetail().contains(System.Label.Core_HealthCheck_NpspDetected),
				'An org with NPSP installed is told, in those words, that NPSP was detected.'
			);
			System.assert(
				orgShape.getDetail().contains(System.Label.Core_CoexistenceMode_Npsp),
				'The org shape finding names the mode it recommends.'
			);
			System.assertEquals(
				CoexistenceService.MODE_NPSP,
				CoexistenceService.applyRecommendedIfUnset(),
				'NPSP detected means the mode defaults to NPSP coexistence.'
			);
		}
	}

	@IsTest
	static void personAccountsOrgReportsWhatItFound() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, true, true, true);

			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

			HealthCheckService.Finding orgShape = find(findings, 'org_shape');
			System.assert(
				orgShape.getDetail().contains(System.Label.Core_HealthCheck_PersonAccountsDetected),
				'Person Accounts are named in the org shape card.'
			);
			System.assert(
				orgShape.getDetail().contains(System.Label.Core_HealthCheck_IndustriesDetected),
				'Nonprofit Cloud objects are named in the org shape card.'
			);
			System.assert(
				orgShape.getDetail().contains(System.Label.Core_HealthCheck_SalesObjectsDetected),
				'Standard Sales and Service Cloud objects are named too.'
			);
		}
	}

	@IsTest
	static void freshOrgSaysNothingElseIsInstalled() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, false, false);

			HealthCheckService.Finding orgShape = find(HealthCheckRunner.run(), 'org_shape');

			System.assert(
				orgShape.getDetail().contains(System.Label.Core_HealthCheck_NothingDetected),
				'A fresh org is told it is a fresh org, not given an empty list.'
			);
		}
	}

	@IsTest
	static void modeUnsetIsAWarningWithAOneClickFix() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, true, false, false);

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'coexistence_mode_unset');

			System.assertNotEquals(null, finding, 'An unconfirmed mode is reported.');
			System.assertEquals(
				HealthCheckService.SEVERITY_WARNING,
				finding.getSeverity(),
				'Not confirming a mode is worth knowing about, not an error.'
			);
			System.assertEquals(
				HealthCheckService.FIX_APPLY_RECOMMENDED_MODE,
				finding.getFixTarget(),
				'The fix applies the recommendation.'
			);
		}
	}

	@IsTest
	static void modeThatDoesNotMatchTheOrgIsAWarning() {
		System.runAs(TestUsers.admin()) {
			CoexistenceService.setMode(CoexistenceService.MODE_STANDALONE);
			OrgShapeDetector.overrideShape = shape(true, false, false, false);

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'coexistence_mode_mismatch');

			System.assertNotEquals(null, finding, 'A mode that does not match the org is reported.');
			System.assertEquals(
				HealthCheckService.SEVERITY_WARNING,
				finding.getSeverity(),
				'A mismatch may be deliberate, so it is a warning.'
			);
		}
	}

	@IsTest
	static void modeThatMatchesTheOrgIsReportedAsFine() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, false, false, false);
			CoexistenceService.setMode(CoexistenceService.MODE_NPSP);

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'coexistence_mode_match');

			System.assertNotEquals(null, finding, 'Health Check says when something is right.');
			System.assertEquals(
				HealthCheckService.SEVERITY_INFO,
				finding.getSeverity(),
				'A matching mode is information.'
			);
		}
	}

	@IsTest
	static void contactMembershipWithPersonAccountsIsAnError() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, true, false, false);
			// Saved straight through the settings write: CoexistenceService would now propose
			// the junction alongside the mode in a Person Accounts org, which is the fix itself.
			SettingsService.saveValues(
				SettingsService.CORE_SETTINGS_OBJECT,
				new Map<String, Object>{ CoexistenceService.KEY_COEXISTENCE_MODE => CoexistenceService.MODE_STANDALONE }
			);

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'membership_mode_person_accounts');

			System.assertNotEquals(null, finding, 'This combination is always reported.');
			System.assertEquals(
				HealthCheckService.SEVERITY_ERROR,
				finding.getSeverity(),
				'Contact membership in a Person Accounts org is broken, not merely untidy.'
			);
			System.assertEquals(
				HealthCheckService.FIX_APPLY_JUNCTION_MEMBERSHIP,
				finding.getFixTarget(),
				'The fix switches household membership to the junction.'
			);
		}
	}

	@IsTest
	static void contactMembershipChosenOnPurposeIsNotAnErrorWhileEveryoneIsAContact() {
		System.runAs(TestUsers.admin()) {
			// Maria's org has Person Accounts on but stores everyone as a contact, and she chose
			// the simple way herself. That is a choice, not a fault, until people stored as
			// accounts appear. No test org in the CI matrix has any, so this is the quiet case.
			OrgShapeDetector.overrideShape = shape(false, true, false, false);
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);

			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

			System.assertEquals(
				null,
				find(findings, 'membership_mode_person_accounts'),
				'A way of belonging chosen on purpose is not reported as the default not fitting.'
			);
			System.assertEquals(
				null,
				find(findings, 'membership_mode_people_as_accounts'),
				'And with nobody stored as an account there is nothing to warn about.'
			);
		}
	}

	@IsTest
	static void membershipRecordsTheSimpleWayCannotSeeAreAnError() {
		System.runAs(TestUsers.admin()) {
			// Membership records exist, and the setting has been moved to the simple way by a
			// route the settings write does not guard, here a direct upsert. The households now
			// read as empty and nothing else says why.
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_JUNCTION);
			insert HouseholdTestDataFactory.newContact('Maria', 'Garcia');
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'membership_data_hidden');

			System.assertNotEquals(null, finding, 'Membership the mode cannot see is reported.');
			System.assertEquals(
				HealthCheckService.SEVERITY_ERROR,
				finding.getSeverity(),
				'People vanishing from their households is broken, not untidy.'
			);
			System.assertEquals(
				BarnHelp.text('Core', 'Core_HealthCheck_MembershipHiddenByContactDetailOne'),
				finding.getDetail(),
				'The finding says how many people are affected, in the singular for one.'
			);
			System.assertEquals(
				SettingSections.PEOPLE,
				finding.getFixTarget(),
				'The fix opens the People box, where the way of belonging lives.'
			);
		}
	}

	@IsTest
	static void peopleLinkedStraightToAHouseholdTheFlexibleWayCannotSeeAreAnError() {
		System.runAs(TestUsers.admin()) {
			// Linked straight to the household on the simple way, then the setting moved by a
			// route the settings write does not guard. Saving her that way under the flexible
			// way would join her to the household with a membership record.
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			Account household = HouseholdTestDataFactory.newHousehold('The Garcia Family');
			Database.insert(household, AccessLevel.SYSTEM_MODE);
			Contact maria = HouseholdTestDataFactory.newContact('Maria', 'Garcia');
			maria.AccountId = household.Id;
			insert as system maria;
			HouseholdTestDataFactory.junctionSettingsWithoutAutomaticHouseholds();

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'membership_data_hidden');

			System.assertNotEquals(null, finding, 'A person the mode cannot see is reported.');
			System.assertEquals(
				BarnHelp.text('Core', 'Core_HealthCheck_MembershipHiddenByJunctionDetailOne'),
				finding.getDetail(),
				'The finding says how many people are affected, in the singular for one.'
			);
		}
	}

	@IsTest
	static void membershipEveryoneCanSeeIsNotReported() {
		System.runAs(TestUsers.admin()) {
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_JUNCTION);
			insert HouseholdTestDataFactory.newContact('Maria', 'Garcia');

			System.assertEquals(
				null,
				find(HealthCheckRunner.run(), 'membership_data_hidden'),
				'Membership records in the flexible way are exactly what that way reads.'
			);
		}
	}

	@IsTest
	static void junctionMembershipWithPersonAccountsIsNotReported() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, true, false, false);
			CoexistenceService.setMode(CoexistenceService.MODE_NONPROFIT_CLOUD);

			System.assertEquals(
				null,
				find(HealthCheckRunner.run(), 'membership_mode_person_accounts'),
				'Once membership is on the junction there is nothing to report.'
			);
		}
	}

	/**
	 * The state the product closes, and the finding that makes it impossible to sit in it
	 * silently: membership on the junction, automatic creation off, so no new person gets a
	 * household and nothing else in the product says so.
	 */
	@IsTest
	static void junctionMembershipWithNoCreationPathIsAnError() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, true, false, false);
			HouseholdTestDataFactory.junctionSettingsWithoutAutomaticHouseholds();

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'household_creation_disabled');

			System.assertNotEquals(null, finding, 'The state is always reported.');
			System.assertEquals(
				HealthCheckService.SEVERITY_ERROR,
				finding.getSeverity(),
				'Nobody is getting a household, which is broken rather than untidy.'
			);
			System.assertEquals(
				HealthCheckService.CATEGORY_SETTINGS,
				finding.getCategory(),
				'It is a settings finding: the setting is what has to change.'
			);
			System.assertEquals(
				HealthCheckService.FIX_ENABLE_AUTOMATIC_HOUSEHOLDS,
				finding.getFixTarget(),
				'And the fix turns automatic household creation on.'
			);
		}
	}

	@IsTest
	static void junctionMembershipWithAutomaticHouseholdsIsNotReported() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, true, false, false);
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_JUNCTION);

			System.assertEquals(
				null,
				find(HealthCheckRunner.run(), 'household_creation_disabled'),
				'Every new person is getting a household, so there is nothing to report.'
			);
		}
	}

	/**
	 * Contact mode is left alone by this check on purpose: the person still has a household
	 * field anyone can fill in, and turning creation off there is an ordinary preference.
	 */
	@IsTest
	static void contactMembershipWithAutomaticHouseholdsOffIsNotReported() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, false, false);
			HouseholdTestDataFactory.settings(HouseholdTestDataFactory.MODE_CONTACT);
			TestDataFactory.putSetting('Auto_Create_Households__c', false);

			System.assertEquals(
				null,
				find(HealthCheckRunner.run(), 'household_creation_disabled'),
				'This check is about the mode with no household field to fall back on.'
			);
		}
	}

	@IsTest
	static void giftSyncIsNotSuggestedOutsideTheNonprofitEdition() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, true, false);
			HealthCheckOrgShapeChecks.giftSyncInstalledOverride = false;
			SettingsService.saveValues(
				SettingsService.CORE_SETTINGS_OBJECT,
				new Map<String, Object>{ 'Suite__c' => ModuleDetectionService.SUITE_STANDARD }
			);

			System.assertEquals(
				null,
				find(HealthCheckRunner.run(), 'gift_sync_absent'),
				'The gift syncs come with BarnCRM Nonprofit, so the Standard Edition is not told.'
			);
		}
	}

	@IsTest
	static void industriesObjectsWithoutBarnCrmNonprofitAreReported() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, true, false);
			HealthCheckOrgShapeChecks.giftSyncInstalledOverride = false;
			SettingsService.saveValues(
				SettingsService.CORE_SETTINGS_OBJECT,
				new Map<String, Object>{ 'Suite__c' => ModuleDetectionService.SUITE_NONPROFIT }
			);

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'gift_sync_absent');

			System.assertNotEquals(null, finding, 'The gift syncs are worth mentioning once.');
			System.assertEquals(
				HealthCheckService.SEVERITY_INFO,
				finding.getSeverity(),
				'Nothing is broken, so this is information.'
			);
			System.assertEquals(
				System.Label.Core_HealthCheck_GiftSyncMissingTitle,
				finding.getTitle(),
				'The title names the sync and the package it comes with.'
			);
			System.assert(
				finding.getDetail().contains('BarnCRM Nonprofit'),
				'The detail says to install BarnCRM Nonprofit: ' + finding.getDetail()
			);
			System.assertEquals(
				null,
				finding.getFixTarget(),
				'There is nothing to click: BarnCRM Nonprofit is a separate install.'
			);
		}
	}

	@IsTest
	static void industriesObjectsWithBarnCrmNonprofitInstalledAreNotReported() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, true, false);
			HealthCheckOrgShapeChecks.giftSyncInstalledOverride = true;

			System.assertEquals(
				null,
				find(HealthCheckRunner.run(), 'gift_sync_absent'),
				'With BarnCRM Nonprofit installed there is nothing to suggest.'
			);
		}
	}

	/**
	 * The real lookup, not the seam: a class that ships is found, namespace first or bare, and
	 * one that does not is absent. Core's own accessible class stands in for BarnCRM Nonprofit's
	 * marker, which these tests cannot rely on: Core resolves the name, so in an org that
	 * installed the packages it sees only classes marked `@NamespaceAccessible`, as the marker is.
	 */
	@IsTest
	static void giftSyncDetectionFindsAClassThatShipsAndNotOneThatDoesNot() {
		System.runAs(TestUsers.admin()) {
			System.assert(HealthCheckOrgShapeChecks.classExists('NamespaceUtil'), 'A class that ships is found.');
			System.assert(
				!HealthCheckOrgShapeChecks.classExists('NoSuchGiftSyncMarker'),
				'A name nothing ships is absent.'
			);
		}
	}

	@IsTest
	static void multiCurrencyIsAWarning() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.OrgShape orgShape = shape(false, false, false, false);
			orgShape.put('isMultiCurrency', true);
			OrgShapeDetector.overrideShape = orgShape;

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'multi_currency');

			System.assertNotEquals(null, finding, 'Multi-currency is detected and reported.');
			System.assertEquals(
				HealthCheckService.SEVERITY_WARNING,
				finding.getSeverity(),
				'Multi-currency is unsupported in v1 but does not break anything.'
			);
			System.assertEquals(
				HealthCheckService.CATEGORY_LICENSES,
				finding.getCategory(),
				'Currency belongs with the license findings.'
			);
		}
	}

	@IsTest
	static void anOrgWithNobodyInTheAdminRoleIsAnError() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = shape(false, false, false, false);
				HealthCheckRunner.accessCountsOverride = new FixedAccessCounts(0, 0);

				HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'no_admin');

				System.assertNotEquals(null, finding, 'An org where nobody can administer BarnCRM is told so.');
				System.assertEquals(
					HealthCheckService.SEVERITY_ERROR,
					finding.getSeverity(),
					'Nobody able to administer the app is an error.'
				);
				System.assertEquals(
					HealthCheckService.SECTION_ACCESS,
					finding.getFixTarget(),
					'The fix opens the Access page.'
				);
			}

		}
	}

	@IsTest
	static void anOrgThatIsSetUpProperlyIsToldNothingAboutAccess() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = shape(false, false, false, false);
				HealthCheckRunner.accessCountsOverride = new FixedAccessCounts(1, 0);

				List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

				System.assertEquals(
					null,
					find(findings, 'no_admin'),
					'One administrator is enough: there is nothing to say about it.'
				);
				System.assertEquals(
					null,
					find(findings, 'users_without_access'),
					'Everyone can see the app, so nobody is reported as locked out.'
				);
			}

		}
	}

	@IsTest
	static void anAdministratorAssignedDirectlyStillCounts() {
		System.runAs(TestUsers.admin()) {
			List<PermissionSet> packaged = [
				SELECT Id
				FROM PermissionSet
				WHERE Name = :HealthCheckService.PERMISSION_SET_ADMIN
				LIMIT 1
			];
			System.assert(
				!packaged.isEmpty(),
				'The BarnCRM Admin permission set is not in this org. It ships with the access ' +
				'feature, which has to merge before this test means anything.'
			);

			User maria = HealthCheckTestHelper.mariaWithManageSettings();
			System.assertEquals(
				1,
				[
					SELECT COUNT()
					FROM PermissionSetAssignment
					WHERE AssigneeId = :maria.Id AND PermissionSetId = :packaged[0].Id
				],
				'Maria holds the admin permission set directly rather than through a group.'
			);

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = shape(false, false, false, false);

				System.assertEquals(
					null,
					find(HealthCheckRunner.run(), 'no_admin'),
					'Someone given the admin permission set by hand is still an administrator.'
				);
			}

		}
	}

	@IsTest
	static void usersWithNoRoleAreCounted() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = shape(false, false, false, false);
				HealthCheckRunner.accessCountsOverride = new FixedAccessCounts(1, 3);

				HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'users_without_access');

				System.assertNotEquals(
					null,
					finding,
					'Active people holding no packaged role are counted and reported.'
				);
				System.assertEquals(
					HealthCheckService.SEVERITY_WARNING,
					finding.getSeverity(),
					'People who cannot see the app is a warning, not an error.'
				);
				System.assert(
					finding.getDetail().contains('3'),
					'The finding reports the number of people that were counted: ' + finding.getDetail()
				);
			}

		}
	}

	@IsTest
	static void someoneWhoCannotSeeTheAnswerIsNotGivenAWrongOne() {
		System.runAs(TestUsers.admin()) {
			User priya = HealthCheckTestHelper.priyaWithoutManageSettings();

			System.runAs(priya) {
				OrgShapeDetector.overrideShape = shape(false, false, false, false);
				List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

				System.assertEquals(
					null,
					find(findings, 'no_admin'),
					'Priya sees her own assignments and nothing else, so the count would be wrong.'
				);
				System.assertEquals(
					null,
					find(findings, 'users_without_access'),
					'The same is true of counting who cannot see the app.'
				);
				System.assertEquals(
					null,
					find(findings, 'error_log_new'),
					'And of counting errors she may not be allowed to read.'
				);

				HealthCheckService.Finding gate = find(findings, 'access_checks_need_admin');
				System.assertNotEquals(
					null,
					gate,
					'She is told why the access checks are missing rather than left guessing.'
				);
				System.assertEquals(
					HealthCheckService.SEVERITY_INFO,
					gate.getSeverity(),
					'Not being an administrator is information, not a fault.'
				);
				System.assertNotEquals(
					null,
					find(findings, 'org_shape'),
					'Everything that does not depend on seeing other people still runs.'
				);
			}

		}
	}

	@IsTest
	static void pausedAutomationIsReportedWhileItLasts() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, false, false);
			// The pause is not an editable setting with a shipped Setting Definition row: Maria sets
			// it from the Automation panel, and the settings service rightly refuses a key no row
			// names. The factory writes the same field the way the product does.
			Datetime pausedUntil = TestDataFactory.pausedSettings(2);
			// A pause set from the page has its resume scheduled with it.
			AutomationResumeJob.scheduleAt(pausedUntil);

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'automation_paused');

			System.assertNotEquals(null, finding, 'A pause is always visible while it is on.');
			System.assertEquals(
				HealthCheckService.SEVERITY_INFO,
				finding.getSeverity(),
				'Pausing is a normal thing to do during a load.'
			);
			System.assertEquals(
				null,
				find(HealthCheckRunner.run(), 'automation_running'),
				'Automation cannot be both paused and running.'
			);
		}
	}

	@IsTest
	static void aPauseNothingWillEndIsAWarning() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, false, false);
			// Written straight to the setting with no resume job, as an older pause would be.
			TestDataFactory.pausedSettings(2);

			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();
			HealthCheckService.Finding finding = find(findings, 'automation_paused_no_resume');

			Assert.isNotNull(finding, 'A pause with no automatic resume is reported.');
			Assert.areEqual(
				HealthCheckService.SEVERITY_WARNING,
				finding.getSeverity(),
				'Nothing will record its end, so it is a warning.'
			);
			Assert.areEqual(
				HealthCheckService.SECTION_AUTOMATION,
				finding.getFixTarget(),
				'The fix is the Automation page, where Resume is.'
			);
			Assert.isNull(find(findings, 'automation_paused'), 'One finding about the pause, not two.');
		}
	}

	@IsTest
	static void aPauseEndingBeyondTheLongestOfferedIsAWarningEvenWithAJob() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, false, false);
			TestDataFactory.pausedSettings(AutomationControl.LONGEST_PAUSE_HOURS + 24);
			AutomationResumeJob.scheduleAt(System.now().addHours(1));

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'automation_paused_no_resume');

			Assert.isNotNull(finding, 'No page pause ends this late, so the job is not its end.');
			Assert.areEqual(HealthCheckService.SEVERITY_WARNING, finding.getSeverity(), 'A warning.');
		}
	}

	@IsTest
	static void aScheduledDigestThatStoppedRunningIsAWarning() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, false, false);
			TestDataFactory.defaultSettings();
			TestDataFactory.putSetting(
				'Error_Digest_Last_Run__c',
				System.now().addDays(-HealthCheckSettingsChecks.DIGEST_STALE_DAYS - 1)
			);
			ErrorDigestScheduler.start();

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'error_digest_stale');

			Assert.isNotNull(finding, 'Scheduled, but silent for three days.');
			Assert.areEqual(HealthCheckService.SEVERITY_WARNING, finding.getSeverity(), 'A warning.');
			Assert.areEqual(SettingSections.ERROR_LOG, finding.getFixTarget(), 'Fixed where it is scheduled.');
		}
	}

	@IsTest
	static void aDigestThatRanTodayOrIsNotScheduledIsNotReported() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, false, false);
			TestDataFactory.defaultSettings();
			TestDataFactory.putSetting(
				'Error_Digest_Last_Run__c',
				System.now().addDays(-HealthCheckSettingsChecks.DIGEST_STALE_DAYS - 1)
			);

			Assert.isNull(
				find(HealthCheckRunner.run(), 'error_digest_stale'),
				'Not scheduled: an old last run means somebody stopped it.'
			);

			TestDataFactory.putSetting('Error_Digest_Last_Run__c', System.now().addHours(-3));
			ErrorDigestScheduler.start();
			Assert.isNull(find(HealthCheckRunner.run(), 'error_digest_stale'), 'Scheduled and ran this morning.');
		}
	}

	@IsTest
	static void automationThatIsRunningIsSaidSo() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, false, false);

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'automation_running');

			System.assertNotEquals(
				null,
				finding,
				'Maria is told automation is running, so silence never has to be interpreted.'
			);
			System.assertEquals(
				HealthCheckService.SEVERITY_INFO,
				finding.getSeverity(),
				'Working normally is information.'
			);
		}
	}

	@IsTest
	static void expiredPauseIsNotReported() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, false, false);
			TestDataFactory.pausedSettings(-1);

			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

			System.assertEquals(null, find(findings, 'automation_paused'), 'A pause that has expired is not news.');
			System.assertNotEquals(
				null,
				find(findings, 'automation_running'),
				'Once the pause expires, automation is running again.'
			);
		}
	}

	@IsTest
	static void unreadErrorsAreCounted() {
		System.runAs(TestUsers.admin()) {
			insert new Error_Log__c(
				Timestamp__c = System.now(),
				Context__c = 'Health Check test',
				Message__c = 'Something went wrong and here is what to do about it.',
				Severity__c = 'Error',
				Status__c = 'New'
			);
			// Counting the Error Log needs read on the object and on Status, which is what the
			// packaged BarnCRM Admin permission set gives Maria, and mariaWithManageSettings
			// now assigns it because every audited settings save needs it too. Without that
			// access the selector keeps its promise and says nothing, which is what this test
			// used to be measuring.
			User maria = HealthCheckTestHelper.mariaWithManageSettings();

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = shape(false, false, false, false);

				HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'error_log_new');

				System.assertNotEquals(null, finding, 'A new error is surfaced where Maria will see it.');
				System.assertEquals(
					HealthCheckService.SEVERITY_WARNING,
					finding.getSeverity(),
					'Unread errors are a warning.'
				);
				System.assert(finding.getTitle().contains('1'), 'The title says how many there are.');
			}

		}
	}

	/**
	 * A flooded Error Log is counted only up to the cap, so the count cannot spend the
	 * transaction's query rows, and the finding says "N or more" instead of a number it did
	 * not read.
	 */
	@IsTest
	static void aFloodedErrorLogIsCountedOnlyToTheCap() {
		System.runAs(TestUsers.admin()) {
			List<Error_Log__c> flood = new List<Error_Log__c>();
			for (Integer i = 0; i < 200; i++) {
				flood.add(
					new Error_Log__c(
						Timestamp__c = System.now(),
						Context__c = 'Health Check test',
						Message__c = 'Entry ' + i,
						Severity__c = 'Error',
						Status__c = 'New'
					)
				);
			}
			insert flood;
			HealthCheckSettingsChecks.errorLogCap = 150;
			User maria = HealthCheckTestHelper.mariaWithManageSettings();

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = shape(false, false, false, false);
				Integer rowsBefore = Limits.getQueryRows();
				HealthCheckService.Finding finding = new HealthCheckSettingsChecks.ErrorLogCheck().run();
				Integer rowsSpent = Limits.getQueryRows() - rowsBefore;

				System.assertNotEquals(null, finding, 'The flood is still a finding.');
				String counted = String.format(
					System.Label.Core_HealthCheck_CountOrMore,
					new List<Object>{ (150).format() }
				);
				System.assert(
					finding.getTitle().contains(counted),
					'The title says "150 or more", not a number it did not count: ' + finding.getTitle()
				);
				System.assert(finding.getDetail().contains(counted), 'So does the detail.');
				System.assert(
					rowsSpent <= 151,
					'The count read at most the cap plus one rows, not all 200: ' + rowsSpent
				);
			}

		}
	}

	@IsTest
	static void noUnreadErrorsMeansNoFinding() {
		System.runAs(TestUsers.admin()) {
			User maria = HealthCheckTestHelper.mariaWithManageSettings();

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = shape(false, false, false, false);

				System.assertEquals(
					null,
					find(HealthCheckRunner.run(), 'error_log_new'),
					'An empty Error Log produces no finding at all.'
				);
			}

		}
	}

	@IsTest
	static void aFloodedErrorLogIsCountedUpToTheCap() {
		System.runAs(TestUsers.admin()) {
			List<Error_Log__c> errors = new List<Error_Log__c>();
			for (Integer i = 0; i < 3; i++) {
				errors.add(
					new Error_Log__c(
						Timestamp__c = System.now(),
						Context__c = 'Health Check test',
						Message__c = 'Something went wrong.',
						Severity__c = 'Error',
						Status__c = 'New'
					)
				);
			}
			insert errors;
			HealthCheckSettingsChecks.errorLogCap = 2;
			User maria = HealthCheckTestHelper.mariaWithManageSettings();

			System.runAs(maria) {
				OrgShapeDetector.overrideShape = shape(false, false, false, false);

				HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'error_log_new');

				System.assertNotEquals(null, finding, 'Past the cap there is still a finding.');
				String counted = String.format(
					System.Label.Core_HealthCheck_CountOrMore,
					new List<Object>{ (2).format() }
				);
				System.assert(
					finding.getTitle().contains(counted),
					'Past the cap the full run says "2 or more": ' + finding.getTitle()
				);
			}

		}
	}

	@IsTest
	static void anOrganizationRecordTypeTheAdminCannotUseIsAWarning() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, false, false);
			AccountKinds.usableOverride = true;
			System.assertEquals(
				null,
				find(HealthCheckRunner.run(), 'organization_record_type_unavailable'),
				'Nothing to say while the admin can use the record type.'
			);

			AccountKinds.usableOverride = false;
			// A second full run in fresh limits: with every module installed, two runs in one
			// transaction pass the run's own budget and the second stops before this check.
			Test.startTest();
			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();
			Test.stopTest();
			HealthCheckService.Finding finding = find(findings, 'organization_record_type_unavailable');
			System.assertNotEquals(
				null,
				finding,
				'An upgraded org keeps Organization but loses the access BarnCRM ' +
					'permission sets gave, so the admin is told. Findings: ' +
					String.join(keysOf(findings), ', ')
			);
			System.assert(
				finding.getDetail().contains(AccountKinds.organizationRecordTypeLabel()),
				'The finding names the record type. Detail was: ' + finding.getDetail()
			);
			System.assertEquals(
				HealthCheckService.SEVERITY_WARNING,
				finding.getSeverity(),
				'A warning: organizations cannot be created until it is fixed.'
			);
		}
	}

	@IsTest
	static void aCustomFiscalYearIsReportedWithTheStartMonth() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, false, false);
			FiscalYearSelector.customFiscalYearsOverride = true;
			FiscalYearSelector.setTestStartMonth(7);

			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'custom_fiscal_year');

			System.assertNotEquals(
				null,
				finding,
				'Reports follow custom fiscal year periods while BarnCRM totals run ' +
				'in whole years, so an org with a custom year is told the two can disagree.'
			);
			System.assert(
				finding.getDetail().contains(FiscalYearSelector.monthName(7)),
				'The finding names the month the totals start from. Detail was: ' + finding.getDetail()
			);
			System.assertEquals(
				HealthCheckService.SEVERITY_INFO,
				finding.getSeverity(),
				'Information: an org may keep its custom year on purpose.'
			);
			System.assertEquals(null, finding.getFixTarget(), 'Only Setup can change it, so there is no fix button.');
		}
	}

	@IsTest
	static void aStandardFiscalYearRaisesNoFiscalYearFinding() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(false, false, false, false);
			FiscalYearSelector.customFiscalYearsOverride = false;
			FiscalYearSelector.setTestStartMonth(7);

			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

			System.assertEquals(
				null,
				find(findings, 'custom_fiscal_year'),
				'A standard fiscal year is the one BarnCRM uses, so there is nothing to say.'
			);
			System.assertEquals(
				null,
				find(findings, 'fiscal_year_mismatch'),
				'BarnCRM keeps no fiscal year of its own, so there is no second ' +
				'fiscal year to disagree with Setup.'
			);
		}
	}

	/** Near a limit, the rest is reported as not checked instead of failing. */
	@IsTest
	static void nearTheLimitsTheRestIsLeftForAnotherRun() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, false, false, false);
			HealthCheckService.queryBudget = -1;
			stub('AddressVerificationHealthCheckExtension', new FakeExtension(new List<HealthCheckService.Finding>()));

			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

			Assert.areEqual(1, findings.size(), 'Only the not checked finding: ' + findings);
			HealthCheckService.Finding skipped = find(findings, 'not_checked');
			Assert.isNotNull(skipped, 'The skipped checks are reported');
			Assert.isTrue(
				skipped.getDetail().contains(BarnHelp.text('Core', 'Core_HealthCheck_Step_OrgShape')),
				'And named as an administrator reads them: ' + skipped.getDetail()
			);
			Assert.isFalse(
				skipped.getDetail().contains('org_shape') || skipped.getDetail().contains('household_ownership_skew'),
				'Never by internal key: ' + skipped.getDetail()
			);
			Assert.isTrue(
				skipped.getDetail().contains('Address Verification'),
				'A module extension by its module name: ' + skipped.getDetail()
			);
			Assert.isFalse(skipped.getDetail().contains('_extension'), 'Not by its key: ' + skipped.getDetail());
			Assert.areEqual(HealthCheckService.SEVERITY_WARNING, skipped.getSeverity());
		}
	}

	/** Run Remaining Checks (N-07): only the checks the first run left. */
	@IsTest
	static void theRemainingChecksRunAloneAndJoinTheStoredResult() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, false, false, false);
			stub(
				'AddressVerificationHealthCheckExtension',
				new FakeExtension(
					new List<HealthCheckService.Finding>{
						new HealthCheckService.Finding(
							'fake_extension_finding',
							'From A Module',
							'Detail.',
							HealthCheckService.SEVERITY_INFO,
							HealthCheckService.CATEGORY_SETTINGS
						)
					}
				)
			);
			HealthCheckService.queryBudget = -1;
			HealthCheckService.Report first = HealthCheckRunner.buildReport();
			Assert.isFalse(first.getSkippedChecks().isEmpty(), 'The first run left checks');
			Assert.isTrue(first.getSkippedChecks().contains('org_shape'), 'By key, for the button');
			HealthCheckLastRun.Summary stored = HealthCheckLastRun.read();
			Assert.areEqual(1, stored.warnings, 'Stored with its Not Checked warning');

			HealthCheckService.queryBudget = 80;
			HealthCheckService.Report remaining = HealthCheckRunner.buildRemainingReport(first.getSkippedChecks());

			Assert.isTrue(remaining.getSkippedChecks().isEmpty(), 'Nothing left this time');
			Assert.isNull(find(remaining.getFindings(), 'not_checked'), 'No Not Checked warning');
			Assert.isNotNull(
				find(remaining.getFindings(), 'fake_extension_finding'),
				'A module check that was left runs too: ' + remaining.getFindings()
			);
			HealthCheckLastRun.Summary merged = HealthCheckLastRun.read();
			Integer warnings = 0;
			for (HealthCheckService.Finding finding : remaining.getFindings()) {
				if (finding.getSeverity() == HealthCheckService.SEVERITY_WARNING) {
					warnings++;
				}
			}
			Assert.areEqual(
				warnings,
				merged.warnings,
				'The earlier Not Checked warning gives way to what the checks found'
			);
		}
	}

	@IsTest
	static void onlyTheNamedChecksRun() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, false, false, false);
			stub(
				'AddressVerificationHealthCheckExtension',
				new FakeExtension(
					new List<HealthCheckService.Finding>{
						new HealthCheckService.Finding(
							'fake_extension_finding',
							'From A Module',
							'Detail.',
							HealthCheckService.SEVERITY_INFO,
							HealthCheckService.CATEGORY_SETTINGS
						)
					}
				)
			);

			HealthCheckService.Report none = HealthCheckRunner.buildRemainingReport(
				new List<String>{ 'no_such_check' }
			);
			HealthCheckService.Report empty = HealthCheckRunner.buildRemainingReport(new List<String>());

			Assert.isTrue(none.getFindings().isEmpty(), 'An unknown key runs nothing: ' + none.getFindings());
			Assert.isTrue(empty.getFindings().isEmpty(), 'No keys, nothing to run');
		}
	}

	@IsTest
	static void oneFailingCheckDoesNotHideTheOthers() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, false, false, false);
			HealthCheckRunner.faultInjection = new BrokenCheck();

			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

			HealthCheckService.Finding failed = find(findings, 'check_failed_injected');
			System.assertNotEquals(null, failed, 'The check that failed says so, by name.');
			System.assertEquals(
				HealthCheckService.SEVERITY_WARNING,
				failed.getSeverity(),
				'One check failing is a warning about the report, not an error about the org.'
			);
			System.assertNotEquals(null, find(findings, 'org_shape'), 'The other eight answers are still there.');
			System.assertNotEquals(
				null,
				find(findings, 'coexistence_mode_unset'),
				'Including the ones that come after the failure.'
			);
		}
	}

	@IsTest
	static void anErrorLoggerThatIsItselfBrokenDoesNotTakeTheReportDown() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, false, false, false);
			HealthCheckRunner.faultInjection = new BrokenCheck();
			HealthCheckService.loggerFault = new BrokenCheckException('The Error Log is unwritable.');

			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

			System.assertNotEquals(
				null,
				find(findings, 'check_failed_injected'),
				'The failure is still reported even when it could not be written down.'
			);
			System.assertNotEquals(
				null,
				find(findings, 'org_shape'),
				'And the rest of the report survives a logger that cannot log.'
			);
		}
	}

	/**
	 * A dependent package's findings: Core resolves
	 * its extension through `ModuleExtensions` and folds its list in, isolated exactly like a check
	 * that throws. Core has no Giving package to install a real one, so the extension itself
	 * is the test double here, the same way `ImportEntityProcessors` tests stand in for a row
	 * processor.
	 */
	@IsTest
	static void reportIncludesFindingsFromAnInstalledExtension() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, false, false, false);
			stub(
				'GivingHealthCheckExtension',
				new FakeExtension(
					new List<HealthCheckService.Finding>{
						new HealthCheckService.Finding(
							'unposted_gifts_closed_period',
							'Title',
							'Detail',
							HealthCheckService.SEVERITY_WARNING,
							HealthCheckService.CATEGORY_SETTINGS
						)
					}
				)
			);

			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

			System.assertNotEquals(
				null,
				find(findings, 'unposted_gifts_closed_period'),
				'A finding the installed extension returns is folded into the one report.'
			);
			System.assertNotEquals(
				null,
				find(findings, 'org_shape'),
				'Core keeps reporting its own findings alongside the extension.'
			);
		}
	}

	@IsTest
	static void noExtensionInstalledAddsNothingAndFailsNothing() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, false, false, false);
			ModuleExtensions.stubForTest(HealthCheckExtension.class, 'None', null, true);

			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

			System.assertEquals(
				null,
				find(findings, 'check_failed_giving_extension'),
				'An org with no extension installed is an ordinary org shape, not a failure.'
			);
			System.assertNotEquals(null, find(findings, 'org_shape'), 'The rest of the report runs.');
		}
	}

	@IsTest
	static void anExtensionThatThrowsDoesNotTakeTheReportDown() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, false, false, false);
			stub('GivingHealthCheckExtension', new BrokenExtension());

			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

			HealthCheckService.Finding failed = find(findings, 'check_failed_giving_extension');
			System.assertNotEquals(null, failed, 'A broken extension says so, by name.');
			System.assertEquals(
				HealthCheckService.SEVERITY_WARNING,
				failed.getSeverity(),
				'The extension failing is a warning about the report, not an error about the org.'
			);
			System.assertNotEquals(
				null,
				find(findings, 'org_shape'),
				'The rest of the report survives an extension that throws.'
			);
		}
	}

	@IsTest
	static void oneExtensionThatThrowsDoesNotHideAnother() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, false, false, false);
			stub(
				'GivingHealthCheckExtension',
				new FakeExtension(
					new List<HealthCheckService.Finding>{
						new HealthCheckService.Finding(
							'unposted_gifts_closed_period',
							'Title',
							'Detail',
							HealthCheckService.SEVERITY_WARNING,
							HealthCheckService.CATEGORY_SETTINGS
						)
					}
				)
			);
			stub('VolunteersHealthCheckExtension', new BrokenExtension());

			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();

			System.assertNotEquals(
				null,
				find(findings, 'unposted_gifts_closed_period'),
				'Giving\'s finding is reported.'
			);
			System.assertNotEquals(
				null,
				find(findings, 'check_failed_volunteers_extension'),
				'Volunteers\' failure is reported by its own name.'
			);
		}
	}

	private class FakeExtension implements HealthCheckExtension {
		private List<HealthCheckService.Finding> toReturn;
		FakeExtension(List<HealthCheckService.Finding> toReturn) {
			this.toReturn = toReturn;
		}
		public List<HealthCheckService.Finding> findings() {
			return toReturn;
		}
	}

	private class BrokenExtension implements HealthCheckExtension {
		public List<HealthCheckService.Finding> findings() {
			throw new BrokenCheckException('Giving could not be asked.');
		}
	}

	private class BrokenCheckException extends Exception {
	}

	private class BrokenCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			throw new BrokenCheckException('This check is broken on purpose.');
		}
	}

	@IsTest
	static void everyFindingCarriesACategoryAndASeverity() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, true, true, true);

			for (HealthCheckService.Finding finding : HealthCheckRunner.run()) {
				System.assertNotEquals(null, finding.getKey(), 'Every finding has a key.');
				System.assertNotEquals(null, finding.getTitle(), 'Every finding has a title.');
				System.assertNotEquals(null, finding.getDetail(), 'Every finding explains itself.');
				System.assert(
					finding.getSeverity() == HealthCheckService.SEVERITY_INFO ||
						finding.getSeverity() == HealthCheckService.SEVERITY_WARNING ||
						finding.getSeverity() == HealthCheckService.SEVERITY_ERROR,
					'Severity is one of the three the component knows how to draw.'
				);
				System.assert(
					finding.getCategory() == HealthCheckService.CATEGORY_ORG_SHAPE ||
						finding.getCategory() == HealthCheckService.CATEGORY_LICENSES ||
						finding.getCategory() == HealthCheckService.CATEGORY_ACCESS ||
						finding.getCategory() == HealthCheckService.CATEGORY_SETTINGS,
					'Category is one of the four the component groups by.'
				);
			}
		}
	}

	@IsTest
	static void reportCarriesTheModesAndThePermission() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.overrideShape = shape(true, false, false, false);

			Test.startTest();
			HealthCheckService.Report report = HealthCheckRunner.buildReport();
			Test.stopTest();

			System.assertNotEquals(null, report.getFindings(), 'The report carries the findings.');
			System.assertEquals(
				CoexistenceService.MODE_NPSP,
				report.getRecommendedMode(),
				'The report says what is recommended.'
			);
			System.assertEquals(
				System.Label.Core_CoexistenceMode_Npsp,
				report.getRecommendedModeLabel(),
				'The recommendation is labelled for a person to read.'
			);
			System.assertEquals(
				true,
				report.getModeNeedsAttention(),
				'An unconfirmed mode needs attention, which is what shows the button.'
			);
			System.assertNotEquals(
				null,
				report.getOrgShapeSummary(),
				'The card summary is on the report, not rebuilt by the component.'
			);
		}
	}

	@IsTest
	static void modeLabelFallsBackWhenNothingIsSet() {
		System.runAs(TestUsers.admin()) {
			System.assertEquals(
				System.Label.Core_CoexistenceMode_Unset,
				HealthCheckService.modeLabel(null),
				'An unset mode reads as unset, never as blank.'
			);
			System.assertEquals(
				System.Label.Core_CoexistenceMode_Standalone,
				HealthCheckService.modeLabel(CoexistenceService.MODE_STANDALONE),
				'Standalone has a name a person recognizes.'
			);
			System.assertEquals(
				System.Label.Core_CoexistenceMode_NonprofitCloud,
				HealthCheckService.modeLabel(CoexistenceService.MODE_NONPROFIT_CLOUD),
				'Nonprofit Cloud coexistence has a name a person recognizes.'
			);
		}
	}

	@IsTest
	static void summaryOfANullShapeIsStillReadable() {
		System.runAs(TestUsers.admin()) {
			System.assertEquals(
				System.Label.Core_HealthCheck_NothingDetected,
				HealthCheckRunner.detectedSummary(null),
				'A shape that could not be read still produces a sentence.'
			);
		}
	}

	/**
	 * Access counts the test chose. The real counts are questions about every user and
	 * permission set in the org, so a finding asserted against them is really an assertion
	 * about the org the tests happen to run in. These are the numbers the test asked for.
	 */
	private class FixedAccessCounts implements HealthCheckRunner.AccessCounts {
		private final Integer admins;
		private final Integer without;

		private FixedAccessCounts(Integer admins, Integer without) {
			this.admins = admins;
			this.without = without;
		}

		public Integer administrators() {
			return admins;
		}

		public Integer usersWithoutAccess() {
			return without;
		}
	}

	private static OrgShapeDetector.OrgShape shape(
		Boolean hasNpsp,
		Boolean hasPersonAccounts,
		Boolean hasIndustriesNonprofit,
		Boolean hasSalesCloudObjects
	) {
		OrgShapeDetector.OrgShape orgShape = new OrgShapeDetector.OrgShape();
		orgShape.put('hasNpsp', hasNpsp);
		orgShape.put('hasPersonAccounts', hasPersonAccounts);
		orgShape.put('hasIndustriesNonprofit', hasIndustriesNonprofit);
		orgShape.put('hasSalesCloudObjects', hasSalesCloudObjects);
		return orgShape;
	}

	private static HealthCheckService.Finding find(List<HealthCheckService.Finding> findings, String key) {
		for (HealthCheckService.Finding finding : findings) {
			if (key.equals(finding.getKey())) {
				return finding;
			}
		}
		return null;
	}

	/** The findings' keys, for a failure message. */
	private static List<String> keysOf(List<HealthCheckService.Finding> findings) {
		List<String> keys = new List<String>();
		for (HealthCheckService.Finding finding : findings) {
			keys.add(finding.getKey());
		}
		return keys;
	}

	// ---------------------------------------------------------- native household findings

	/**
	 * Informational: an org with native Nonprofit Cloud households is told how many, and
	 * that BarnCRM leaves them alone.
	 */
	@IsTest
	static void anOrgWithNativeHouseholdsReportsHowManyInformationally() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.OrgShape orgShape = shape(false, false, false, false);
			orgShape.put('hasNativeHouseholdGroups', true);
			orgShape.put('nativeHouseholdGroupCount', 3);
			OrgShapeDetector.overrideShape = orgShape;
			HouseholdSelector.nativeHouseholdCollisionCountOverride = 0;

			Test.startTest();
			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();
			Test.stopTest();

			HealthCheckService.Finding finding = find(findings, 'native_households');
			System.assertNotEquals(null, finding, 'The native households finding is reported');
			System.assertEquals(
				HealthCheckService.SEVERITY_INFO,
				finding.getSeverity(),
				'A native household is not a problem, it is mutual exclusion working'
			);
			System.assert(finding.getDetail().contains('3'), 'The finding names how many were found');
		}
	}

	/**
	 * An org OrgShapeDetector reports as having no native households at all gets no finding.
	 */
	@IsTest
	static void anOrgWithNoNativeHouseholdsReportsNothing() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.OrgShape orgShape = shape(false, false, false, false);
			orgShape.put('hasNativeHouseholdGroups', false);
			orgShape.put('nativeHouseholdGroupCount', 0);
			OrgShapeDetector.overrideShape = orgShape;
			HouseholdSelector.nativeHouseholdCollisionCountOverride = 0;

			Test.startTest();
			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();
			Test.stopTest();

			System.assertEquals(
				null,
				find(findings, 'native_households'),
				'Nothing is reported about native households when there are none'
			);
		}
	}

	/**
	 * Warning: an Account that is a BarnCRM household and a native Nonprofit Cloud
	 * household at once, the collision mutual exclusion exists to prevent.
	 */
	@IsTest
	static void anAccountCarryingBothHouseholdModelsIsReportedAsAWarning() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.OrgShape orgShape = shape(false, false, false, false);
			orgShape.put('hasNativeHouseholdGroups', true);
			orgShape.put('nativeHouseholdGroupCount', 1);
			OrgShapeDetector.overrideShape = orgShape;
			HouseholdSelector.nativeHouseholdCollisionCountOverride = 1;

			Test.startTest();
			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();
			Test.stopTest();

			HealthCheckService.Finding finding = find(findings, 'native_household_collision');
			System.assertNotEquals(null, finding, 'The collision finding is reported');
			System.assertEquals(
				HealthCheckService.SEVERITY_WARNING,
				finding.getSeverity(),
				'A collision is a problem, an administrator should look at'
			);
			System.assert(finding.getDetail().contains('1'), 'The finding names how many Accounts collide');
		}
	}

	/**
	 * No collision, no warning, even in an org that does have native households.
	 */
	@IsTest
	static void noCollisionMeansNoWarning() {
		System.runAs(TestUsers.admin()) {
			OrgShapeDetector.OrgShape orgShape = shape(false, false, false, false);
			orgShape.put('hasNativeHouseholdGroups', true);
			orgShape.put('nativeHouseholdGroupCount', 2);
			OrgShapeDetector.overrideShape = orgShape;
			HouseholdSelector.nativeHouseholdCollisionCountOverride = 0;

			Test.startTest();
			List<HealthCheckService.Finding> findings = HealthCheckRunner.run();
			Test.stopTest();

			System.assertEquals(
				null,
				find(findings, 'native_household_collision'),
				'No warning is raised when nothing collides'
			);
		}
	}

	/** A count past the cap reads "More than" the cap, not a number nobody counted. */
	@IsTest
	static void aCountPastTheCapSaysMoreThan() {
		System.runAs(TestUsers.admin()) {
			Integer cap = OrgShapeSelector.NATIVE_COUNT_CAP;
			String moreThan = String.format(
				System.Label.Core_HealthCheck_OrphansMoreThan,
				new List<Object>{ cap.format() }
			);
			Assert.areEqual(moreThan, HealthCheckOrgShapeChecks.cappedCount(cap + 1), 'Past');
			Assert.areEqual(String.valueOf(cap), HealthCheckOrgShapeChecks.cappedCount(cap), 'At');
			Assert.areEqual('3', HealthCheckOrgShapeChecks.cappedCount(3), 'Under');

			OrgShapeDetector.OrgShape orgShape = shape(false, false, false, false);
			orgShape.put('hasNativeHouseholdGroups', true);
			orgShape.put('nativeHouseholdGroupCount', cap + 1);
			OrgShapeDetector.overrideShape = orgShape;
			HouseholdSelector.nativeHouseholdCollisionCountOverride = 0;

			Test.startTest();
			HealthCheckService.Finding finding = find(HealthCheckRunner.run(), 'native_households');
			Test.stopTest();

			Assert.isTrue(
				finding.getDetail().contains(moreThan),
				'The native households finding says more than the cap: ' + finding.getDetail()
			);
		}
	}
}
