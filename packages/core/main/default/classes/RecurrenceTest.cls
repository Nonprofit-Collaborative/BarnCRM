/**
 * Repeating dates: daily, weekly on chosen weekdays, monthly on a day and on the nth weekday,
 * ending by date and by count, month ends, February 28 and 29, the year end, the window a
 * horizon run fills, and local times across daylight saving changes in two time zones. Every
 * date is fixed, so no test depends on the day it runs or the org's time zone.
 */
@IsTest(testFor='ApexClass:Recurrence')
private class RecurrenceTest {
	private static final Integer MONDAY = 0;
	private static final Integer TUESDAY = 1;
	private static final Integer WEDNESDAY = 2;
	private static final Integer THURSDAY = 3;
	private static final Integer FRIDAY = 4;
	private static final Time NINE = Time.newInstance(9, 0, 0, 0);

	private static Date day(Integer year, Integer month, Integer dayOfMonth) {
		return Date.newInstance(year, month, dayOfMonth);
	}

	@IsTest
	static void dailyRepeatsEveryNDaysFromStartDate() {
		// runs-as: deploying user (pure logic: works out dates in memory, no DML or SOQL)
		Recurrence.Rule rule = Recurrence.daily(day(2026, 1, 30), null, 3);

		Assert.areEqual(
			new List<Date>{ day(2026, 1, 30), day(2026, 2, 2), day(2026, 2, 5), day(2026, 2, 8) },
			rule.dates(day(2026, 1, 1), day(2026, 2, 10)),
			'Every third day from Start Date, across the month end.'
		);
		Assert.areEqual(
			new List<Date>{ day(2026, 2, 5), day(2026, 2, 8) },
			rule.dates(day(2026, 2, 3), day(2026, 2, 10)),
			'A later window keeps the cadence counted from Start Date.'
		);
		Assert.areEqual(
			new List<Date>{ day(2026, 3, 1), day(2026, 3, 2), day(2026, 3, 3) },
			Recurrence.daily(day(2026, 3, 1), null, null).dates(day(2026, 3, 1), day(2026, 3, 3)),
			'No interval means every day.'
		);
	}

	@IsTest
	static void weeklyOnChosenWeekdaysCountsWeeksFromTheWeekOfStartDate() {
		// runs-as: deploying user (pure logic: works out dates in memory, no DML or SOQL)
		Set<Integer> tuesdayThursday = Recurrence.weekdays('Tuesday; Thursday;Someday');
		Recurrence.Rule rule = Recurrence.weekly(day(2026, 3, 4), null, 2, tuesdayThursday);

		Assert.areEqual(new Set<Integer>{ TUESDAY, THURSDAY }, tuesdayThursday, 'Names read Monday first.');
		Assert.areEqual(
			new List<Date>{ day(2026, 3, 5), day(2026, 3, 17), day(2026, 3, 19) },
			rule.dates(day(2026, 3, 2), day(2026, 3, 29)),
			'Start week is week one, the Tuesday before Start Date is not a day, the next week is skipped.'
		);
		Assert.areEqual(
			new List<Date>(),
			Recurrence.weekly(day(2026, 3, 4), null, 1, Recurrence.weekdays(''))
				.dates(day(2026, 3, 2), day(2026, 3, 29)),
			'No weekday chosen means no day.'
		);
		Assert.areEqual(new Set<Integer>(), Recurrence.weekdays(null), 'No names, no weekdays.');
	}

	@IsTest
	static void monthlyOnTheThirtyFirstUsesTheLastDayOfShorterMonths() {
		// runs-as: deploying user (pure logic: works out dates in memory, no DML or SOQL)
		Assert.areEqual(
			new List<Date>{ day(2026, 1, 31), day(2026, 2, 28), day(2026, 3, 31), day(2026, 4, 30), day(2026, 5, 31) },
			Recurrence.monthlyOnDay(day(2026, 1, 31), null, 1, 31).dates(day(2026, 1, 1), day(2026, 5, 31)),
			'February 28 in a common year, the 30th in a 30-day month.'
		);
		Assert.areEqual(
			new List<Date>{ day(2028, 1, 30), day(2028, 2, 29), day(2028, 3, 30) },
			Recurrence.monthlyOnDay(day(2028, 1, 30), null, 1, 30).dates(day(2028, 1, 1), day(2028, 3, 31)),
			'February 29 in a leap year.'
		);
		Assert.areEqual(
			new List<Date>{ day(2026, 3, 10), day(2026, 5, 10) },
			Recurrence.monthlyOnDay(day(2026, 1, 15), null, 2, 10).dates(day(2026, 1, 1), day(2026, 6, 30)),
			'Every other month from Start Date month; the 10th before Start Date is not a day.'
		);
	}

