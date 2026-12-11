/**
 * Money from other modules recorded as gifts: a paid report writes one Received gift (told twice,
 * still one), a refund reverses it, a removed report deletes it, a source's setting off writes
 * nothing new, a report with no donor is logged, and the benefit never exceeds what was paid.
 */
@IsTest(testFor='ApexClass:IncomeGifts')
private class IncomeGiftsTest {
	@TestSetup
	static void makeData() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			GivingTestDataFactory.ensureDefaultFund();
		}
	}

	private static User admin() {
		return TestUsers.adminWith('Fundraising_Admin');
	}

	private static Contact donor() {
		Contact person = TestDataFactory.person(new Contact(FirstName = 'Dana', LastName = 'Zzincome'));
		insert as user person;
		return person;
	}

	private static Map<String, Object> report(String source, String status, Id contactId, Decimal amount) {
		return new Map<String, Object>{
			'source' => source,
			'key' => 'pay-1',
			'status' => status,
			'amount' => amount,
			'amountRefunded' => 0,
			'giftDate' => Date.newInstance(2026, 3, 2),
			'contactId' => contactId,
			'paymentMethod' => 'Card',
			'paymentReference' => 'pay-1'
		};
	}

	private static Object tell(List<Map<String, Object>> reports) {
		return new IncomeGifts().call('record', new Map<String, Object>{ 'gifts' => (List<Object>) reports });
	}

	private static List<Gift__c> gifts() {
		return [
			SELECT Id, Amount__c, Status__c, Gift_Date__c, Type__c, Benefit_Value__c, Donor_Contact__c, External_Id__c
			FROM Gift__c
			WHERE External_Id__c LIKE '%:pay-1'
			WITH USER_MODE
		];
	}

	@IsTest
	static void aPaidReportWritesOneReceivedGiftEvenWhenToldTwice() {
		System.runAs(admin()) {
			Id donorId = donor().Id;
			Map<String, Object> paid = report(IncomeGifts.MEMBERSHIPS, IncomeGifts.PAID, donorId, 50);

			Object first = tell(new List<Map<String, Object>>{ paid });
			tell(new List<Map<String, Object>>{ paid });

			List<Gift__c> written = gifts();
			Assert.areEqual(1, written.size(), 'One gift for one payment');
			Assert.areEqual('Received', written[0].Status__c);
			Assert.areEqual(50, written[0].Amount__c);
			Assert.areEqual(Date.newInstance(2026, 3, 2), written[0].Gift_Date__c);
			Assert.areEqual(donorId, written[0].Donor_Contact__c);
			Assert.areEqual('memberships:pay-1', written[0].External_Id__c);
			Assert.areEqual(written[0].Id, ((Map<String, Id>) first).get('pay-1'), 'Answers the gift by key');
		}
	}

	@IsTest
	static void aRefundReversesTheGiftAndRemovedDeletesIt() {
		System.runAs(admin()) {
			Id donorId = donor().Id;
			tell(new List<Map<String, Object>>{ report(IncomeGifts.EVENTS, IncomeGifts.PAID, donorId, 80) });
			tell(new List<Map<String, Object>>{ report(IncomeGifts.EVENTS, IncomeGifts.REFUNDED, donorId, 80) });
			Assert.areEqual('Refunded', gifts()[0].Status__c, 'The staff Refund ran');

			Map<String, Object> grant = report(IncomeGifts.GRANTS, IncomeGifts.PAID, donorId, 500);
			grant.put('key', 'pay-2');
			tell(new List<Map<String, Object>>{ grant });
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Gift__c WHERE External_Id__c = 'grants:pay-2' WITH USER_MODE],
				'Written'
			);
			grant.put('status', IncomeGifts.REMOVED);
			tell(new List<Map<String, Object>>{ grant });
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Gift__c WHERE External_Id__c = 'grants:pay-2' WITH USER_MODE],
				'Money that did not come in has no gift'
			);
		}
	}

	@IsTest
	static void aSourceTurnedOffWritesNoNewGiftAndAReportWithNoDonorIsLogged() {
		System.runAs(admin()) {
			ModuleSettings.setForTest('Giving_Record_Dues_As_Gifts', false);
			Assert.isFalse(IncomeGifts.isOn(IncomeGifts.MEMBERSHIPS), 'Dues kept out of giving');
			Assert.isTrue(IncomeGifts.isOn(IncomeGifts.EVENTS), 'Each source has its own setting');
			tell(new List<Map<String, Object>>{ report(IncomeGifts.MEMBERSHIPS, IncomeGifts.PAID, donor().Id, 50) });
			Assert.areEqual(0, gifts().size(), 'Nothing written while the setting is off');

			tell(new List<Map<String, Object>>{ report(IncomeGifts.EVENTS, IncomeGifts.PAID, null, 50) });
			Assert.areEqual(0, gifts().size(), 'No donor, no gift');
			// The Error Log is written through a platform event: delivered before it is counted.
			Test.getEventBus().deliver();
			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Error_Log__c WHERE Context__c = 'IncomeGifts' WITH SYSTEM_MODE],
				'The missing donor is logged'
			);
		}
	}

	@IsTest
	static void twentyEventPaymentsRecordedAndRefundedInOneCallStayWithinTheLimits() {
		System.runAs(admin()) {
			List<Contact> donors = new List<Contact>();
			for (Integer i = 0; i < 20; i++) {
				donors.add(TestDataFactory.person(new Contact(FirstName = 'Bulk' + i, LastName = 'Zzincome')));
			}
			insert as user donors;
			List<Map<String, Object>> reports = new List<Map<String, Object>>();
			for (Integer i = 0; i < 20; i++) {
				Map<String, Object> paid = report(IncomeGifts.EVENTS, IncomeGifts.PAID, donors[i].Id, 40);
				paid.put('key', 'bulk-' + i);
				// The whole payment has gone back: written, then reversed, in the same call.
				paid.put('amountRefunded', 40);
				reports.add(paid);
			}

			Test.startTest();
			Integer queries = Limits.getQueries();
			Integer statements = Limits.getDmlStatements();
			Object answered = tell(reports);
			queries = Limits.getQueries() - queries;
			statements = Limits.getDmlStatements() - statements;
			Test.stopTest();

			Assert.areEqual(20, ((Map<String, Id>) answered).size(), 'Every payment is answered with its gift');
			Assert.areEqual(
				20,
				[
					SELECT COUNT()
					FROM Gift__c
					WHERE External_Id__c LIKE 'events:bulk-%' AND Status__c = 'Refunded'
					WITH USER_MODE
				],
				'Every gift is fully refunded'
			);
			Assert.areEqual(
				20,
				[
					SELECT COUNT()
					FROM Gift__c
					WHERE Original_Gift__r.External_Id__c LIKE 'events:bulk-%' AND Amount__c = -40
					WITH USER_MODE
				],
				'Each gift has its reversal'
			);
			Assert.isTrue(queries < 60, 'Queries stay well under ' + Limits.getLimitQueries() + ', used ' + queries);
			Assert.isTrue(
				statements < 40,
				'DML statements stay well under ' + Limits.getLimitDmlStatements() + ', used ' + statements
			);
		}
	}

	@IsTest
	static void theBenefitIsNeverMoreThanWhatWasPaidAndUnknownSourcesAreIgnored() {
		System.runAs(admin()) {
			Id donorId = donor().Id;
			Map<String, Object> paid = report(IncomeGifts.EVENTS, IncomeGifts.PAID, donorId, 60);
			paid.put('benefitValue', 75.00);
			Map<String, Object> unknown = report('Raffles', IncomeGifts.PAID, donorId, 10);
			unknown.put('key', 'pay-9');

			tell(new List<Map<String, Object>>{ paid, unknown });

			List<Gift__c> written = gifts();
			Assert.areEqual(1, written.size(), 'Only a known source is recorded');
			Assert.areEqual(60, written[0].Benefit_Value__c, 'Capped at the amount paid');
			Assert.isNull(new IncomeGifts().call('other', null), 'Only record is answered');
		}
	}
}
