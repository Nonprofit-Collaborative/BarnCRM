/**
 * Tests for the schedule David sees when he records a pledge or a recurring gift, and for
 * what happens to it when gifts arrive, when the schedule changes, and when the daily job
 * runs.
 */
@IsTest(testFor='ApexClass:CommitmentService')
private class CommitmentServiceTest {
	/**
	 * A gift saves only when there is a default fund to allocate it to.
	 */
	@TestSetup
	static void makeData() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			GivingTestDataFactory.ensureDefaultFund();
		}
	}

	private static Contact donor() {
		Contact person = TestDataFactory.person(new Contact(FirstName = 'Sarah', LastName = 'Nguyen'));
		insert person;
		return person;
	}

	private static Commitment__c newPledge(Id donorId, Date start) {
		return new Commitment__c(
			Type__c = 'Pledge',
			Status__c = 'Active',
			Donor_Contact__c = donorId,
			Amount__c = 100,
			Frequency__c = 'Monthly',
			Start_Date__c = start,
			End_Date__c = start.addMonths(12).addDays(-1),
			Expected_Total__c = 1200,
			Payments_Planned__c = 12
		);
	}

	private static List<Scheduled_Payment__c> installmentsOf(Id commitmentId) {
		return [
			SELECT Id, Sequence__c, Due_Date__c, Expected_Amount__c, Status__c
			FROM Scheduled_Payment__c
			WHERE Commitment__c = :commitmentId
			WITH SYSTEM_MODE
			ORDER BY Sequence__c
		];
	}

	@IsTest
	static void generatesTwelveMonthlyInstallmentsForAPledge() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Date start = Date.today();
			Commitment__c pledge = newPledge(person.Id, start);

			Test.startTest();
			insert pledge;
			CommitmentService.generateInstallments(new Set<Id>{ pledge.Id });
			Test.stopTest();

			List<Scheduled_Payment__c> schedule = installmentsOf(pledge.Id);
			Assert.areEqual(12, schedule.size(), 'A 1,200 pledge of 100 a month is twelve payments.');
			Assert.areEqual(start, schedule[0].Due_Date__c, 'The first payment falls on the start date.');
			Assert.areEqual(
				start.addMonths(11),
				schedule[11].Due_Date__c,
				'The last payment falls eleven months later.'
			);
			Assert.areEqual(100, schedule[0].Expected_Amount__c, 'Each payment is the amount.');
			Assert.areEqual('Scheduled', schedule[0].Status__c, 'A new payment is Scheduled.');
		}
	}

	/**
	 * A 1,200 pledge of 12 monthly payments from January with an End Date of 30
	 * June keeps its total: the six payments that fit, the last carrying the 600 the End Date
	 * leaves out, which endDateShortfall reports. One that fits reports nothing.
	 */
	@IsTest
	static void anEndDateThatCutsThePlanPutsTheRestOnTheLastPaymentInside() {
		// runs-as: deploying user (pure logic: builds an unsaved schedule, no DML or SOQL)
		Date start = Date.newInstance(2027, 1, 1);
		Commitment__c pledge = newPledge(null, start);
		Commitment__c fits = newPledge(null, start);
		pledge.End_Date__c = Date.newInstance(2027, 6, 30);

		Test.startTest();
		List<Scheduled_Payment__c> plan = CommitmentService.buildSchedule(pledge);
		Decimal shortfall = CommitmentService.endDateShortfall(pledge);
		List<Scheduled_Payment__c> full = CommitmentService.buildSchedule(fits);
		Test.stopTest();

		Assert.areEqual(6, plan.size(), 'Six payments fall on or before 30 June.');
		Decimal total = 0;
		for (Scheduled_Payment__c installment : plan) {
			total += installment.Expected_Amount__c;
		}
		Assert.areEqual(1200, total, 'The schedule still holds the pledge total.');
		Assert.areEqual(100, plan[4].Expected_Amount__c, 'The payments before the last are regular.');
		Assert.areEqual(700, plan[5].Expected_Amount__c, 'The last inside the End Date carries the rest.');
		Assert.areEqual(600, shortfall, 'What the End Date leaves out.');
		Assert.areEqual(12, full.size(), 'An End Date that fits keeps every payment.');
		Assert.areEqual(100, full[11].Expected_Amount__c, 'Each the regular amount.');
		Assert.areEqual(0, CommitmentService.endDateShortfall(fits), 'Nothing to report.');
	}

	@IsTest
	static void countsInstallmentsFromTheTotalWhenNoneArePlanned() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c pledge = newPledge(person.Id, Date.today());
			pledge.Payments_Planned__c = null;
			pledge.Expected_Total__c = 250;
			pledge.Amount__c = 100;
			pledge.End_Date__c = null;

			Test.startTest();
			insert pledge;
			CommitmentService.generateInstallments(new Set<Id>{ pledge.Id });
			Test.stopTest();

			List<Scheduled_Payment__c> schedule = installmentsOf(pledge.Id);
			Assert.areEqual(3, schedule.size(), '250 divided by 100 rounds up to three payments.');
			Assert.areEqual(100, schedule[0].Expected_Amount__c, 'The first payment is the amount.');
			Assert.areEqual(
				50,
				schedule[2].Expected_Amount__c,
				'The last payment absorbs what the even amounts left over.'
			);
		}
	}

	@IsTest
	static void putsTheThirtyFirstOnTheLastDayOfAShortMonth() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c pledge = newPledge(person.Id, Date.newInstance(2027, 1, 31));
			pledge.Day_of_Month__c = 31;
			pledge.Payments_Planned__c = 4;
			pledge.Expected_Total__c = null;
			pledge.End_Date__c = null;

			Test.startTest();
			insert pledge;
			CommitmentService.generateInstallments(new Set<Id>{ pledge.Id });
			Test.stopTest();

			List<Scheduled_Payment__c> schedule = installmentsOf(pledge.Id);
			Assert.areEqual(4, schedule.size(), 'Four payments were planned.');
			Assert.areEqual(
				Date.newInstance(2027, 2, 28),
				schedule[1].Due_Date__c,
				'A 31 falls on the last day of February.'
			);
			Assert.areEqual(
				Date.newInstance(2027, 3, 31),
				schedule[2].Due_Date__c,
				'March is back on the thirty first, because dates are computed from the start.'
			);
		}
	}

	@IsTest
	static void aDayOfMonthBeforeTheStartDateStartsTheNextMonth() {
		// Pure date arithmetic: no record is read or saved, so it needs no particular user.
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			assertFirstInstallmentFollowsTheStart();
		}
	}

	private static void assertFirstInstallmentFollowsTheStart() {
		Commitment__c commitment = new Commitment__c(
			Start_Date__c = Date.newInstance(2026, 12, 20),
			Frequency__c = 'Monthly',
			Day_of_Month__c = 1
		);

		Assert.areEqual(
			Date.newInstance(2027, 1, 1),
			CommitmentService.dueDateFor(commitment, 0),
			'First is after the start.'
		);
		Assert.areEqual(
			Date.newInstance(2027, 2, 1),
			CommitmentService.dueDateFor(commitment, 1),
			'Later ones follow it.'
		);
		commitment.Day_of_Month__c = 20;
		Assert.areEqual(
			Date.newInstance(2026, 12, 20),
			CommitmentService.dueDateFor(commitment, 0),
			'The start day itself counts.'
		);
		commitment.Day_of_Month__c = 28;
		Assert.areEqual(
			Date.newInstance(2026, 12, 28),
			CommitmentService.dueDateFor(commitment, 0),
			'A later day stays in the month.'
		);
	}

	@IsTest
	static void handlesTheLeapDay() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			// A monthly schedule that starts on a leap day keeps landing on the last day it can.
			Commitment__c monthly = newPledge(person.Id, Date.newInstance(2028, 2, 29));
			monthly.Payments_Planned__c = 2;
			monthly.Expected_Total__c = null;
			monthly.End_Date__c = null;
			List<Scheduled_Payment__c> monthlyPlan = CommitmentService.buildSchedule(monthly);
			Assert.areEqual(
				Date.newInstance(2028, 2, 29),
				monthlyPlan[0].Due_Date__c,
				'The first payment falls on the leap day itself.'
			);
			Assert.areEqual(
				Date.newInstance(2028, 3, 29),
				monthlyPlan[1].Due_Date__c,
				'The next month is the twenty ninth, because March has one.'
			);

			// A yearly schedule from a leap day falls on the twenty eighth in a common year.
			Commitment__c yearly = newPledge(person.Id, Date.newInstance(2028, 2, 29));
			yearly.Frequency__c = 'Yearly';
			yearly.Payments_Planned__c = 2;
			yearly.Expected_Total__c = null;
			yearly.End_Date__c = null;
			List<Scheduled_Payment__c> yearlyPlan = CommitmentService.buildSchedule(yearly);
			Assert.areEqual(
				Date.newInstance(2029, 2, 28),
				yearlyPlan[1].Due_Date__c,
				'A leap day anniversary falls on the twenty eighth in a year that has no twenty ninth.'
			);
		}
	}

	@IsTest
	static void spacesEveryFrequencyCorrectly() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Date start = Date.newInstance(2026, 10, 5);
			Map<String, Date> secondDueDate = new Map<String, Date>{
				'Weekly' => Date.newInstance(2026, 10, 12),
				'Every two weeks' => Date.newInstance(2026, 10, 19),
				'Monthly' => Date.newInstance(2026, 11, 5),
				'Quarterly' => Date.newInstance(2027, 1, 5),
				'Twice a year' => Date.newInstance(2027, 4, 5),
				'Yearly' => Date.newInstance(2027, 10, 5)
			};

			for (String frequency : secondDueDate.keySet()) {
				Commitment__c pledge = new Commitment__c(
					Type__c = 'Pledge',
					Status__c = 'Active',
					Donor_Contact__c = person.Id,
					Amount__c = 50,
					Frequency__c = frequency,
					Start_Date__c = start,
					Payments_Planned__c = 2
				);
				List<Scheduled_Payment__c> plan = CommitmentService.buildSchedule(pledge);
				Assert.areEqual(2, plan.size(), 'Two payments were planned for ' + frequency + '.');
				Assert.areEqual(
					secondDueDate.get(frequency),
					plan[1].Due_Date__c,
					'The second payment of a ' + frequency + ' schedule is spaced correctly.'
				);
			}
		}
	}

	@IsTest
	static void generatesARecurringScheduleToTheHorizonAndTopsItUp() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c recurring = new Commitment__c(
				Type__c = 'Recurring',
				Status__c = 'Active',
				Donor_Contact__c = person.Id,
				Amount__c = 25,
				Frequency__c = 'Monthly',
				Start_Date__c = Date.today()
			);

			Test.startTest();
			insert recurring;
			CommitmentService.generateInstallments(new Set<Id>{ recurring.Id });
			Integer firstPass = installmentsOf(recurring.Id).size();
			CommitmentService.topUpRecurringSchedules(new List<Commitment__c>{ new Commitment__c(Id = recurring.Id) });
			Test.stopTest();

			Assert.isTrue(firstPass >= 12, 'A year of payments is generated ahead: ' + firstPass);
			Assert.areEqual(
				firstPass,
				installmentsOf(recurring.Id).size(),
				'Topping up the same day adds nothing, because generation is idempotent.'
			);
		}
	}

	/**
	 * A weekly gift that started eleven years ago has passed the schedule's length. It still has
	 * the coming year planned, because the schedule keeps its last positions, not its first.
	 */
	@IsTest
	static void aLongRunningRecurringGiftKeepsItsComingYearPlanned() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Commitment__c weekly = new Commitment__c(
				Type__c = 'Recurring',
				Status__c = 'Active',
				Amount__c = 10,
				Frequency__c = 'Weekly',
				Start_Date__c = Date.today().addYears(-11)
			);

			Test.startTest();
			Integer planned = CommitmentService.plannedCount(weekly);
			List<Scheduled_Payment__c> plan = CommitmentService.buildSchedule(weekly);
			Test.stopTest();

			Assert.isTrue(planned > 520, 'Every week since the start counts: ' + planned);
			Assert.areEqual(520, plan.size(), 'The schedule builds its last 520 positions.');
			Assert.areEqual(
				planned,
				plan[plan.size() - 1].Sequence__c.intValue(),
				'The last position is the whole count.'
			);
			Assert.areEqual(
				planned - 519,
				plan[0].Sequence__c.intValue(),
				'Positions keep their place in the whole schedule.'
			);
			Assert.isTrue(
				plan[plan.size() - 1].Due_Date__c > Date.today().addMonths(6),
				'Installments are planned ahead of today: ' + plan[plan.size() - 1].Due_Date__c
			);
			Assert.areEqual(
				weekly.Start_Date__c.addDays(7 * (planned - 1)),
				plan[plan.size() - 1].Due_Date__c,
				'The last date is on the weekly rhythm from the start.'
			);
		}
	}

	@IsTest
	static void generatesForTwoHundredCommitmentsInOneInsert() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			List<Commitment__c> pledges = new List<Commitment__c>();
			for (Integer index = 0; index < 200; index++) {
				Commitment__c pledge = newPledge(person.Id, Date.today());
				pledge.Payments_Planned__c = 4;
				pledge.Expected_Total__c = 400;
				pledge.End_Date__c = null;
				pledges.add(pledge);
			}

			Test.startTest();
			insert pledges;
			CommitmentService.generateInstallments(new Map<Id, Commitment__c>(pledges).keySet());
			Test.stopTest();

			Assert.areEqual(
				800,
				[SELECT COUNT() FROM Scheduled_Payment__c],
				'Two hundred commitments of four payments generate eight hundred rows in one pass.'
			);
		}
	}

	@IsTest
	static void marksTheFirstInstallmentPaidWhenAGiftArrives() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c pledge = newPledge(person.Id, Date.today());
			insert pledge;
			CommitmentService.generateInstallments(new Set<Id>{ pledge.Id });
			List<Scheduled_Payment__c> schedule = installmentsOf(pledge.Id);

			Gift__c gift = new Gift__c(
				Donor_Contact__c = person.Id,
				Gift_Date__c = Date.today(),
				Amount__c = 100,
				Type__c = 'Check',
				Status__c = 'Received',
				Commitment__c = pledge.Id,
				Scheduled_Payment__c = schedule[0].Id
			);

			Test.startTest();
			insert gift;
			CommitmentService.applyGift(new List<Gift__c>{ gift });
			Test.stopTest();

			Assert.areEqual(
				'Paid',
				[SELECT Status__c FROM Scheduled_Payment__c WHERE Id = :schedule[0].Id].Status__c,
				'A gift for the whole expected amount pays the payment off.'
			);
		}
	}

	@IsTest
	static void marksAnInstallmentPartiallyPaid() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c pledge = newPledge(person.Id, Date.today());
			insert pledge;
			CommitmentService.generateInstallments(new Set<Id>{ pledge.Id });
			List<Scheduled_Payment__c> schedule = installmentsOf(pledge.Id);

			Gift__c gift = new Gift__c(
				Donor_Contact__c = person.Id,
				Gift_Date__c = Date.today(),
				Amount__c = 40,
				Type__c = 'Check',
				Status__c = 'Received',
				Commitment__c = pledge.Id,
				Scheduled_Payment__c = schedule[0].Id
			);

			Test.startTest();
			insert gift;
			CommitmentService.applyGift(new List<Gift__c>{ gift });
			Test.stopTest();

			Assert.areEqual(
				'Partially paid',
				[SELECT Status__c FROM Scheduled_Payment__c WHERE Id = :schedule[0].Id].Status__c,
				'Part of the expected amount leaves the payment partly paid.'
			);
		}
	}

	@IsTest
	static void appliesAGiftThatNamesOnlyTheCommitment() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c pledge = newPledge(person.Id, Date.today());
			insert pledge;
			CommitmentService.generateInstallments(new Set<Id>{ pledge.Id });
			List<Scheduled_Payment__c> schedule = installmentsOf(pledge.Id);

			Gift__c gift = new Gift__c(
				Donor_Contact__c = person.Id,
				Gift_Date__c = Date.today(),
				Amount__c = 100,
				Type__c = 'Check',
				Status__c = 'Received',
				Commitment__c = pledge.Id
			);

			Test.startTest();
			insert gift;
			CommitmentService.applyGift(new List<Gift__c>{ gift });
			Test.stopTest();

			Gift__c saved = [SELECT Scheduled_Payment__c FROM Gift__c WHERE Id = :gift.Id];
			Assert.areEqual(
				schedule[0].Id,
				saved.Scheduled_Payment__c,
				'A gift with no payment named goes to the earliest unpaid one.'
			);
		}
	}

	@IsTest
	static void completesAPledgeThatHasBeenPaidInFull() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c pledge = newPledge(person.Id, Date.today());
			pledge.Expected_Total__c = 100;
			pledge.Payments_Planned__c = 1;
			pledge.End_Date__c = null;
			insert pledge;
			CommitmentService.generateInstallments(new Set<Id>{ pledge.Id });

			Gift__c gift = new Gift__c(
				Donor_Contact__c = person.Id,
				Gift_Date__c = Date.today(),
				Amount__c = 100,
				Type__c = 'Check',
				Status__c = 'Received',
				Commitment__c = pledge.Id
			);

			Test.startTest();
			insert gift;
			CommitmentService.applyGift(new List<Gift__c>{ gift });
			Test.stopTest();

			Assert.areEqual(
				'Completed',
				[SELECT Status__c FROM Commitment__c WHERE Id = :pledge.Id].Status__c,
				'A pledge paid to its expected total is Completed.'
			);
		}
	}

	@IsTest
	static void marksOverdueOnlyAfterTheGracePeriod() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c pledge = newPledge(person.Id, Date.today().addMonths(-2));
			pledge.End_Date__c = null;
			insert pledge;

			List<Scheduled_Payment__c> installments = new List<Scheduled_Payment__c>{
				new Scheduled_Payment__c(
					Commitment__c = pledge.Id,
					Sequence__c = 1,
					Due_Date__c = Date.today().addDays(-30),
					Expected_Amount__c = 100,
					Status__c = 'Scheduled'
				),
				new Scheduled_Payment__c(
					Commitment__c = pledge.Id,
					Sequence__c = 2,
					Due_Date__c = Date.today().addDays(-1),
					Expected_Amount__c = 100,
					Status__c = 'Scheduled'
				)
			};
			insert installments;

			Test.startTest();
			CommitmentService.markOverdue();
			Test.stopTest();

			Assert.areEqual(
				'Overdue',
				[SELECT Status__c FROM Scheduled_Payment__c WHERE Id = :installments[0].Id].Status__c,
				'A payment a month late is Overdue.'
			);
			Assert.areEqual(
				'Scheduled',
				[SELECT Status__c FROM Scheduled_Payment__c WHERE Id = :installments[1].Id].Status__c,
				'A payment one day late is still inside the grace period.'
			);
		}
	}

	@IsTest
	static void rebuildsUnpaidInstallmentsWhenTheAmountChanges() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c pledge = newPledge(person.Id, Date.today());
			pledge.Payments_Planned__c = 4;
			pledge.Expected_Total__c = 400;
			pledge.End_Date__c = null;
			insert pledge;
			CommitmentService.generateInstallments(new Set<Id>{ pledge.Id });

			pledge.Amount__c = 50;
			pledge.Expected_Total__c = 200;
			update pledge;

			Test.startTest();
			CommitmentService.regenerateFutureInstallments(new Set<Id>{ pledge.Id });
			Test.stopTest();

			List<Scheduled_Payment__c> schedule = installmentsOf(pledge.Id);
			Assert.areEqual(4, schedule.size(), 'The number of payments did not change.');
			Assert.areEqual(50, schedule[0].Expected_Amount__c, 'The unpaid payments carry the new amount.');
		}
	}

	@IsTest
	static void leavesAPaidInstallmentAloneWhenTheScheduleChanges() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c pledge = newPledge(person.Id, Date.today());
			pledge.Payments_Planned__c = 3;
			pledge.Expected_Total__c = 300;
			pledge.End_Date__c = null;
			insert pledge;
			CommitmentService.generateInstallments(new Set<Id>{ pledge.Id });
			List<Scheduled_Payment__c> schedule = installmentsOf(pledge.Id);

			Gift__c gift = new Gift__c(
				Donor_Contact__c = person.Id,
				Gift_Date__c = Date.today(),
				Amount__c = 100,
				Type__c = 'Check',
				Status__c = 'Received',
				Commitment__c = pledge.Id,
				Scheduled_Payment__c = schedule[0].Id
			);
			insert gift;
			CommitmentService.applyGift(new List<Gift__c>{ gift });

			Test.startTest();
			CommitmentService.regenerateFutureInstallments(new Set<Id>{ pledge.Id });
			Test.stopTest();

			Scheduled_Payment__c paid = [
				SELECT Status__c, Expected_Amount__c
				FROM Scheduled_Payment__c
				WHERE Id = :schedule[0].Id
			];
			Assert.areEqual('Paid', paid.Status__c, 'A paid payment keeps its status.');
			Assert.areEqual(100, paid.Expected_Amount__c, 'A paid payment is never rewritten.');
		}
	}

	@IsTest
	static void pausesResumesCancelsAndCompletes() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c pledge = newPledge(person.Id, Date.today());
			insert pledge;
			CommitmentService.generateInstallments(new Set<Id>{ pledge.Id });
			Set<Id> ids = new Set<Id>{ pledge.Id };

			Test.startTest();
			CommitmentService.pause(ids);
			Assert.areEqual(
				'Paused',
				[SELECT Status__c FROM Commitment__c WHERE Id = :pledge.Id].Status__c,
				'Pausing stops generation.'
			);
			CommitmentService.resume(ids);
			Assert.areEqual(
				'Active',
				[SELECT Status__c FROM Commitment__c WHERE Id = :pledge.Id].Status__c,
				'Resuming starts it again.'
			);
			CommitmentService.cancel(ids);
			Test.stopTest();

			Assert.areEqual(
				'Cancelled',
				[SELECT Status__c FROM Commitment__c WHERE Id = :pledge.Id].Status__c,
				'Cancelling ends the commitment.'
			);
			Assert.areEqual(
				12,
				[
					SELECT COUNT()
					FROM Scheduled_Payment__c
					WHERE Commitment__c = :pledge.Id AND Status__c = 'Skipped'
				],
				'Cancelling marks the unpaid payments Skipped and deletes nothing.'
			);
		}
	}

	@IsTest
	static void refusesAStatusChangeThatIsNotAllowed() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c pledge = newPledge(person.Id, Date.today());
			pledge.Status__c = 'Cancelled';
			insert pledge;

			Boolean refused = false;
			Test.startTest();
			try {
				CommitmentService.pause(new Set<Id>{ pledge.Id });
			} catch (CommitmentService.CommitmentException expected) {
				refused = true;
			}
			Test.stopTest();

			Assert.isTrue(refused, 'A cancelled commitment cannot be paused.');
		}
	}

	@IsTest
	static void keepsAnInstallmentAPendingGiftPointsAtWhenTheScheduleShrinks() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact person = donor();
			Commitment__c pledge = newPledge(person.Id, Date.today());
			pledge.Payments_Planned__c = 4;
			pledge.Expected_Total__c = 400;
			pledge.End_Date__c = null;
			insert pledge;
			CommitmentService.generateInstallments(new Set<Id>{ pledge.Id });
			List<Scheduled_Payment__c> schedule = installmentsOf(pledge.Id);
			Scheduled_Payment__c last = schedule[3];

			// A pledged gift is not Received, so it adds nothing to Paid Amount, but it does
			// point at the payment and must not have that payment removed from under it.
			insert new Gift__c(
				Donor_Contact__c = person.Id,
				Gift_Date__c = Date.today(),
				Amount__c = 100,
				Type__c = 'Check',
				Status__c = 'Pending',
				Commitment__c = pledge.Id,
				Scheduled_Payment__c = last.Id
			);

			pledge.Payments_Planned__c = 2;
			pledge.Expected_Total__c = 200;
			update pledge;

			Test.startTest();
			CommitmentService.regenerateFutureInstallments(new Set<Id>{ pledge.Id });
			Test.stopTest();

			Assert.areEqual(
				1,
				[SELECT COUNT() FROM Scheduled_Payment__c WHERE Id = :last.Id],
				'A payment a gift points at survives the schedule shrinking.'
			);
			Assert.areEqual(
				0,
				[
					SELECT COUNT()
					FROM Scheduled_Payment__c
					WHERE Commitment__c = :pledge.Id AND Sequence__c = 3
				],
				'The payment beyond the shorter schedule that nothing points at is removed.'
			);
		}
	}

	@IsTest
	static void recordsWhenTheTopUpJobLastRanAndWhatItDid() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Datetime finishedAt = System.now();

			Test.startTest();
			CommitmentService.recordTopUpRun(finishedAt, 'Extended 3 recurring schedules.');
			Test.stopTest();

			Assert.areNotEqual(
				null,
				GivingState.moment(GivingState.INSTALLMENT_TOP_UP_LAST_RUN),
				'The job records when it finished, which is what the Hub shows.'
			);
			Assert.areEqual(
				'Extended 3 recurring schedules.',
				GivingState.text(GivingState.INSTALLMENT_TOP_UP_SUMMARY),
				'It also records what it did, because a timestamp alone says only that the job woke up.'
			);
		}
	}

	@IsTest
	static void recordsWhenTheOverduePassLastRanAndWhatItMarked() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Datetime finishedAt = System.now();

			Test.startTest();
			CommitmentService.recordOverdueRun(finishedAt, 'No payments were overdue.');
			Test.stopTest();

			Assert.areNotEqual(
				null,
				GivingState.moment(GivingState.INSTALLMENT_OVERDUE_LAST_RUN),
				'A pass that marked nothing still records that it ran, so a blank stamp means it never ran.'
			);
			Assert.areEqual(
				'No payments were overdue.',
				GivingState.text(GivingState.INSTALLMENT_OVERDUE_SUMMARY),
				'The sentence the Nightly Jobs page shows is the one the pass wrote.'
			);
		}
	}
}