	@IsTest
	static void monthlyOnTheNthWeekday() {
		// runs-as: deploying user (pure logic: works out dates in memory, no DML or SOQL)
		Assert.areEqual(
			new List<Date>{ day(2026, 1, 13), day(2026, 2, 10), day(2026, 3, 10), day(2026, 4, 14) },
			Recurrence.monthlyOnWeekday(day(2026, 1, 1), null, 1, 2, TUESDAY).dates(day(2026, 1, 1), day(2026, 4, 30)),
			'The second Tuesday of each month.'
		);
		Assert.areEqual(
			new List<Date>{ day(2026, 1, 30), day(2026, 2, 27), day(2026, 3, 27), day(2026, 4, 24) },
			Recurrence.monthlyOnWeekday(day(2026, 1, 1), null, 1, Recurrence.LAST, FRIDAY)
				.dates(day(2026, 1, 1), day(2026, 4, 30)),
			'The last Friday of each month.'
		);
		Assert.areEqual(
			new List<Date>{ day(2026, 3, 30), day(2026, 6, 29) },
			Recurrence.monthlyOnWeekday(day(2026, 1, 1), null, 1, 5, MONDAY).dates(day(2026, 1, 1), day(2026, 6, 30)),
			'Only months with a fifth Monday have a day.'
		);
	}

	@IsTest
	static void aPatternEndsByDateByCountOrAtWhicheverComesFirst() {
		// runs-as: deploying user (pure logic: works out dates in memory, no DML or SOQL)
		Set<Integer> mondayWednesday = new Set<Integer>{ MONDAY, WEDNESDAY };

		Assert.areEqual(
			new List<Date>{ day(2026, 3, 1), day(2026, 3, 2), day(2026, 3, 3) },
			Recurrence.daily(day(2026, 3, 1), day(2026, 3, 3), 1).dates(day(2026, 2, 1), day(2026, 3, 31)),
			'Nothing after End Date.'
		);
		Assert.areEqual(
			new List<Date>{ day(2026, 3, 2), day(2026, 3, 4), day(2026, 3, 9) },
			Recurrence.weekly(day(2026, 3, 2), null, 1, mondayWednesday)
				.endAfter(3)
				.dates(day(2026, 3, 1), day(2026, 12, 31)),
			'Three occurrences, then none.'
		);
		Assert.areEqual(
			new List<Date>{ day(2026, 3, 9) },
			Recurrence.weekly(day(2026, 3, 2), null, 1, mondayWednesday)
				.endAfter(3)
				.dates(day(2026, 3, 5), day(2026, 12, 31)),
			'The count runs from Start Date, not from the window.'
		);
		Assert.areEqual(
			new List<Date>{ day(2026, 3, 2) },
			Recurrence.weekly(day(2026, 3, 2), day(2026, 3, 3), 1, mondayWednesday)
				.endAfter(3)
				.dates(day(2026, 3, 1), day(2026, 12, 31)),
			'End Date before the count is reached ends it first.'
		);
		Assert.areEqual(
			new List<Date>(),
			Recurrence.daily(day(2026, 3, 1), null, 1).endAfter(0).dates(day(2026, 3, 1), day(2026, 3, 31)),
			'A count of zero leaves no day.'
		);
	}

	@IsTest
	static void patternsCrossTheYearEnd() {
		// runs-as: deploying user (pure logic: works out dates in memory, no DML or SOQL)
		Assert.areEqual(
			new List<Date>{ day(2026, 12, 24), day(2027, 1, 7), day(2027, 1, 21) },
			Recurrence.weekly(day(2026, 12, 21), null, 2, new Set<Integer>{ THURSDAY })
				.dates(day(2026, 12, 1), day(2027, 1, 31)),
			'Every other Thursday carries on into the new year.'
		);
		Assert.areEqual(
			new List<Date>{ day(2026, 12, 31), day(2027, 1, 1) },
			Recurrence.daily(day(2026, 12, 30), null, 1).dates(day(2026, 12, 31), day(2027, 1, 1)),
			'Daily from 31 December to 1 January.'
		);
		Assert.areEqual(
			new List<Date>{ day(2026, 11, 15), day(2027, 1, 15), day(2027, 3, 15) },
			Recurrence.monthlyOnDay(day(2026, 11, 15), null, 2, 15).dates(day(2026, 11, 1), day(2027, 3, 31)),
			'Every other month counts months across the year end.'
		);
	}

