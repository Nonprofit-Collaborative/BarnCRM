/**
 * Ana awards a scholarship, makes the letter, schedules two payments, holds the first until
 * enrollment is proven, marks it paid, exports it and starts next year's renewal. Staff cannot decide or mark paid.
 */
@IsTest(testFor='ApexClass:ScholarshipAwards, ApexClass:AwardPaymentRulesHandler, ApexTrigger:AwardPaymentTrigger')
private class ScholarshipAwardsTest {
	@TestSetup
	static void setup() {
		TestUsers.adminWith(ScholarshipsTestData.ADMIN_SET);
	}

	@IsTest
	static void anAwardGoesFromDecisionToPaidAndExported() {
		System.runAs(ScholarshipsTestData.admin()) {
			Award_Cycle__c cycle = ScholarshipsTestData.cycle(null, null);
			Contact lee = ScholarshipsTestData.person('Lee');
			Award_Application__c application = ScholarshipsTestData.application(cycle.Id, lee.Id, 'In Review');

			Test.startTest();
			Id awardId = ScholarshipAwards.decide(application.Id, true, 1000);
			Id letter = ScholarshipAwards.makeLetter(awardId);
			ScholarshipAwards.respond(awardId, true);
			Integer scheduled = ScholarshipAwards.buildSchedule(awardId, 3, Date.today(), 6);
			Test.stopTest();

			Assert.areEqual(
				'Awarded',
				[SELECT Status__c FROM Award_Application__c WHERE Id = :application.Id].Status__c,
				'Awarded'
			);
			Assert.areEqual(
				1,
				[
					SELECT COUNT()
					FROM ContentDocumentLink
					WHERE LinkedEntityId = :awardId AND ContentDocumentId = :letter
				],
				'Letter filed on the award'
			);
			Award__c award = [
				SELECT Status__c, Accepted_Date__c, Scheduled_Amount__c, Letter_Sent_Date__c
				FROM Award__c
				WHERE Id = :awardId
			];
			Assert.areEqual('Active', award.Status__c, 'Accepted, then active once scheduled');
			Assert.areEqual(Date.today(), award.Letter_Sent_Date__c, 'Letter dated');
			Assert.areEqual(3, scheduled, 'Three payments');
			Assert.areEqual(1000, award.Scheduled_Amount__c, 'The remainder lands on the last payment');
			Assert.areEqual(
				5000 - 1000,
				[SELECT Remaining_Budget__c FROM Award_Cycle__c WHERE Id = :cycle.Id].Remaining_Budget__c,
				'Budget left'
			);

			List<Disbursement__c> payments = [
				SELECT Id, Amount__c
				FROM Disbursement__c
				WHERE Award__c = :awardId
				ORDER BY Scheduled_Date__c
			];
			Assert.areEqual(333.34, payments[2].Amount__c, 'Last takes the cents');
			Award_Requirement__c condition = new Award_Requirement__c(
				Award__c = awardId,
				Name = 'Proof of enrollment',
				Type__c = 'Condition',
				Disbursement__c = payments[0].Id
			);
			insert condition;
			Assert.isTrue(ScholarshipAwards.payments(awardId)[0].held, 'Held back');
			Assert.isFalse(ScholarshipAwards.payments(awardId)[1].held, 'Others not');
			try {
				ScholarshipAwards.markPaid(payments[0].Id, null, 'Check', '1001');
				Assert.fail('Held back');
			} catch (DmlException expected) {
				Assert.isTrue(expected.getDmlMessage(0).length() > 0, 'Refused by the rule');
			}
			ScholarshipAwards.setRequirement(condition.Id, 'Met');
			ScholarshipAwards.markPaid(payments[0].Id, null, 'Check', '1001');
			Assert.areEqual(333.33, [SELECT Paid_Amount__c FROM Award__c WHERE Id = :awardId].Paid_Amount__c, 'Paid');

			List<ScholarshipAwards.Payment> exported = ScholarshipAwards.export(
				Date.today().addDays(-1),
				Date.today().addDays(1)
			);
			Assert.areEqual(1, exported.size(), 'Only the payment in range');
			Assert.areEqual('Lee', exported[0].recipient, 'With its recipient');
			Assert.areEqual(
				Date.today(),
				[SELECT Exported_Date__c FROM Disbursement__c WHERE Id = :payments[0].Id].Exported_Date__c,
				'Stamped'
			);
		}
	}

