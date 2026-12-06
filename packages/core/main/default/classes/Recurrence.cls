/**
 * Repeating dates: the days a repeating pattern falls on between two dates, the window a
 * horizon run fills, and the conversion of a local day and time to a moment in a given time
 * zone. Pure date logic: no queries, no DML, no settings. Each module decides what a day
 * becomes (a shift, a session) and which time zone, if any, applies, and passes the zone in.
 *
 * A pattern repeats daily, weekly on chosen weekdays, or monthly on a day of the month or on
 * the nth weekday, every N days, weeks or months counted from Start Date. It ends on End Date,
 * after a number of occurrences, at either, or never. Weekdays are numbered 0 for Monday to 6
 * for Sunday, whatever the user's locale calls the first day of the week.
 */
@NamespaceAccessible
public with sharing class Recurrence {
	/** Monday first, as the weekday multi-select picklists store them. */
	@NamespaceAccessible
	public static final List<String> WEEKDAY_NAMES = new List<String>{
		'Monday',
		'Tuesday',
		'Wednesday',
		'Thursday',
		'Friday',
		'Saturday',
		'Sunday'
	};
	/** The nth weekday value for the last one in the month. */
	@NamespaceAccessible
	public static final Integer LAST = -1;

	private static final Integer DAILY = 0;
	private static final Integer WEEKLY = 1;
	private static final Integer MONTHLY_ON_DAY = 2;
	private static final Integer MONTHLY_ON_WEEKDAY = 3;
	/** A Monday, from which the weekday of any later date is counted. */
	private static final Date A_MONDAY = Date.newInstance(1900, 1, 1);

	/** Every `everyN` days from Start Date. */
	@NamespaceAccessible
	public static Rule daily(Date startDate, Date endDate, Integer everyN) {
		return new Rule(DAILY, startDate, endDate, everyN, null, null, null);
	}

	/**
	 * On the chosen weekdays of every `everyN`th week: the whole weeks between the Monday of
	 * Start Date's week and the Monday of a day's own week divide by `everyN`. Start Date's week
	 * is the first week, so a chosen weekday before Start Date in that week is not a day.
	 */
	@NamespaceAccessible
	public static Rule weekly(Date startDate, Date endDate, Integer everyN, Set<Integer> weekdays) {
		return new Rule(WEEKLY, startDate, endDate, everyN, weekdays, null, null);
	}

	/**
	 * On day `dayOfMonth` (1 to 31) of every `everyN`th month from Start Date's month; a month
	 * shorter than that day uses its last day (the 31st becomes 30 April and 28 or 29 February).
	 */
	@NamespaceAccessible
	public static Rule monthlyOnDay(Date startDate, Date endDate, Integer everyN, Integer dayOfMonth) {
		return new Rule(MONTHLY_ON_DAY, startDate, endDate, everyN, null, dayOfMonth, null);
	}

	/**
	 * On the `nth` (1 to 5, or `LAST`) `weekday` of every `everyN`th month from Start Date's
	 * month. A month with no fifth such weekday has no day.
	 */
	@NamespaceAccessible
	public static Rule monthlyOnWeekday(Date startDate, Date endDate, Integer everyN, Integer nth, Integer weekday) {
		return new Rule(MONTHLY_ON_WEEKDAY, startDate, endDate, everyN, new Set<Integer>{ weekday }, null, nth);
	}

	/** The weekday numbers of semicolon-separated weekday names, as a multi-select stores them. */
	@NamespaceAccessible
	public static Set<Integer> weekdays(String names) {
		Set<Integer> chosen = new Set<Integer>();
		if (String.isBlank(names)) {
			return chosen;
		}
		for (String part : names.split(';')) {
			Integer index = WEEKDAY_NAMES.indexOf(part.trim());
			if (index >= 0) {
				chosen.add(index);
			}
		}
		return chosen;
	}

	/**
	 * The first day a horizon run fills: today, Start Date or the day after Created Through,
	 * whichever is latest.
	 */
	@NamespaceAccessible
	public static Date firstDayToFill(Date today, Date startDate, Date createdThrough) {
		Date first = latest(today, startDate);
		return createdThrough == null ? first : latest(first, createdThrough.addDays(1));
	}

	/** The last day a horizon run fills: the horizon, or End Date when that is sooner. */
	@NamespaceAccessible
	public static Date lastDayToFill(Date horizon, Date endDate) {
		return endDate != null && endDate < horizon ? endDate : horizon;
	}

	/**
	 * The moment this local day and time is in the time zone `timeZoneId` (for example
	 * `America/New_York`), across daylight saving: 9:00 stays 9:00 local on both sides of a
	 * change. A time the clocks skip (2:30 on the spring change) keeps the first reading.
	 */
	@NamespaceAccessible
	public static Datetime localDatetime(Date day, Time localTime, String timeZoneId) {
		TimeZone zone = TimeZone.getTimeZone(timeZoneId);
		Datetime wallClock = Datetime.newInstanceGmt(day, localTime);
		Integer firstOffset = zone.getOffset(wallClock);
		Datetime guess = wallClock.addSeconds(-firstOffset / 1000);
		Integer secondOffset = zone.getOffset(guess);
		if (secondOffset != firstOffset) {
			Datetime corrected = wallClock.addSeconds(-secondOffset / 1000);
			if (zone.getOffset(corrected) == secondOffset) {
				guess = corrected;
			}
		}
		return guess;
	}

	/** The day this moment falls on in the time zone `timeZoneId`. */
	@NamespaceAccessible
	public static Date localDate(Datetime moment, String timeZoneId) {
		return Date.valueOf(moment.format('yyyy-MM-dd', timeZoneId));
	}

	/** 0 for Monday to 6 for Sunday. */
	private static Integer weekdayIndex(Date day) {
		return Math.mod(A_MONDAY.daysBetween(day), 7);
	}

	private static Date mondayOf(Date day) {
		return day.addDays(-weekdayIndex(day));
	}

	private static Date latest(Date first, Date second) {
		if (first == null) {
			return second;
		}
		return second == null || first > second ? first : second;
	}

	/** One repeating pattern, built by the factory methods above. */
	@NamespaceAccessible
	public class Rule {
		private final Integer kind;
		private final Date startDate;
		private final Date endDate;
		private final Integer everyN;
		private final Set<Integer> chosenWeekdays;
		private final Integer dayOfMonth;
		private final Integer nth;
		private Integer occurrences;

		public Rule(
			Integer kind,
			Date startDate,
			Date endDate,
			Integer everyN,
			Set<Integer> chosenWeekdays,
			Integer dayOfMonth,
			Integer nth
		) {
			this.kind = kind;
			this.startDate = startDate;
			this.endDate = endDate;
			this.everyN = everyN == null || everyN < 1 ? 1 : everyN;
			this.chosenWeekdays = chosenWeekdays == null ? new Set<Integer>() : new Set<Integer>(chosenWeekdays);
			this.chosenWeekdays.remove(null);
			this.dayOfMonth = dayOfMonth;
			this.nth = nth;
		}

		/**
		 * Ends the pattern after `count` days counted from Start Date (End Date still applies
		 * when it comes first); a count below 1 leaves no day. Returns this rule.
		 */
		@NamespaceAccessible
		public Rule endAfter(Integer count) {
			occurrences = count;
			return this;
		}

		/** The days of the pattern from `fromDay` to `untilDay`, both included, in order. */
		@NamespaceAccessible
		public List<Date> dates(Date fromDay, Date untilDay) {
			List<Date> days = new List<Date>();
			if (startDate == null || fromDay == null || untilDay == null || !isComplete()) {
				return days;
			}
			Date lastDay = endDate != null && endDate < untilDay ? endDate : untilDay;
			// A count is counted from Start Date, so a counted pattern walks from there.
			Date day = occurrences == null ? latest(fromDay, startDate) : startDate;
			Integer seen = 0;
			while (day <= lastDay) {
				if (matches(day)) {
					seen++;
					if (occurrences != null && seen > occurrences) {
						break;
					}
					if (day >= fromDay) {
						days.add(day);
					}
				}
				day = day.addDays(1);
			}
			return days;
		}

		/**
		 * The moments of the pattern from `fromDay` to `untilDay`, each day at `localTime` in the
		 * time zone `timeZoneId`.
		 */
		@NamespaceAccessible
		public List<Datetime> datetimes(Date fromDay, Date untilDay, Time localTime, String timeZoneId) {
			List<Datetime> moments = new List<Datetime>();
			for (Date day : dates(fromDay, untilDay)) {
				moments.add(localDatetime(day, localTime, timeZoneId));
			}
			return moments;
		}

		private Boolean isComplete() {
			if (occurrences != null && occurrences < 1) {
				return false;
			}
			if (kind == WEEKLY) {
				return !chosenWeekdays.isEmpty();
			}
			if (kind == MONTHLY_ON_DAY) {
				return dayOfMonth != null && dayOfMonth >= 1 && dayOfMonth <= 31;
			}
			if (kind == MONTHLY_ON_WEEKDAY) {
				return !chosenWeekdays.isEmpty() && nth != null && (nth == LAST || (nth >= 1 && nth <= 5));
			}
			return kind == DAILY;
		}

		private Boolean matches(Date day) {
			if (day < startDate) {
				return false;
			}
			if (kind == DAILY) {
				return Math.mod(startDate.daysBetween(day), everyN) == 0;
			}
			if (kind == WEEKLY) {
				Integer weeks = mondayOf(startDate).daysBetween(mondayOf(day)) / 7;
				return chosenWeekdays.contains(weekdayIndex(day)) && Math.mod(weeks, everyN) == 0;
			}
			Integer months = (day.year() - startDate.year()) * 12 + day.month() - startDate.month();
			if (Math.mod(months, everyN) != 0) {
				return false;
			}
			Integer monthLength = Date.daysInMonth(day.year(), day.month());
			if (kind == MONTHLY_ON_DAY) {
				return day.day() == Math.min(dayOfMonth, monthLength);
			}
			if (!chosenWeekdays.contains(weekdayIndex(day))) {
				return false;
			}
			return nth == LAST ? day.day() + 7 > monthLength : (day.day() - 1) / 7 + 1 == nth;
		}
	}
}