	@IsTest
	static void incompletePatternsHaveNoDays() {
		// runs-as: deploying user (pure logic: works out dates in memory, no DML or SOQL)
		Date fromDay = day(2026, 1, 1);
		Date untilDay = day(2026, 12, 31);

		Assert.isTrue(Recurrence.monthlyOnDay(fromDay, null, 1, 0).dates(fromDay, untilDay).isEmpty(), 'Day 0.');
		Assert.isTrue(Recurrence.monthlyOnDay(fromDay, null, 1, 32).dates(fromDay, untilDay).isEmpty(), 'Day 32.');
		Assert.isTrue(
			Recurrence.monthlyOnWeekday(fromDay, null, 1, 6, MONDAY).dates(fromDay, untilDay).isEmpty(),
			'There is no sixth Monday.'
		);
		Assert.isTrue(
			Recurrence.monthlyOnWeekday(fromDay, null, 1, 1, null).dates(fromDay, untilDay).isEmpty(),
			'No weekday.'
		);
		Assert.isTrue(Recurrence.daily(null, null, 1).dates(fromDay, untilDay).isEmpty(), 'No Start Date.');
		Assert.isTrue(Recurrence.daily(fromDay, null, 1).dates(null, untilDay).isEmpty(), 'No window start.');
		Assert.isTrue(Recurrence.daily(fromDay, null, 1).dates(fromDay, null).isEmpty(), 'No window end.');
	}

	@IsTest
	static void theWindowAHorizonRunFills() {
		// runs-as: deploying user (pure logic: works out dates in memory, no DML or SOQL)
		Date today = day(2026, 3, 2);

		Assert.areEqual(today, Recurrence.firstDayToFill(today, day(2026, 2, 1), null), 'From today.');
		Assert.areEqual(
			day(2026, 3, 10),
			Recurrence.firstDayToFill(today, day(2026, 3, 10), null),
			'From a later Start Date.'
		);
		Assert.areEqual(
			day(2026, 3, 21),
			Recurrence.firstDayToFill(today, day(2026, 3, 10), day(2026, 3, 20)),
			'From the day after Created Through.'
		);
		Assert.areEqual(
			today,
			Recurrence.firstDayToFill(today, null, day(2026, 2, 20)),
			'A Created Through in the past starts today.'
		);
		Assert.areEqual(day(2026, 4, 27), Recurrence.lastDayToFill(day(2026, 4, 27), null), 'To the horizon.');
		Assert.areEqual(
			day(2026, 4, 1),
			Recurrence.lastDayToFill(day(2026, 4, 27), day(2026, 4, 1)),
			'To a sooner End Date.'
		);
		Assert.areEqual(
			day(2026, 4, 27),
			Recurrence.lastDayToFill(day(2026, 4, 27), day(2026, 6, 1)),
			'A later End Date stops at the horizon.'
		);
	}

	@IsTest
	static void localTimesStayLocalAcrossDaylightSavingChanges() {
		// runs-as: deploying user (pure logic: converts times in memory, no DML or SOQL)
		String newYork = 'America/New_York';
		String london = 'Europe/London';

		Assert.areEqual(
			Datetime.newInstanceGmt(2026, 3, 7, 14, 0, 0),
			Recurrence.localDatetime(day(2026, 3, 7), NINE, newYork),
			'Before the spring change: 9:00 EST is 14:00 GMT.'
		);
		Assert.areEqual(
			Datetime.newInstanceGmt(2026, 3, 8, 13, 0, 0),
			Recurrence.localDatetime(day(2026, 3, 8), NINE, newYork),
			'The day of the spring change: 9:00 EDT is 13:00 GMT.'
		);
		Assert.areEqual(
			Datetime.newInstanceGmt(2026, 11, 1, 14, 0, 0),
			Recurrence.localDatetime(day(2026, 11, 1), NINE, newYork),
			'The day of the autumn change: 9:00 EST.'
		);
		Assert.isNotNull(
			Recurrence.localDatetime(day(2026, 3, 8), Time.newInstance(2, 30, 0, 0), newYork),
			'A time the clocks skip still gives a moment.'
		);

		List<Datetime> moments = Recurrence.daily(day(2026, 3, 27), null, 1)
			.datetimes(day(2026, 3, 27), day(2026, 3, 30), NINE, london);
		Assert.areEqual(4, moments.size(), 'One moment per day.');
		Assert.areEqual(Datetime.newInstanceGmt(2026, 3, 28, 9, 0, 0), moments[1], 'Saturday: 9:00 GMT.');
		Assert.areEqual(Datetime.newInstanceGmt(2026, 3, 29, 8, 0, 0), moments[2], 'Sunday: 9:00 BST is 8:00 GMT.');
		for (Datetime moment : moments) {
			Assert.areEqual('09:00', moment.format('HH:mm', london), 'Every day starts at 9:00 London time.');
		}

		Assert.areEqual(
			day(2026, 3, 7),
			Recurrence.localDate(Datetime.newInstanceGmt(2026, 3, 8, 3, 0, 0), newYork),
			'3:00 GMT on 8 March is still 7 March in New York.'
		);
	}
}