	@IsTest
	static void aConditionNamingNoPaymentHoldsThemAllAndDeclineDeclines() {
		System.runAs(ScholarshipsTestData.admin()) {
			Award_Cycle__c cycle = ScholarshipsTestData.cycle(null, null);
			Award_Application__c declined = ScholarshipsTestData.application(cycle.Id, null, 'In Review');
			Assert.isNull(ScholarshipAwards.decide(declined.Id, false, null), 'No award');
			Assert.areEqual(
				'Declined',
				[SELECT Status__c FROM Award_Application__c WHERE Id = :declined.Id].Status__c,
				'Declined'
			);
			Award__c award = ScholarshipsTestData.award(cycle.Id, null, null, 500);
			insert new Award_Requirement__c(Award__c = award.Id, Name = 'Signed agreement', Type__c = 'Condition');
			List<Disbursement__c> rows = new List<Disbursement__c>();
			for (Integer i = 0; i < 200; i++) {
				rows.add(new Disbursement__c(Award__c = award.Id, Amount__c = 1, Status__c = 'Paid'));
			}
			Test.startTest();
			List<Database.SaveResult> results = Database.insert(rows, false);
			Test.stopTest();
			for (Database.SaveResult result : results) {
				Assert.isFalse(result.isSuccess(), 'Every payment held back, in bulk');
			}
		}
	}

	private static String refusalOf(Id applicationId, Boolean award) {
		try {
			ScholarshipAwards.decide(applicationId, award, 100);
		} catch (Scholarships.ScholarshipException refused) {
			return refused.getMessage();
		}
		return null;
	}

