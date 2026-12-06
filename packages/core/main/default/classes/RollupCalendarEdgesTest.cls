/**
 * The "this year" and "last year" windows behind the giving totals and dashboards, on the days
 * they turn over: 31 December and 1 January for a calendar fiscal year, and 29 February and
 * 1 March for a fiscal year that starts in March. Today is fixed in every test.
 */
@IsTest(testFor='ApexClass:RollupDateWindow')
private class RollupCalendarEdgesTest {
	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Rollup_Builder_Admin');
	}

	@IsTest
	static void thisYearTurnsOverAtMidnightOnNewYearsEve() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			FiscalYearSelector.setTestStartMonth(1);

			RollupDateWindow.todayOverride = Date.newInstance(2026, 12, 31);
			RollupDateWindow.Window lastDay = RollupDateWindow.windowFor(0);
			RollupDateWindow.Window yearBefore = RollupDateWindow.windowFor(-1);
			RollupDateWindow.todayOverride = Date.newInstance(2027, 1, 1);
			RollupDateWindow.Window firstDay = RollupDateWindow.windowFor(0);
			RollupDateWindow.Window justEnded = RollupDateWindow.windowFor(-1);

			Assert.areEqual(Date.newInstance(2026, 1, 1), lastDay.startInclusive, 'On 31 December this year is 2026.');
			Assert.areEqual(Date.newInstance(2027, 1, 1), lastDay.endExclusive, 'Up to, not including, 1 January.');
			Assert.areEqual(Date.newInstance(2025, 1, 1), yearBefore.startInclusive, 'Last year is 2025.');
			Assert.areEqual(Date.newInstance(2027, 1, 1), firstDay.startInclusive, 'On 1 January this year is 2027.');
			Assert.areEqual(Date.newInstance(2028, 1, 1), firstDay.endExclusive, 'Through 31 December 2027.');
			Assert.areEqual(Date.newInstance(2026, 1, 1), justEnded.startInclusive, 'And last year is now 2026.');
		}
	}

	@IsTest
	static void theLeapDayBelongsToTheFiscalYearThatEndsWithFebruary() {
		System.runAs(TestUsers.adminWith('Rollup_Builder_Admin')) {
			FiscalYearSelector.setTestStartMonth(3);

			RollupDateWindow.todayOverride = Date.newInstance(2028, 2, 29);
			RollupDateWindow.Window leapDay = RollupDateWindow.windowFor(0);
			RollupDateWindow.todayOverride = Date.newInstance(2028, 3, 1);
			RollupDateWindow.Window nextDay = RollupDateWindow.windowFor(0);
			RollupDateWindow.todayOverride = Date.newInstance(2027, 2, 28);
			RollupDateWindow.Window commonYear = RollupDateWindow.windowFor(0);

			Assert.areEqual(
				Date.newInstance(2027, 3, 1),
				leapDay.startInclusive,
				'29 February 2028 is in the year that began 1 March 2027.'
			);
			Assert.areEqual(Date.newInstance(2028, 3, 1), leapDay.endExclusive, 'Which ends after 29 February.');
			Assert.areEqual(Date.newInstance(2028, 3, 1), nextDay.startInclusive, '1 March starts the next year.');
			Assert.areEqual(
				Date.newInstance(2026, 3, 1),
				commonYear.startInclusive,
				'In a common year the last day is 28 February.'
			);
			Assert.areEqual(Date.newInstance(2027, 3, 1), commonYear.endExclusive, 'Ending before 1 March.');
		}
	}
}
