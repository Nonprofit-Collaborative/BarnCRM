/**
 * How people belong to a household, next to whatever else is installed. Detection reads the
 * org (Nonprofit Cloud, NPSP, Person Accounts) and proposes the way of belonging while nobody
 * has chosen one; an administrator's choice is never overwritten.
 *
 * Every write goes through SettingsService so that it is cached, invalidated, and audited
 * the same way as every other setting.
 */
public with sharing class CoexistenceService {
	/** What detection found, as `OrgShapeDetector.recommendedCoexistenceMode` names it. */
	public static final String MODE_STANDALONE = 'Standalone';
	public static final String MODE_NPSP = 'NPSP';
	public static final String MODE_NONPROFIT_CLOUD = 'NonprofitCloud';

	public static final String MEMBERSHIP_CONTACT = 'Contact';
	public static final String MEMBERSHIP_JUNCTION = 'Junction';

	public static final String KEY_MEMBERSHIP_MODE = 'Household_Membership_Mode__c';

	/**
	 * How household membership is stored, defaulting to contact mode when unset.
	 */
	public static String getMembershipMode() {
		String mode = SettingsService.coreText('Household_Membership_Mode__c');
		return String.isBlank(mode) ? MEMBERSHIP_CONTACT : mode;
	}

	/**
	 * Whether somebody has chosen how people belong to a household. Blank is the shipped
	 * default, read as contact mode, and it is the only state detection is allowed to change.
	 */
	public static Boolean membershipModeChosen() {
		return String.isNotBlank(SettingsService.coreText('Household_Membership_Mode__c'));
	}

	/**
	 * Proposes the way of belonging from detection, but only while nobody has chosen one: the
	 * flexible way (the junction) in a Nonprofit Cloud org or any org with Person Accounts,
	 * where the person is an account and the simple way cannot express a household. Otherwise
	 * nothing is written, because a blank already reads as the simple way. An administrator
	 * who already chose keeps the choice, and Org Checkup says so if people stored as accounts
	 * appear. Returns the way of belonging in force afterward.
	 */
	public static String applyDetectedMembershipIfUnset() {
		if (membershipModeChosen()) {
			return getMembershipMode();
		}
		if (membershipDetectionWouldChoose() == MEMBERSHIP_JUNCTION) {
			save(new Map<String, Object>{ KEY_MEMBERSHIP_MODE => MEMBERSHIP_JUNCTION });
			return MEMBERSHIP_JUNCTION;
		}
		return MEMBERSHIP_CONTACT;
	}

	/**
	 * The way of belonging detection would write while nobody has chosen one: the junction
	 * when detection finds Nonprofit Cloud or Person Accounts, else the simple way, which a
	 * blank already means. The console offers to keep a shown membership default only when
	 * this agrees with it, so a one-click keep never pins a value detection would have changed.
	 */
	public static String membershipDetectionWouldChoose() {
		Boolean junction =
			MODE_NONPROFIT_CLOUD.equals(OrgShapeDetector.recommendedCoexistenceMode()) || hasPersonAccounts();
		return junction ? MEMBERSHIP_JUNCTION : MEMBERSHIP_CONTACT;
	}

	private static Boolean hasPersonAccounts() {
		try {
			OrgShapeDetector.OrgShape shape = OrgShapeDetector.detect();
			return shape != null && shape.hasPersonAccounts == true;
		} catch (Exception e) {
			ErrorLogger.log(e, 'BarnCRM household membership');
			return false;
		}
	}

	/**
	 * Move household membership to the junction, which is what Person Accounts require.
	 * Existing households are not touched: this changes how the next one is built. Refused,
	 * with the reason, when people are linked straight to a household and would be stranded.
	 */
	public static void applyJunctionMembership() {
		save(new Map<String, Object>{ KEY_MEMBERSHIP_MODE => MEMBERSHIP_JUNCTION });
	}

	/**
	 * One save for every write here. A settings write the service refuses, including the
	 * membership guard below, comes back as this class's own exception so that the Org
	 * Checkup fix paths show the person the reason rather than a generic failure.
	 */
	private static void save(Map<String, Object> values) {
		try {
			SettingsService.saveValues(values);
		} catch (SettingsService.SettingsException refused) {
			throw new CoexistenceException(refused.getMessage());
		}
	}

	/**
	 * Why a change of how people belong to a household must not happen, or null when it may.
	 * SettingsService asks this on every write of the membership mode, whoever is writing.
	 *
	 * There is no migration between the two ways of belonging. Moving to the simple way
	 * hides every membership record: the next upkeep counts those households as empty,
	 * renames them, and deletes them if that setting is on. Moving to the flexible way
	 * strands every person linked straight to a household account, because automatic
	 * creation leaves such a person alone and the flexible way reads only membership
	 * records. Either switch is allowed only while there is nobody to strand, which is what
	 * a fresh org looks like, and what an org that has never used the other way looks like.
	 */
	public static String membershipChangeRefusal(String fromMode, String toMode) {
		String current = String.isBlank(fromMode) ? MEMBERSHIP_CONTACT : fromMode;
		String wanted = String.isBlank(toMode) ? MEMBERSHIP_CONTACT : toMode;
		if (current.equals(wanted)) {
			return null;
		}
		if (MEMBERSHIP_CONTACT.equals(wanted)) {
			Integer hidden = countPeopleWithMembershipRecords();
			return hidden == 0
				? null
				: String.format(
						BarnHelp.text('Core', 'Core_Coexistence_SwitchToContactRefused'),
						new List<Object>{ shownCount(hidden) }
				  );
		}
		Integer stranded = countPeopleLinkedWithoutMembershipRecords();
		return stranded == 0
			? null
			: String.format(
					BarnHelp.text('Core', 'Core_Coexistence_SwitchToJunctionRefused'),
					new List<Object>{ shownCount(stranded) }
			  );
	}

	/**
	 * The two membership counts stop one above this. Every row a COUNT() matches counts toward
	 * the 50,000 query row limit, which cannot be caught, so an uncapped count would fail the
	 * setting's save and Org Checkup in a large org instead of refusing or reporting.
	 */
	public static final Integer COUNT_CAP = 10000;
	private static final Integer COUNT_LIMIT = COUNT_CAP + 1;

	/**
	 * A membership count as the person reads it: the number, or "More than 10,000" past the cap.
	 *
	 * @param count a count from `countPeopleWithMembershipRecords` or
	 *        `countPeopleLinkedWithoutMembershipRecords`
	 */
	public static String shownCount(Integer count) {
		if (count != null && count > COUNT_CAP) {
			return String.format(System.Label.Core_HealthCheck_OrphansMoreThan, new List<Object>{ COUNT_CAP.format() });
		}
		return String.valueOf(count);
	}

	/**
	 * The three counts the guard and Org Checkup are built on. They are the whole of the
	 * SOQL in this class, and they run in system mode under the package's system mode rule for the same reason
	 * the empty-household delete guard does: the answer has to describe the org, not the
	 * reader. A count taken with the administrator's own sharing would read zero for rows
	 * they cannot see, the switch would go through, and the rows this guard exists to
	 * protect would be the ones lost. Only a number reaches the person, never a record, and
	 * nothing typed by anybody enters the query.
	 */

	/** People who belong to a household today through a membership record, up to one past `COUNT_CAP`. */
	public static Integer countPeopleWithMembershipRecords() {
		Date today = OrgDate.today();
		return [
			SELECT COUNT()
			FROM Household_Member__c
			WHERE End_Date__c = NULL OR End_Date__c > :today
			WITH SYSTEM_MODE
			LIMIT :COUNT_LIMIT
		];
	}

	/**
	 * People linked straight to a household account, the simple way, with no membership
	 * record joining them to any household, up to one past `COUNT_CAP`. Nobody to count when the
	 * org has no household record type at all.
	 */
	public static Integer countPeopleLinkedWithoutMembershipRecords() {
		Id householdRecordTypeId = HouseholdService.householdRecordTypeId();
		if (householdRecordTypeId == null) {
			return 0;
		}
		return [
			SELECT COUNT()
			FROM Contact
			WHERE
				Account.RecordTypeId = :householdRecordTypeId
				AND Id NOT IN (SELECT Contact__c FROM Household_Member__c WHERE Contact__c != NULL)
			WITH SYSTEM_MODE
			LIMIT :COUNT_LIMIT
		];
	}

	/**
	 * People stored as accounts: accounts of a record type the org describes as a person
	 * type. Zero in any org without Person Accounts, because there is no such record type.
	 * Stops at `cap` when one is given, so that Org Checkup on an org with a great many person
	 * accounts does not count every one of them against the query row limit.
	 */
	public static Integer countPeopleStoredAsAccounts(Integer cap) {
		Set<Id> personTypes = OrgShapeDetector.personRecordTypeIds();
		if (personTypes.isEmpty()) {
			return 0;
		}
		if (cap != null) {
			return [
				SELECT COUNT()
				FROM Account
				WHERE RecordTypeId IN :personTypes
				WITH SYSTEM_MODE
				LIMIT :cap
			];
		}
		return [SELECT COUNT() FROM Account WHERE RecordTypeId IN :personTypes WITH SYSTEM_MODE];
	}

	/** Raised when a household membership write is refused. */
	public class CoexistenceException extends Exception {
	}
}
