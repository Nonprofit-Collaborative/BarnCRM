/**
 * The calendar edges a nonprofit meets every year: 31 December to 1 January, 29 February in a
 * leap year and its absence in a common one, and a person whose time zone is far from the
 * org's. Each test fixes its own dates, so none depends on the day it runs.
 *
 * Covered here: installment schedules, the year a receipt and a year end statement belong to,
 * volunteer shift days and times, and program session days.
 */
@IsTest(
	testFor='ApexClass:CommitmentService, ApexClass:ReceiptContentBuilder, ApexClass:ReceiptSelector, ApexClass:ShiftScheduleService, ApexClass:SessionScheduleService'
)
private class CalendarEdgesTest {
	static {
		ReceiptTestDataFactory.useReceiptSettings();
	}

	@TestSetup
	static void makeData() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			ReceiptTestDataFactory.setUpReceipting();
		}
	}

	// ----------------------------------------------------------------- installment schedules

	private static Commitment__c pledge(String frequency, Date start, Integer payments) {
		return new Commitment__c(
			Type__c = 'Pledge',
			Status__c = 'Active',
			Amount__c = 100,
			Frequency__c = frequency,
			Start_Date__c = start,
			Payments_Planned__c = payments
		);
	}

	private static List<Date> dueDates(Commitment__c commitment) {
		List<Date> dates = new List<Date>();
		for (Scheduled_Payment__c installment : CommitmentService.buildSchedule(commitment)) {
			dates.add(installment.Due_Date__c);
		}
		return dates;
	}

	@IsTest
	static void installmentsCrossTheYearEnd() {
		// runs-as: deploying user (pure logic: builds unsaved schedules, no DML or SOQL)
		Assert.areEqual(
			new List<Date>{
				Date.newInstance(2026, 12, 31),
				Date.newInstance(2027, 1, 31),
				Date.newInstance(2027, 2, 28)
			},
			dueDates(pledge('Monthly', Date.newInstance(2026, 12, 31), 3)),
			'Monthly from 31 December: 31 January, then the last day of a common February.'
		);
		Assert.areEqual(
			new List<Date>{ Date.newInstance(2026, 12, 29), Date.newInstance(2027, 1, 5) },
			dueDates(pledge('Weekly', Date.newInstance(2026, 12, 29), 2)),
			'Weekly from 29 December: seven days later is 5 January of the next year.'
		);
		Assert.areEqual(
			new List<Date>{ Date.newInstance(2027, 12, 31), Date.newInstance(2028, 12, 31) },
			dueDates(pledge('Yearly', Date.newInstance(2027, 12, 31), 2)),
			'Yearly from 31 December stays on 31 December.'
		);
	}

	@IsTest
	static void installmentsLandOnTheTwentyNinthOnlyInALeapYear() {
		// runs-as: deploying user (pure logic: builds unsaved schedules, no DML or SOQL)
		Assert.areEqual(
			new List<Date>{
				Date.newInstance(2028, 1, 31),
				Date.newInstance(2028, 2, 29),
				Date.newInstance(2028, 3, 31)
			},
			dueDates(pledge('Monthly', Date.newInstance(2028, 1, 31), 3)),
			'2028 is a leap year: 31 January, 29 February, 31 March.'
		);
		Assert.areEqual(
			new List<Date>{
				Date.newInstance(2027, 1, 31),
				Date.newInstance(2027, 2, 28),
				Date.newInstance(2027, 3, 31)
			},
			dueDates(pledge('Monthly', Date.newInstance(2027, 1, 31), 3)),
			'2027 is not: 31 January, 28 February, 31 March.'
		);
		Assert.areEqual(
			new List<Date>{ Date.newInstance(2027, 11, 30), Date.newInstance(2028, 2, 29) },
			dueDates(pledge('Quarterly', Date.newInstance(2027, 11, 30), 2)),
			'Quarterly from 30 November: February 2028 has 29 days, so the thirtieth falls on the twenty ninth.'
		);
	}

	// ------------------------------------------------------------------- receipts and years

	@IsTest
	static void aReceiptBelongsToTheYearOfItsGiftNotTheDayItIsIssued() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			String template = '<p>Tax year {{StatementYear}}</p>';
			Gift__c lastDay = ReceiptTestDataFactory.plainCashGift(null, 100, Date.newInstance(2026, 12, 31));
			Gift__c firstDay = ReceiptTestDataFactory.plainCashGift(null, 100, Date.newInstance(2027, 1, 1));

			Test.startTest();
			String december = ReceiptContentBuilder.forGift(
				lastDay,
				'Ana Reyes',
				'HFH-2027-000001',
				Date.newInstance(2027, 1, 2),
				template
			);
			String january = ReceiptContentBuilder.forGift(
				firstDay,
				'Ana Reyes',
				'HFH-2027-000002',
				Date.newInstance(2027, 1, 2),
				template
			);
			Test.stopTest();

			Assert.isTrue(december.contains('Tax year 2026'), 'A gift of 31 December counts for 2026: ' + december);
			Assert.isFalse(december.contains('Tax year 2027'), 'Even when the receipt is issued in 2027.');
			Assert.isTrue(january.contains('Tax year 2027'), 'A gift of 1 January counts for 2027: ' + january);
		}
	}

	@IsTest
	static void aYearEndStatementHoldsTheFirstAndLastDayOfItsYearOnly() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			Contact ana = GivingTestDataFactory.insertHouseholdContact('The Reyes Family', 'Ana', 'Reyes');
			insert new List<Gift__c>{
				ReceiptTestDataFactory.plainCashGift(ana.Id, 10, Date.newInstance(2024, 12, 31)),
				ReceiptTestDataFactory.plainCashGift(ana.Id, 25, Date.newInstance(2025, 1, 1)),
				ReceiptTestDataFactory.plainCashGift(ana.Id, 100, Date.newInstance(2025, 12, 31)),
				ReceiptTestDataFactory.plainCashGift(ana.Id, 50, Date.newInstance(2026, 1, 1))
			};

			Test.startTest();
			List<Gift__c> statement = ReceiptSelector.giftsForReceipting(new Set<Id>{ ana.AccountId }, 2025);
			Test.stopTest();

			Assert.areEqual(2, statement.size(), 'Only the gifts dated in 2025: ' + statement);
			Assert.areEqual(Date.newInstance(2025, 1, 1), statement[0].Gift_Date__c, '1 January is in.');
			Assert.areEqual(Date.newInstance(2025, 12, 31), statement[1].Gift_Date__c, '31 December is in.');
			// 25 on 1 January 2025 + 100 on 31 December 2025 = 125; the 10 and the 50 are other years.
			Assert.areEqual(125, ReceiptContentBuilder.cashTotalOf(statement), 'The statement total.');
		}
	}

	// ------------------------------------------------------------------------ volunteer shifts

	private static Shift_Schedule__c shiftPattern(String weekdays, Integer everyNWeeks, Date start) {
		return new Shift_Schedule__c(Weekdays__c = weekdays, Every_N_Weeks__c = everyNWeeks, Start_Date__c = start);
	}

	@IsTest
	static void everyOtherWeekShiftsKeepTheirRhythmAcrossNewYear() {
		// runs-as: deploying user (pure logic: works out dates in memory, no DML or SOQL)
		List<Date> days = ShiftScheduleService.shiftDays(
			shiftPattern('Tuesday;Thursday', 2, Date.newInstance(2026, 12, 22)),
			Date.newInstance(2026, 12, 22),
			Date.newInstance(2027, 1, 21)
		);

		Assert.areEqual(
			new List<Date>{
				Date.newInstance(2026, 12, 22),
				Date.newInstance(2026, 12, 24),
				Date.newInstance(2027, 1, 5),
				Date.newInstance(2027, 1, 7),
				Date.newInstance(2027, 1, 19),
				Date.newInstance(2027, 1, 21)
			},
			days,
			'The week of 28 December is skipped and the pattern goes on from 4 January, not restarting with the year.'
		);
	}

	@IsTest
	static void aWeeklyShiftFallsOnTheLeapDay() {
		// runs-as: deploying user (pure logic: works out dates in memory, no DML or SOQL)
		Assert.areEqual(
			new List<Date>{
				Date.newInstance(2028, 2, 22),
				Date.newInstance(2028, 2, 29),
				Date.newInstance(2028, 3, 7)
			},
			ShiftScheduleService.shiftDays(
				shiftPattern('Tuesday', 1, Date.newInstance(2028, 2, 22)),
				Date.newInstance(2028, 2, 22),
				Date.newInstance(2028, 3, 7)
			),
			'29 February 2028 is a Tuesday, and a shift day.'
		);
		Assert.areEqual(
			new List<Date>{ Date.newInstance(2027, 2, 23), Date.newInstance(2027, 3, 2), Date.newInstance(2027, 3, 9) },
			ShiftScheduleService.shiftDays(
				shiftPattern('Tuesday', 1, Date.newInstance(2027, 2, 23)),
				Date.newInstance(2027, 2, 23),
				Date.newInstance(2027, 3, 9)
			),
			'In 2027 the Tuesday after 23 February is 2 March.'
		);
	}

	/** The test admin moved to a time zone, as a person working from another country would be. */
	private static User volunteerAdminIn(String zoneId) {
		User person = TestUsers.adminWith(VolunteersTestData.ADMIN);
		System.runAs(TestUsers.setupRunner()) {
			update new User(Id = person.Id, TimeZoneSidKey = zoneId);
		}
		return person;
	}

	@IsTest
	static void aShiftTimeIsTheOrgsWallClockWhateverThePersonsZone() {
		User inAuckland = volunteerAdminIn('Pacific/Auckland');
		System.runAs(inAuckland) {
			ShiftScheduleService.timeZoneOverride = 'America/Los_Angeles';
			// 07:30 GMT on 1 January is 23:30 on 31 December in Los Angeles (GMT-8) and 20:30 on
			// 1 January in Auckland (GMT+13 in summer).
			Datetime lateOnNewYearsEve = Datetime.newInstanceGmt(2027, 1, 1, 7, 30, 0);

			Assert.areEqual(
				Datetime.newInstanceGmt(2026, 12, 31, 17, 0, 0),
				ShiftScheduleService.toOrgDatetime(Date.newInstance(2026, 12, 31), Time.newInstance(9, 0, 0, 0)),
				'9:00 on 31 December in Los Angeles is 17:00 GMT, for a person in Auckland too.'
			);
			Assert.areEqual(
				Date.newInstance(2026, 12, 31),
				ShiftScheduleService.orgDate(lateOnNewYearsEve),
				'The shift day is the org\'s date, still 31 December.'
			);
			Assert.areEqual(
				Date.newInstance(2027, 1, 1),
				lateOnNewYearsEve.date(),
				'For the person in Auckland it is already 1 January, which is why the org\'s date is used.'
			);

			ShiftScheduleService.timeZoneOverride = 'Pacific/Auckland';
			Assert.areEqual(
				Datetime.newInstanceGmt(2026, 12, 30, 20, 0, 0),
				ShiftScheduleService.toOrgDatetime(Date.newInstance(2026, 12, 31), Time.newInstance(9, 0, 0, 0)),
				'An org in Auckland: 9:00 on 31 December is 20:00 GMT the day before.'
			);
		}
	}

	// ------------------------------------------------------------------------ program sessions

	private static Session_Schedule__c sessionPattern(String weekdays, Integer everyNWeeks, Date start) {
		return new Session_Schedule__c(Weekdays__c = weekdays, Every_N_Weeks__c = everyNWeeks, Start_Date__c = start);
	}

	@IsTest
	static void everyOtherWeekSessionsKeepTheirRhythmAcrossNewYear() {
		// runs-as: deploying user (pure date arithmetic on an unsaved record, no access involved)
		Assert.areEqual(
			new List<Date>{
				Date.newInstance(2026, 12, 22),
				Date.newInstance(2026, 12, 24),
				Date.newInstance(2027, 1, 5),
				Date.newInstance(2027, 1, 7),
				Date.newInstance(2027, 1, 19),
				Date.newInstance(2027, 1, 21)
			},
			SessionScheduleService.sessionDays(
				sessionPattern('Tuesday;Thursday', 2, Date.newInstance(2026, 12, 22)),
				Date.newInstance(2026, 12, 22),
				Date.newInstance(2027, 1, 21)
			),
			'The week of 28 December is skipped and the pattern goes on from 4 January.'
		);
	}

	@IsTest
	static void aWeeklySessionFallsOnTheLeapDay() {
		// runs-as: deploying user (pure date arithmetic on an unsaved record, no access involved)
		Assert.areEqual(
			new List<Date>{
				Date.newInstance(2028, 2, 22),
				Date.newInstance(2028, 2, 29),
				Date.newInstance(2028, 3, 7)
			},
			SessionScheduleService.sessionDays(
				sessionPattern('Tuesday', 1, Date.newInstance(2028, 2, 22)),
				Date.newInstance(2028, 2, 22),
				Date.newInstance(2028, 3, 7)
			),
			'29 February 2028 is a Tuesday, and a session day.'
		);
		Assert.areEqual(
			new List<Date>{ Date.newInstance(2027, 2, 23), Date.newInstance(2027, 3, 2), Date.newInstance(2027, 3, 9) },
			SessionScheduleService.sessionDays(
				sessionPattern('Tuesday', 1, Date.newInstance(2027, 2, 23)),
				Date.newInstance(2027, 2, 23),
				Date.newInstance(2027, 3, 9)
			),
			'In 2027 the Tuesday after 23 February is 2 March.'
		);
	}
}