	@IsTest
	static void anApplicationIsDecidedOnceAndOnlyWhileUndecided() {
		System.runAs(ScholarshipsTestData.admin()) {
			Award_Cycle__c cycle = ScholarshipsTestData.cycle(null, null);
			Award_Application__c twice = ScholarshipsTestData.application(cycle.Id, null, 'In Review');
			Award_Application__c withdrawn = ScholarshipsTestData.application(cycle.Id, null, 'Withdrawn');
			Award_Application__c declined = ScholarshipsTestData.application(cycle.Id, null, 'Declined');
			String already = BarnHelp.text('Scholarships', 'Scholarships_Decide_AlreadyDecided');

			Test.startTest();
			Assert.isNull(refusalOf(twice.Id, true), 'The first award goes through');
			Assert.areEqual(already, refusalOf(twice.Id, true), 'A second award is refused');
			Assert.areEqual(already, refusalOf(twice.Id, false), 'And so is declining it afterwards');
			Assert.areEqual(already, refusalOf(withdrawn.Id, true), 'A withdrawn application is not awarded');
			Assert.areEqual(already, refusalOf(declined.Id, true), 'A declined one is not awarded');
			Test.stopTest();

			Assert.areEqual(1, [SELECT COUNT() FROM Award__c WHERE Application__c = :twice.Id], 'One award');
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Award__c WHERE Cycle__c = :cycle.Id AND Application__c != :twice.Id],
				'No other'
			);
		}
	}

	@IsTest
	static void aScheduleOfZeroPaymentsAndAnExportPastTheCapAreRefused() {
		System.runAs(ScholarshipsTestData.admin()) {
			Award_Cycle__c cycle = ScholarshipsTestData.cycle(null, null);
			Award__c award = ScholarshipsTestData.award(cycle.Id, null, null, 0.05);
			String invalid = BarnHelp.text('Scholarships', 'Scholarships_Schedule_Invalid');
			try {
				ScholarshipAwards.buildSchedule(award.Id, 10, Date.today(), 1);
				Assert.fail('Nine payments of nothing');
			} catch (Scholarships.ScholarshipException expected) {
				Assert.areEqual(invalid, expected.getMessage(), 'Refused as an invalid schedule');
			}
			Assert.areEqual(5, ScholarshipAwards.buildSchedule(award.Id, 5, Date.today(), 1), 'A cent each is fine');

			ScholarshipAwards.maxRows = 4;
			try {
				ScholarshipAwards.export(Date.today().addDays(-1), Date.today().addMonths(6));
				Assert.fail('Five disbursements past a cap of four');
			} catch (Scholarships.ScholarshipException expected) {
				Assert.areEqual(
					BarnHelp.text('Scholarships', 'Scholarships_Export_TooMany', new List<Object>{ '4' }),
					expected.getMessage(),
					'Refused rather than cut short'
				);
			}
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Disbursement__c WHERE Award__c = :award.Id AND Exported_Date__c != NULL],
				'Nothing stamped'
			);
			ScholarshipAwards.maxRows = 5;
			Assert.areEqual(
				5,
				ScholarshipAwards.export(Date.today().addDays(-1), Date.today().addMonths(6)).size(),
				'All five'
			);
		}
	}

	@IsTest
	static void aDeclinedOrCancelledAwardIsNeitherScheduledNorPaid() {
		System.runAs(ScholarshipsTestData.admin()) {
			Award_Cycle__c cycle = ScholarshipsTestData.cycle(null, null);
			Award__c offered = ScholarshipsTestData.award(cycle.Id, null, null, 300);
			Award__c declined = ScholarshipsTestData.award(cycle.Id, null, null, 300);
			Award__c cancelled = ScholarshipsTestData.award(cycle.Id, null, null, 300);
			offered.Status__c = 'Offered';
			// Scheduled while still open, then the recipient declines and the other is cancelled.
			Assert.areEqual(1, ScholarshipAwards.buildSchedule(declined.Id, 1, Date.today(), 1), 'Scheduled');
			Assert.areEqual(1, ScholarshipAwards.buildSchedule(cancelled.Id, 1, Date.today(), 1), 'Scheduled');
			declined.Status__c = 'Declined';
			cancelled.Status__c = 'Cancelled';
			// Only the status is written: the rest of the record as inserted holds fields an update cannot set.
			update new List<Award__c>{
				new Award__c(Id = offered.Id, Status__c = offered.Status__c),
				new Award__c(Id = declined.Id, Status__c = declined.Status__c),
				new Award__c(Id = cancelled.Id, Status__c = cancelled.Status__c)
			};
			String closed = BarnHelp.text('Scholarships', 'Scholarships_Award_Closed');

			Test.startTest();
			Assert.areEqual(
				2,
				ScholarshipAwards.buildSchedule(offered.Id, 2, Date.today(), 1),
				'Offered still schedules'
			);
			for (Award__c award : new List<Award__c>{ declined, cancelled }) {
				try {
					ScholarshipAwards.buildSchedule(award.Id, 1, Date.today(), 1);
					Assert.fail('No schedule on a ' + award.Status__c + ' award');
				} catch (Scholarships.ScholarshipException expected) {
					Assert.areEqual(closed, expected.getMessage(), 'The closed award refusal');
				}
			}
			List<Disbursement__c> payments = [
				SELECT Id, Award__c
				FROM Disbursement__c
				WHERE Award__c IN :new List<Id>{ declined.Id, cancelled.Id }
			];
			Assert.areEqual(2, payments.size(), 'One payment each, from before');
			for (Disbursement__c payment : payments) {
				try {
					ScholarshipAwards.markPaid(payment.Id, null, 'Check', null);
					Assert.fail('No payment on a closed award');
				} catch (DmlException expected) {
					Assert.areEqual(closed, expected.getDmlMessage(0), 'The same refusal');
				}
			}
			Id offeredPayment = [SELECT Id FROM Disbursement__c WHERE Award__c = :offered.Id LIMIT 1].Id;
			ScholarshipAwards.markPaid(offeredPayment, null, 'Check', null);
			Test.stopTest();

			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Disbursement__c WHERE Award__c != :offered.Id AND Status__c = 'Paid'],
				'Nothing paid on a closed award'
			);
			Assert.areEqual(
				'Paid',
				[SELECT Status__c FROM Disbursement__c WHERE Id = :offeredPayment].Status__c,
				'An Offered award pays'
			);
		}
	}

	@IsTest
	static void staffCannotDecideOrMarkPaid() {
		User staff = ScholarshipsTestData.staff('Staff');
		Award_Application__c application;
		Disbursement__c payment;
		System.runAs(ScholarshipsTestData.admin()) {
			Award_Cycle__c cycle = ScholarshipsTestData.cycle(null, null);
			application = ScholarshipsTestData.application(cycle.Id, null, 'In Review');
			Award__c award = ScholarshipsTestData.award(cycle.Id, null, null, 500);
			payment = new Disbursement__c(Award__c = award.Id, Amount__c = 500);
			insert payment;
		}
		System.runAs(staff) {
			try {
				ScholarshipAwards.decide(application.Id, true, 100);
				Assert.fail('Staff cannot decide');
			} catch (Scholarships.ScholarshipException expected) {
				Assert.isNotNull(expected.getMessage(), 'Refused in words');
			}
			try {
				ScholarshipAwards.markPaid(payment.Id, null, null, null);
				Assert.fail('Staff cannot mark paid');
			} catch (DmlException expected) {
				Assert.areEqual(
					BarnHelp.text('Scholarships', 'Scholarships_Error_NoPermission'),
					expected.getDmlMessage(0),
					'The rule'
				);
			}
		}
	}

	@IsTest
	static void aRenewableAwardStartsNextCyclesApplication() {
		System.runAs(ScholarshipsTestData.admin()) {
			Award_Cycle__c cycle = ScholarshipsTestData.cycle(null, null);
			Contact lee = ScholarshipsTestData.person('Lee');
			Award__c award = ScholarshipsTestData.award(cycle.Id, null, lee.Id, 500);
			try {
				ScholarshipAwards.startRenewal(award.Id);
				Assert.fail('No next cycle yet');
			} catch (Scholarships.ScholarshipException expected) {
				Assert.isNotNull(expected.getMessage(), 'Refused in words');
			}
			Award_Cycle__c next = new Award_Cycle__c(
				Name = '2028',
				Program__c = [SELECT Program__c FROM Award_Cycle__c WHERE Id = :cycle.Id]
				.Program__c,
				Status__c = 'Planned'
			);
			insert next;

			Test.startTest();
			Id renewalId = ScholarshipAwards.startRenewal(award.Id);
			Test.stopTest();

			Award_Application__c renewal = [
				SELECT Cycle__c, Contact__c, Status__c, Renewal_Of__c
				FROM Award_Application__c
				WHERE Id = :renewalId
			];
			Assert.areEqual(next.Id, renewal.Cycle__c, 'Next cycle');
			Assert.areEqual(lee.Id, renewal.Contact__c, 'Same recipient');
			Assert.areEqual('Draft', renewal.Status__c, 'Draft');
			Assert.areEqual(award.Id, renewal.Renewal_Of__c, 'Linked');
		}
	}

	@IsTest
	static void staffScheduleAnAwardAndAReaderDoesNot() {
		Award__c scheduled;
		Award__c untouched;
		System.runAs(ScholarshipsTestData.admin()) {
			Award_Cycle__c cycle = ScholarshipsTestData.cycle(null, null);
			scheduled = ScholarshipsTestData.award(cycle.Id, null, null, 500);
			untouched = ScholarshipsTestData.award(cycle.Id, null, null, 500);
		}
		User staff = TestUsers.standardUserWith(
			'ScheduleStaff',
			new List<String>{ 'BarnCRM_Staff', 'Grantmaking_Staff' }
		);
		User reader = TestUsers.standardUserWith(
			'ScheduleReader',
			new List<String>{ 'BarnCRM_Read_Only', 'Grantmaking_Read_Only' }
		);
		Boolean refused = false;

		Test.startTest();
		System.runAs(staff) {
			ScholarshipAwards.buildSchedule(scheduled.Id, 2, Date.today(), 1);
		}
		System.runAs(reader) {
			Assert.areEqual(2, ScholarshipAwards.payments(scheduled.Id).size(), 'A reader sees the schedule');
			try {
				ScholarshipAwards.buildSchedule(untouched.Id, 2, Date.today(), 1);
			} catch (Exception expected) {
				// The platform's own refusal: its type depends on which right is missing.
				refused = true;
			}
		}
		Test.stopTest();

		Assert.isTrue(refused, 'And may not make one');
		System.runAs(ScholarshipsTestData.admin()) {
			Assert.areEqual(
				0,
				[SELECT COUNT() FROM Disbursement__c WHERE Award__c = :untouched.Id],
				'No payment was stored'
			);
			Assert.areEqual(
				'Accepted',
				[SELECT Status__c FROM Award__c WHERE Id = :untouched.Id].Status__c,
				'And the award is as it was'
			);
		}
	}
}
