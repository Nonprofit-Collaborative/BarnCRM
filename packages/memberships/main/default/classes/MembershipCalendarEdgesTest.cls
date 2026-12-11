/**
 * Membership terms at the calendar edges: a term that starts or ends at the turn of the year,
 * the last day of February in a leap year and a common one, and grace and lapse across
 * 1 January. Each test fixes its own dates, so none depends on the day it runs. A person in
 * another time zone is covered by MembershipRenewalsTest and MembershipPaymentsTest.
 */
@IsTest(testFor='ApexClass:MembershipService, ApexClass:MembershipRenewals, ApexClass:MembershipTermHandler')
private class MembershipCalendarEdgesTest {
	private static final String ADMIN = 'Memberships_Admin';

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(ADMIN);
	}

	private static Membership_Level__c months(Integer termMonths) {
		return new Membership_Level__c(Name = termMonths + ' months', Dues__c = 50, Term_Months__c = termMonths);
	}

	private static Contact person(String lastName) {
		Contact person = TestDataFactory.person(new Contact(LastName = lastName));
		insert as user person;
		return person;
	}

	private static Membership_Term__c reread(Id termId) {
		return [
			SELECT Id, Status__c, Start_Date__c, End_Date__c
			FROM Membership_Term__c
			WHERE Id = :termId
			WITH USER_MODE
		];
	}

	@IsTest
	static void aYearlyTermEndsTheDayBeforeItsAnniversaryAcrossTheYearEnd() {
		// runs-as: deploying user (pure logic: date arithmetic on an unsaved level, no DML or SOQL)
		Membership_Level__c yearly = months(12);
		Assert.areEqual(
			Date.newInstance(2027, 12, 30),
			MembershipService.endOf(Date.newInstance(2026, 12, 31), yearly),
			'From 31 December 2026, the last day is 30 December 2027.'
		);
		Assert.areEqual(
			Date.newInstance(2027, 12, 31),
			MembershipService.endOf(Date.newInstance(2027, 1, 1), yearly),
			'From 1 January 2027, the last day is 31 December 2027.'
		);
		Assert.areEqual(
			Date.newInstance(2027, 12, 31),
			MembershipService.endOf(Date.newInstance(2027, 12, 1), months(1)),
			'A one month term from 1 December ends on 31 December.'
		);
	}

	@IsTest
	static void aTermThatEndsInFebruaryEndsOnItsLastDay() {
		// runs-as: deploying user (pure logic: date arithmetic on an unsaved level, no DML or SOQL)
		Assert.areEqual(
			Date.newInstance(2028, 2, 29),
			MembershipService.endOf(Date.newInstance(2027, 3, 1), months(12)),
			'From 1 March 2027 the year ends on 29 February 2028, a leap year.'
		);
		Assert.areEqual(
			Date.newInstance(2027, 2, 28),
			MembershipService.endOf(Date.newInstance(2026, 3, 1), months(12)),
			'From 1 March 2026 the year ends on 28 February 2027, a common year.'
		);
		Assert.areEqual(
			Date.newInstance(2028, 2, 29),
			MembershipService.endOf(Date.newInstance(2028, 2, 1), months(1)),
			'A one month term from 1 February 2028 holds all 29 days.'
		);
		Assert.areEqual(
			Date.newInstance(2027, 2, 28),
			MembershipService.endOf(Date.newInstance(2027, 2, 1), months(1)),
			'A one month term from 1 February 2027 holds 28.'
		);
	}

	@IsTest
	static void aTermFromAMonthEndEndsOnTheLastDayOfAShorterMonth() {
		// runs-as: deploying user (pure logic: date arithmetic on an unsaved level, no DML or SOQL)
		// 29 Feb 2028 + 12 months lands on 28 Feb 2029 (no 29th), so the term ends that day.
		Assert.areEqual(
			Date.newInstance(2029, 2, 28),
			MembershipService.endOf(Date.newInstance(2028, 2, 29), months(12)),
			'A year from 29 February 2028 ends on 28 February 2029.'
		);
		// 31 Jan 2027 + 1 month lands on 28 Feb 2027 (no 31st), so the term ends that day.
		Assert.areEqual(
			Date.newInstance(2027, 2, 28),
			MembershipService.endOf(Date.newInstance(2027, 1, 31), months(1)),
			'A month from 31 January 2027 ends on 28 February 2027.'
		);
		// 31 Jan 2027 + 12 months lands on 31 Jan 2028, which exists: the day before, as usual.
		Assert.areEqual(
			Date.newInstance(2028, 1, 30),
			MembershipService.endOf(Date.newInstance(2027, 1, 31), months(12)),
			'A year from 31 January 2027 ends on 30 January 2028.'
		);
	}

	@IsTest
	static void aRenewalOnNewYearsEveStartsOnNewYearsDay() {
		System.runAs(TestUsers.adminWith(ADMIN)) {
			MembershipService.todayOverride = Date.newInstance(2026, 12, 31);
			Membership_Level__c yearly = months(12);
			insert as user yearly;
			Membership_Term__c current = new Membership_Term__c(
				Level__c = yearly.Id,
				Contact__c = person('Zzmem Newyear').Id,
				Status__c = 'Current',
				Start_Date__c = Date.newInstance(2026, 1, 1)
			);
			insert as user current;
			Assert.areEqual(Date.newInstance(2026, 12, 31), reread(current.Id).End_Date__c, 'The term ends today.');

			Membership_Term__c next = MembershipService.renew(
				new List<MembershipService.Renewal>{ new MembershipService.Renewal(current.Id) },
				false
			)[0];

			Assert.areEqual(Date.newInstance(2027, 1, 1), next.Start_Date__c, 'The next term starts on 1 January.');
			Assert.areEqual(Date.newInstance(2027, 12, 31), next.End_Date__c, 'And runs the whole of 2027.');
		}
	}

	@IsTest
	static void graceAndLapseCountTheirDaysAcrossTheNewYear() {
		System.runAs(TestUsers.adminWith(ADMIN)) {
			Membership_Level__c yearly = months(12);
			yearly.Grace_Days__c = 30;
			insert as user yearly;
			Membership_Term__c ended = new Membership_Term__c(
				Level__c = yearly.Id,
				Contact__c = person('Zzmem Grace').Id,
				Status__c = 'Current',
				Start_Date__c = Date.newInstance(2026, 1, 1)
			);
			insert as user ended;

			// 31 December 2026 + 30 grace days = 30 January 2027, the last day of grace.
			MembershipService.todayOverride = Date.newInstance(2027, 1, 1);
			MembershipRenewals.lapse();
			Assert.areEqual('Grace', reread(ended.Id).Status__c, 'On 1 January the term is in its grace days.');

			MembershipService.todayOverride = Date.newInstance(2027, 1, 30);
			MembershipRenewals.lapse();
			Assert.areEqual('Grace', reread(ended.Id).Status__c, 'Still in grace on 30 January.');

			MembershipService.todayOverride = Date.newInstance(2027, 1, 31);
			MembershipRenewals.lapse();
			Assert.areEqual('Lapsed', reread(ended.Id).Status__c, 'Lapsed on 31 January.');
		}
	}
}
