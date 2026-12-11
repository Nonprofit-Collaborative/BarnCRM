/**
 * Repeating sessions (modules-24):
 * which days a schedule falls on, the run that creates its sessions up to the horizon, and
 * Remove Future Sessions.
 *
 * A run locks its schedules first, creates the days after Created Through (or
 * from today or Start Date, if later) up to the horizon and End Date, skips a day that already
 * has a session of the schedule or of the same service and cohort (or that another schedule
 * took earlier in the same run), and moves Created Through
 * forward. Sessions are a date and a local time, so no time zone applies. Editing or ending a
 * schedule never deletes a session; only Remove Future Sessions does, after a confirm.
 *
 *
 * Sessions are created and removed in user mode. Created Through is read only in every
 * permission set, so the run writes it in system mode: it is the schedule's own bookkeeping.
 */
public with sharing class SessionScheduleService {
	public static final String MODULE_NAME = 'Programs';
	private static Integer horizonWeeks;

	/** Set by tests so a run does not depend on the real date. */
	@TestVisible
	private static Date todayOverride;

	/** Whether Programs is turned off in Module Manager, when nothing here runs. */
	public static Boolean isTurnedOff() {
		return ModuleManagerService.turnedOff().contains(MODULE_NAME.toLowerCase());
	}

	public static Date today() {
		return todayOverride == null ? Date.today() : todayOverride;
	}

	/** How far ahead an active schedule keeps sessions: Weeks Ahead to Create Sessions, 1 to 26. */
	public static Integer horizonWeeks() {
		if (horizonWeeks == null) {
			horizonWeeks = ModuleSettings.integerValue('Programs_Session_Horizon_Weeks');
		}
		return horizonWeeks;
	}

	/** The last day a run fills: the horizon, or End Date when sooner. */
	public static Date lastDay(Session_Schedule__c schedule) {
		return Recurrence.lastDayToFill(today().addDays(7 * horizonWeeks()), schedule.End_Date__c);
	}

	/**
	 * Creates the sessions these schedules are missing up to the horizon and returns how
	 * many it created. Inactive schedules create nothing.
	 */
	public static Integer run(Set<Id> scheduleIds) {
		if (scheduleIds == null || scheduleIds.isEmpty() || isTurnedOff()) {
			return 0;
		}
		List<Session_Schedule__c> schedules = SessionScheduleSelector.lockForRun(scheduleIds);
		Map<Id, List<Date>> planned = missingDays(schedules);
		List<Session__c> created = new List<Session__c>();
		List<Session_Schedule__c> bookkeeping = new List<Session_Schedule__c>();
		for (Session_Schedule__c schedule : schedules) {
			if (!planned.containsKey(schedule.Id)) {
				continue;
			}
			for (Date day : planned.get(schedule.Id)) {
				created.add(newSession(schedule, day));
			}
			bookkeeping.add(new Session_Schedule__c(Id = schedule.Id, Created_Through__c = lastDay(schedule)));
		}
		if (!created.isEmpty()) {
			insert as user created;
		}
		if (!bookkeeping.isEmpty()) {
			// System mode: Created Through is read only in every permission set.
			update as system bookkeeping;
		}
		return created.size();
	}

	/**
	 * Per active schedule with days left to fill, the days a run would create now, skipping the
	 * days already taken. A schedule with nothing to fill has no entry.
	 */
	public static Map<Id, List<Date>> missingDays(List<Session_Schedule__c> schedules) {
		Map<Id, List<Date>> missing = new Map<Id, List<Date>>();
		Map<Id, Date> fromDays = new Map<Id, Date>();
		Set<Id> serviceIds = new Set<Id>();
		for (Session_Schedule__c schedule : schedules) {
			Date fromDay = firstDay(schedule);
			if (schedule.Active__c == true && fromDay <= lastDay(schedule)) {
				fromDays.put(schedule.Id, fromDay);
				serviceIds.add(schedule.Service__c);
			}
		}
		if (fromDays.isEmpty()) {
			return missing;
		}
		List<Session__c> existing = SessionScheduleSelector.sessionsFrom(fromDays.keySet(), serviceIds, today());
		// Days a schedule earlier in this run claims for its service and cohort, so two schedules
		// for the same group never both create one.
		Set<String> claimed = new Set<String>();
		for (Session_Schedule__c schedule : schedules) {
			if (!fromDays.containsKey(schedule.Id)) {
				continue;
			}
			Set<Date> taken = new Set<Date>();
			for (Session__c session : existing) {
				Boolean own = session.Session_Schedule__c == schedule.Id;
				Boolean sameGroup =
					session.Service__c == schedule.Service__c &&
					session.Cohort__c == schedule.Cohort__c &&
					session.Status__c != SessionAttendance.CANCELLED;
				if (own || sameGroup) {
					taken.add(session.Session_Date__c);
				}
			}
			List<Date> days = new List<Date>();
			for (Date day : sessionDays(schedule, fromDays.get(schedule.Id), lastDay(schedule))) {
				String key = schedule.Service__c + '|' + schedule.Cohort__c + '|' + day;
				if (!taken.contains(day) && claimed.add(key)) {
					days.add(day);
				}
			}
			missing.put(schedule.Id, days);
		}
		return missing;
	}

	/**
	 * The days from `fromDay` to `untilDay`, both included, that are session days: the weekday
	 * is chosen, the day is within Start Date and End Date, and the whole weeks between the
	 * Monday of Start Date's week and the Monday of its own divide by Repeat Every (the Core
	 * `Recurrence` weekly pattern). Dates only: no time zone applies.
	 */
	public static List<Date> sessionDays(Session_Schedule__c schedule, Date fromDay, Date untilDay) {
		return Recurrence.weekly(
				schedule.Start_Date__c,
				schedule.End_Date__c,
				schedule.Every_N_Weeks__c?.intValue(),
				Recurrence.weekdays(schedule.Weekdays__c)
			)
			.dates(fromDay, untilDay);
	}

	/**
	 * Deletes the schedule's Scheduled sessions after today with no service delivery, in
	 * user mode, then sets Created Through to today and runs the schedule, which recreates those
	 * days from its current pattern when it is active. Returns how many it deleted.
	 */
	public static Integer removeFutureSessions(Id scheduleId) {
		List<Session__c> removable = SessionScheduleSelector.removableAfter(scheduleId, today());
		if (!removable.isEmpty()) {
			delete as user removable;
		}
		// System mode: Created Through is read only in every permission set.
		update as system new Session_Schedule__c(Id = scheduleId, Created_Through__c = today());
		run(new Set<Id>{ scheduleId });
		return removable.size();
	}

	/** Monday to Sunday names, from the panel's JavaScript weekday numbers (0 is Sunday). */
	public static String weekdayNames(List<String> jsWeekdays) {
		List<String> names = new List<String>();
		for (Integer index = 0; index < Recurrence.WEEKDAY_NAMES.size(); index++) {
			if (jsWeekdays != null && jsWeekdays.contains(String.valueOf(Math.mod(index + 1, 7)))) {
				names.add(Recurrence.WEEKDAY_NAMES[index]);
			}
		}
		return String.join(names, ';');
	}

	private static Date firstDay(Session_Schedule__c schedule) {
		return Recurrence.firstDayToFill(today(), schedule.Start_Date__c, schedule.Created_Through__c);
	}

	private static Session__c newSession(Session_Schedule__c schedule, Date day) {
		return new Session__c(
			Name = SessionScheduleController.sessionName(schedule.Service__r?.Name, day),
			Service__c = schedule.Service__c,
			Cohort__c = schedule.Cohort__c,
			Session_Schedule__c = schedule.Id,
			Session_Date__c = day,
			Start_Time__c = schedule.Start_Time__c,
			End_Time__c = schedule.End_Time__c,
			Status__c = SessionAttendance.SCHEDULED
		);
	}
}
