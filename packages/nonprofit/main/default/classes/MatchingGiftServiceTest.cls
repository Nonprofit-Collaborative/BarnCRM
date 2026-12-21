/**
 * Linking an employer's gift to the employee's gift that earned it, through the
 * Matched Gift field on the gift, which is the only way in.
 */
@IsTest(testFor='ApexClass:MatchingGiftService')
private class MatchingGiftServiceTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Fundraising_Admin');
	}

	@IsTest
	static void linksBothSidesAndCreditsTheEmployee() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);

			Test.startTest();
			match(data.employeeGift.Id, data.employerGift.Id);
			Test.stopTest();

			Map<Id, Gift__c> saved = new Map<Id, Gift__c>(
				[
					SELECT Id, Matched_Gift__c
					FROM Gift__c
					WHERE Id IN (:data.employeeGift.Id, :data.employerGift.Id)
				]
			);
			System.assertEquals(
				data.employerGift.Id,
				saved.get(data.employeeGift.Id).Matched_Gift__c,
				'The employee gift names the match'
			);
			System.assertEquals(
				data.employeeGift.Id,
				saved.get(data.employerGift.Id).Matched_Gift__c,
				'And the employer gift names the gift it matched'
			);

			List<Soft_Credit__c> credits = RecognitionTestData.creditsFor(data.employerGift.Id);
			System.assertEquals(1, credits.size(), 'The employee is recognized on the company gift');
			System.assertEquals(data.ana.Id, credits[0].Contact__c, 'Ana is the credited person');
			System.assertEquals(SoftCreditService.ROLE_MATCHED_DONOR, credits[0].Role__c, 'The role says why');
			System.assertEquals(500, credits[0].Amount__c, 'The credit is the match, whole');
		}
	}

	@IsTest
	static void linksFromTheGiftRecordItself() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);

			Test.startTest();
			data.employerGift.Matched_Gift__c = data.employeeGift.Id;
			update data.employerGift;
			Test.stopTest();

			Gift__c employeeGift = [
				SELECT Matched_Gift__c
				FROM Gift__c
				WHERE Id = :data.employeeGift.Id
			];
			System.assertEquals(
				data.employerGift.Id,
				employeeGift.Matched_Gift__c,
				'BarnCRM fills in the other side of the link'
			);
			System.assertEquals(
				1,
				RecognitionTestData.creditsFor(data.employerGift.Id).size(),
				'And credits the employee'
			);
		}
	}

	@IsTest
	static void refusesAMatchThatIsNotFromAnOrganization() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);
			Contact other = RecognitionTestData.person('Tom', 'Alvarez', null);
			Gift__c otherPersonGift = RecognitionTestData.gift(other.Id, null, 100);

			Test.startTest();
			Database.SaveResult result = tryMatch(data.employeeGift.Id, otherPersonGift.Id);
			Test.stopTest();

			assertRefused(
				result,
				BarnHelp.text('Giving', 'Giving_MatchingGift_EmployerMustBeOrganization'),
				'A match is money a company paid'
			);
		}
	}

	@IsTest
	static void refusesAnEmployeeGiftFromAnotherOrganization() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);
			Account other = RecognitionTestData.organization('Another Company');
			Gift__c otherOrgGift = RecognitionTestData.gift(null, other.Id, 100);

			Test.startTest();
			Database.SaveResult result = tryMatch(otherOrgGift.Id, data.employerGift.Id);
			Test.stopTest();

			assertRefused(
				result,
				BarnHelp.text('Giving', 'Giving_MatchingGift_EmployeeMustBePerson'),
				'The gift being matched comes from a person'
			);
		}
	}

	@IsTest
	static void refusesAMismatchedEmployer() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);
			Account elsewhere = RecognitionTestData.organization('Somewhere Else');
			Gift__c elsewhereGift = RecognitionTestData.gift(null, elsewhere.Id, 500);

			Test.startTest();
			Database.SaveResult result = tryMatch(data.employeeGift.Id, elsewhereGift.Id);
			Test.stopTest();

			assertRefused(
				result,
				BarnHelp.text('Giving', 'Giving_MatchingGift_EmployerMismatch'),
				'The employer on the person and the company that paid must agree'
			);
		}
	}

	@IsTest
	static void linksWhenNoEmployerIsRecorded() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(false);

			Test.startTest();
			match(data.employeeGift.Id, data.employerGift.Id);
			Test.stopTest();

			Gift__c saved = [SELECT Matched_Gift__c FROM Gift__c WHERE Id = :data.employeeGift.Id];
			System.assertEquals(data.employerGift.Id, saved.Matched_Gift__c, 'A blank employer is not an objection');
		}
	}

	@IsTest
	static void refusesAGiftMatchingItself() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);

			Test.startTest();
			Database.SaveResult result = tryMatch(data.employerGift.Id, data.employerGift.Id);
			Test.stopTest();

			// The platform refuses a lookup to the record itself before any trigger runs, in its
			// own words, so only the refusal is checked.
			Assert.isFalse(result.isSuccess(), 'A gift does not match itself');
		}
	}

	@IsTest
	static void refusesAGiftAlreadyLinkedElsewhere() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);
			match(data.employeeGift.Id, data.employerGift.Id);
			Gift__c secondEmployerGift = RecognitionTestData.gift(null, data.riverbend.Id, 500);

			Test.startTest();
			// A second employer gift pointed at an employee gift that already has its match.
			// (Editing the employee gift's own Matched Gift re-links it: a correction staff make.)
			Database.SaveResult result = tryMatch(secondEmployerGift.Id, data.employeeGift.Id);
			Test.stopTest();

			assertRefused(
				result,
				BarnHelp.text('Giving', 'Giving_MatchingGift_AlreadyLinked'),
				'One gift matches one gift'
			);
		}
	}

	@IsTest
	static void unlinkClearsBothSidesAndTheCredit() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);
			match(data.employeeGift.Id, data.employerGift.Id);

			Test.startTest();
			match(data.employerGift.Id, null);
			Test.stopTest();

			for (Gift__c gift : [
				SELECT Matched_Gift__c
				FROM Gift__c
				WHERE Id IN (:data.employeeGift.Id, :data.employerGift.Id)
			]) {
				System.assertEquals(null, gift.Matched_Gift__c, 'Neither gift names the other now');
			}
			System.assertEquals(
				0,
				RecognitionTestData.creditsFor(data.employerGift.Id).size(),
				'The credit the link created goes with it'
			);
		}
	}

	@IsTest
	static void linkingTwiceCreditsOnce() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);

			Test.startTest();
			match(data.employeeGift.Id, data.employerGift.Id);
			match(data.employeeGift.Id, data.employerGift.Id);
			Test.stopTest();

			System.assertEquals(
				1,
				RecognitionTestData.creditsFor(data.employerGift.Id).size(),
				'The same link recognizes the same person once'
			);
		}
	}

	@IsTest
	static void refusesAMatchOnARefundedGift() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);
			data.employeeGift.Status__c = SoftCreditService.STATUS_REFUNDED;
			update data.employeeGift;

			Test.startTest();
			Database.SaveResult result = tryMatch(data.employeeGift.Id, data.employerGift.Id);
			Test.stopTest();

			assertRefused(
				result,
				BarnHelp.text('Giving', 'Giving_MatchingGift_GiftNotReceived'),
				'A refunded gift is not half of a matching pair'
			);
			Gift__c employerGift = [
				SELECT Matched_Gift__c
				FROM Gift__c
				WHERE Id = :data.employerGift.Id
			];
			System.assertEquals(null, employerGift.Matched_Gift__c, 'And no link was written');
		}
	}

	@IsTest
	static void refusesAMatchOnAWrittenOffEmployerGift() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);
			data.employerGift.Status__c = SoftCreditService.STATUS_WRITTEN_OFF;
			update data.employerGift;

			Test.startTest();
			data.employerGift.Matched_Gift__c = data.employeeGift.Id;
			Database.SaveResult result = Database.update(data.employerGift, false);
			Test.stopTest();

			System.assertEquals(false, result.isSuccess(), 'The link is refused on the record itself');
			System.assertEquals(
				0,
				RecognitionTestData.creditsFor(data.employerGift.Id).size(),
				'And no matched donor credit was created'
			);
		}
	}

	@IsTest
	static void createsOneCreditWhenBothSidesOfThePairAreSavedTogether() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);

			Test.startTest();
			data.employerGift.Matched_Gift__c = data.employeeGift.Id;
			update data.employerGift;
			Test.stopTest();

			List<Soft_Credit__c> credits = RecognitionTestData.creditsFor(data.employerGift.Id);
			System.assertEquals(
				1,
				credits.size(),
				'Writing the other side of the link re-enters the handler, and must not credit twice'
			);
		}
	}

	@IsTest
	static void linksTwoHundredPairsInOneUpdate() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			RecognitionTestData.setAutomaticHouseholdCredits(false);
			GivingTestDataFactory.ensureDefaultFund();
			Account garcias = RecognitionTestData.household('The Garcia Family');
			Account riverbend = RecognitionTestData.organization('Riverbend Manufacturing');
			List<Contact> people = new List<Contact>();
			for (Integer index = 0; index < 200; index++) {
				people.add(
					TestDataFactory.person(
						new Contact(
							FirstName = 'Giver',
							LastName = 'Number ' + index,
							AccountId = garcias.Id,
							Employer__c = riverbend.Id
						)
					)
				);
			}
			insert people;
			List<Gift__c> employeeGifts = new List<Gift__c>();
			List<Gift__c> employerGifts = new List<Gift__c>();
			for (Contact person : people) {
				employeeGifts.add(RecognitionTestData.newGift(person.Id, null, 100));
				employerGifts.add(RecognitionTestData.newGift(null, riverbend.Id, 100));
			}
			insert employeeGifts;
			insert employerGifts;
			for (Integer index = 0; index < 200; index++) {
				employerGifts[index].Matched_Gift__c = employeeGifts[index].Id;
			}

			Test.startTest();
			update employerGifts;
			Test.stopTest();

			System.assertEquals(
				200,
				[
					SELECT COUNT()
					FROM Soft_Credit__c
					WHERE Role__c = :SoftCreditService.ROLE_MATCHED_DONOR
				],
				'One matched donor credit per pair, from one query rather than two hundred'
			);
		}
	}

	/** The matched donor credit is the whole match, so it follows an edited employer gift amount. */
	@IsTest
	static void anEditedMatchAmountMovesTheCredit() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);
			match(data.employeeGift.Id, data.employerGift.Id);

			Test.startTest();
			update new Gift__c(Id = data.employerGift.Id, Amount__c = 750);
			Test.stopTest();

			List<Soft_Credit__c> credits = RecognitionTestData.creditsFor(data.employerGift.Id);
			System.assertEquals(1, credits.size(), 'Still one credit');
			System.assertEquals(750, credits[0].Amount__c, 'The credit is the new amount of the match');
			System.assertEquals(100, credits[0].Percent__c, 'And still the whole of it');
		}
	}

	/** An undeleted employee gift gets its link and the employee's credit back, once. */
	@IsTest
	static void undeletingAMatchedGiftRestoresTheLinkAndTheCredit() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);
			match(data.employeeGift.Id, data.employerGift.Id);
			delete new Gift__c(Id = data.employeeGift.Id);
			System.assertEquals(
				0,
				RecognitionTestData.creditsFor(data.employerGift.Id).size(),
				'The delete took the credit away'
			);

			Test.startTest();
			undelete new Gift__c(Id = data.employeeGift.Id);
			Test.stopTest();

			System.assertEquals(
				data.employeeGift.Id,
				[SELECT Matched_Gift__c FROM Gift__c WHERE Id = :data.employerGift.Id].Matched_Gift__c,
				'The employer gift names the match again'
			);
			List<Soft_Credit__c> credits = RecognitionTestData.creditsFor(data.employerGift.Id);
			System.assertEquals(1, credits.size(), 'The employee is recognized once');
			System.assertEquals(data.ana.Id, credits[0].Contact__c, 'Ana is the credited person');
			System.assertEquals(500, credits[0].Amount__c, 'For the whole match');
		}
	}

	/** An undeleted employer gift carries its credit again, and only one. */
	@IsTest
	static void undeletingTheEmployerGiftCreditsTheEmployeeOnce() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);
			match(data.employeeGift.Id, data.employerGift.Id);
			delete new Gift__c(Id = data.employerGift.Id);

			Test.startTest();
			undelete new Gift__c(Id = data.employerGift.Id);
			Test.stopTest();

			System.assertEquals(
				1,
				RecognitionTestData.creditsFor(data.employerGift.Id).size(),
				'One matched donor credit, whatever the undelete restored itself'
			);
			System.assertEquals(
				data.employerGift.Id,
				[SELECT Matched_Gift__c FROM Gift__c WHERE Id = :data.employeeGift.Id].Matched_Gift__c,
				'The employee gift names the match again'
			);
		}
	}

	/**
	 * A partner that was linked to another gift while this one was deleted keeps that link and
	 * its credit. The undeleted gift's link is cleared rather than the undelete being refused.
	 */
	@IsTest
	static void undeletingAGiftWhosePartnerMovedOnClearsItsLinkOnly() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Setup data = setUp(true);
			match(data.employeeGift.Id, data.employerGift.Id);
			delete new Gift__c(Id = data.employeeGift.Id);
			Gift__c laterGift = RecognitionTestData.gift(data.ana.Id, null, 300);
			match(data.employerGift.Id, laterGift.Id);

			Test.startTest();
			undelete new Gift__c(Id = data.employeeGift.Id);
			Test.stopTest();

			System.assertEquals(
				null,
				[SELECT Matched_Gift__c FROM Gift__c WHERE Id = :data.employeeGift.Id].Matched_Gift__c,
				'The undeleted gift no longer claims a match'
			);
			System.assertEquals(
				laterGift.Id,
				[SELECT Matched_Gift__c FROM Gift__c WHERE Id = :data.employerGift.Id].Matched_Gift__c,
				'The employer gift keeps the link it has now'
			);
			System.assertEquals(
				1,
				RecognitionTestData.creditsFor(data.employerGift.Id).size(),
				'And the credit that link earned'
			);
		}
	}

	/**
	 * Sets Matched Gift on one gift, as the record page does. The trigger writes the other side
	 * and the credit. A null partner clears the link.
	 */
	private static void match(Id giftId, Id partnerId) {
		update new Gift__c(Id = giftId, Matched_Gift__c = partnerId);
	}

	private static Database.SaveResult tryMatch(Id giftId, Id partnerId) {
		return Database.update(new Gift__c(Id = giftId, Matched_Gift__c = partnerId), false);
	}

	private static void assertRefused(Database.SaveResult result, String message, String reason) {
		System.assertEquals(false, result.isSuccess(), reason);
		System.assertEquals(message, result.getErrors()[0].getMessage(), reason);
	}

	private class Setup {
		Contact ana;
		Account riverbend;
		Gift__c employeeGift;
		Gift__c employerGift;
	}

	private static Setup setUp(Boolean recordEmployer) {
		RecognitionTestData.setAutomaticHouseholdCredits(false);
		Setup data = new Setup();
		Account garcias = RecognitionTestData.household('The Garcia Family');
		data.riverbend = RecognitionTestData.organization('Riverbend Manufacturing');
		data.ana = RecognitionTestData.person('Ana', 'Garcia', garcias.Id);
		if (recordEmployer) {
			data.ana.Employer__c = data.riverbend.Id;
			update data.ana;
		}
		data.employeeGift = RecognitionTestData.gift(data.ana.Id, null, 500);
		data.employerGift = RecognitionTestData.gift(null, data.riverbend.Id, 500);
		return data;
	}
}
