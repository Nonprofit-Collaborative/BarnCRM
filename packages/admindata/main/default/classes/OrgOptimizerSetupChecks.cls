/**
 * Org Optimizer's unused setup checks, shown as Org Checkup findings
 * (`OrgOptimizerHealthCheckExtension`, admin guide health-check.md): setup that nobody seems to
 * use any more, so an administrator can decide whether to tidy it up. Users who have not logged
 * in for 90 days, permission sets with nobody assigned, reports not run for a year, email
 * templates never used, and scheduled jobs owned by inactive users.
 *
 * Read only: it changes nothing and links each finding to its Setup page. Asked only for a
 * viewer who may manage settings (the extension checks). Every query is dynamic and runs in user
 * mode, so an org that hides one of these objects from the person, or lacks one, reports that
 * check as "could not check" instead of failing the others.
 *
 * The technical debt checks run here too: Apex classes, Apex triggers and flows saved on an API
 * version older than the Old API Version setting, flows with no description, and flows with no
 * active version. Only what a user-mode SOQL query can read: ApexClass, ApexTrigger and
 * FlowDefinitionView. Validation rules, workflow rules, process builders, Lightning and
 * Visualforce components and anything else that needs the Tooling API are not covered.
 */
public with sharing class OrgOptimizerSetupChecks {
	/** The most rows read per check; above it the finding says "more than". */
	@TestVisible
	private static final Integer COUNT_CAP = 1000;
	/** How many names each check shows as examples. */
	private static final Integer EXAMPLES = 5;
	/**
	 * A user who has not logged in for this many days counts as inactive: BarnCRM Settings
	 * `Unused_Login_Days__c`, empty reads as the default, held between the bounds.
	 */
	public static final Integer DEFAULT_LOGIN_DAYS = 90;
	public static final Integer MIN_LOGIN_DAYS = 30;
	public static final Integer MAX_LOGIN_DAYS = 365;
	/** A report not run for this many days counts as stale: `Unused_Report_Days__c`, likewise. */
	public static final Integer DEFAULT_REPORT_DAYS = 365;
	public static final Integer MIN_REPORT_DAYS = 90;
	public static final Integer MAX_REPORT_DAYS = 1095;
	/**
	 * Apex, triggers and flows saved on an API version below this are listed as technical debt:
	 * `Old_Api_Version__c`, empty reads as the default, held between the bounds.
	 */
	public static final Integer DEFAULT_API_VERSION = 50;
	public static final Integer MIN_API_VERSION = 21;
	public static final Integer MAX_API_VERSION = 80;
	/** The two kinds of check: unused setup, and technical debt. */
	public static final String KIND_UNUSED = 'unused';
	public static final String KIND_DEBT = 'debt';
	/** Templates and flows younger than this are left out: they may be new work. */
	private static final Integer NEW_DAYS = 90;

	/**
	 * The `NamespacePrefix` of what the organization made: always null in an org that installs
	 * BarnCRM. A test in the namespace's own org sets it to that namespace, which Salesforce
	 * gives everything made there, the test's own records included.
	 */
	@TestVisible
	private static String orgMadeNamespace;
	/** A check key whose query is made to fail, to test "could not check". */
	@TestVisible
	private static String failCheck;

	/** One check's result. */
	public class Finding {
		public String key;
		/** Unused setup or technical debt. */
		public String kind = KIND_UNUSED;
		public Integer count;
		/** True when the count stopped at the cap. */
		public Boolean moreThan = false;
		/** True when the query could not run; count is then null. */
		public Boolean failed = false;
		public List<String> examples = new List<String>();
		public String setupUrl;
	}

	/** Every check's result, with the thresholds the titles name. */
	public class Result {
		public List<Finding> findings = new List<Finding>();
		public Integer countCap = COUNT_CAP;
		public Integer loginDays = loginDays();
		public Integer reportDays = reportDays();
		/** API versions below this are listed as technical debt. */
		public Integer apiVersion = apiVersion();
	}

	private class Check {
		String key;
		String soql;
		/** The field that names a row; a dotted name reads through one relationship. */
		String nameField;
		String setupUrl;
		String kind = KIND_UNUSED;

		/** Lists the check as technical debt. */
		Check debt() {
			this.kind = KIND_DEBT;
			return this;
		}

		Check(String key, String soql, String nameField, String setupUrl) {
			this.key = key;
			this.soql = soql;
			this.nameField = nameField;
			this.setupUrl = setupUrl;
		}
	}

	/**
	 * Runs every check. A check reached when Org Checkup is near this transaction's limits is
	 * reported as "could not check" rather than run.
	 */
	public static Result run() {
		Datetime now = Datetime.now();
		Result result = new Result();
		Map<String, Object> binds = new Map<String, Object>{
			'loginCutoff' => now.addDays(-result.loginDays),
			'reportCutoff' => now.addDays(-result.reportDays),
			'newCutoff' => now.addDays(-NEW_DAYS),
			'oldApi' => Decimal.valueOf(result.apiVersion),
			'readUpTo' => COUNT_CAP + 1,
			'orgMade' => orgMadeNamespace
		};
		for (Check check : checks()) {
			result.findings.add(HealthCheckService.nearLimits() ? notRun(check) : run(check, binds));
		}
		result.findings.add(OrgOptimizerObjectChecks.nearFieldLimit());
		result.findings.add(OrgOptimizerObjectChecks.unusedRecordTypes());
		return result;
	}

	private static List<Check> checks() {
		return new List<Check>{
			new Check(
				'inactiveUsers',
				'SELECT Name FROM User WHERE IsActive = true AND UserType = \'Standard\'' +
				' AND (LastLoginDate = null OR LastLoginDate < :loginCutoff) ORDER BY Name',
				'Name',
				'/lightning/setup/ManageUsers/home'
			),
			new Check(
				'unassignedPermissionSets',
				'SELECT Label FROM PermissionSet WHERE IsOwnedByProfile = false AND IsCustom = true' +
					' AND NamespacePrefix = :orgMade AND Type = \'Regular\'' +
					' AND Id NOT IN (SELECT PermissionSetId FROM PermissionSetAssignment)' +
					// A set inside a permission set group is assigned through the group.
					' AND Id NOT IN (SELECT PermissionSetId FROM PermissionSetGroupComponent) ORDER BY Label',
				'Label',
				'/lightning/setup/PermSets/home'
			),
			new Check(
				'staleReports',
				'SELECT Name FROM Report WHERE NamespacePrefix = :orgMade' +
				' AND (LastRunDate = null OR LastRunDate < :reportCutoff) ORDER BY Name',
				'Name',
				'/lightning/o/Report/home'
			),
			new Check(
				'unusedEmailTemplates',
				'SELECT Name FROM EmailTemplate WHERE NamespacePrefix = :orgMade' +
				' AND (TimesUsed = null OR TimesUsed = 0) AND CreatedDate < :newCutoff ORDER BY Name',
				'Name',
				'/lightning/setup/CommunicationTemplatesEmail/home'
			),
			new Check(
					'inactiveFlows',
					'SELECT Label FROM FlowDefinitionView WHERE IsActive = false' +
					' AND NamespacePrefix = :orgMade AND LastModifiedDate < :newCutoff ORDER BY Label',
					'Label',
					'/lightning/setup/Flows/home'
				)
				.debt(),
			new Check(
					'apexOldApi',
					'SELECT Name FROM ApexClass WHERE NamespacePrefix = :orgMade AND Status = \'Active\'' +
					' AND ApiVersion < :oldApi ORDER BY Name',
					'Name',
					'/lightning/setup/ApexClasses/home'
				)
				.debt(),
			new Check(
					'triggersOldApi',
					'SELECT Name FROM ApexTrigger WHERE NamespacePrefix = :orgMade AND Status = \'Active\'' +
					' AND ApiVersion < :oldApi ORDER BY Name',
					'Name',
					'/lightning/setup/ApexTriggers/home'
				)
				.debt(),
			new Check(
					'flowsOldApi',
					'SELECT Label FROM FlowDefinitionView WHERE NamespacePrefix = :orgMade' +
					' AND ApiVersion < :oldApi ORDER BY Label',
					'Label',
					'/lightning/setup/Flows/home'
				)
				.debt(),
			new Check(
					'flowsNoDescription',
					'SELECT Label FROM FlowDefinitionView WHERE NamespacePrefix = :orgMade' +
					' AND IsActive = true AND Description = null ORDER BY Label',
					'Label',
					'/lightning/setup/Flows/home'
				)
				.debt(),
			new Check(
				'jobsOfInactiveUsers',
				'SELECT CronJobDetail.Name FROM CronTrigger' +
					' WHERE State NOT IN (\'DELETED\', \'COMPLETE\')' +
					' AND OwnerId IN (SELECT Id FROM User WHERE IsActive = false)' +
					' ORDER BY CronJobDetail.Name',
				'CronJobDetail.Name',
				'/lightning/setup/ScheduledJobs/home'
			)
		};
	}

	private static Finding run(Check check, Map<String, Object> binds) {
		Finding finding = notRun(check);
		try {
			String soql = check.key == failCheck ? check.soql + ' BROKEN' : check.soql;
			List<SObject> rows = Database.queryWithBinds(soql + ' LIMIT :readUpTo', binds, AccessLevel.USER_MODE);
			finding.failed = false;
			finding.moreThan = rows.size() > COUNT_CAP;
			finding.count = Math.min(rows.size(), COUNT_CAP);
			for (Integer index = 0; index < Math.min(rows.size(), EXAMPLES); index++) {
				finding.examples.add(nameOf(rows[index], check.nameField));
			}
		} catch (Exception caught) {
			// One check that cannot run (no access, or an object this org lacks) must not hide
			// the others; it is listed as "could not check".
			finding = notRun(check);
		}
		return finding;
	}

	/** A check that did not run, listed as "could not check". */
	private static Finding notRun(Check check) {
		Finding finding = new Finding();
		finding.key = check.key;
		finding.setupUrl = check.setupUrl;
		finding.kind = check.kind;
		finding.failed = true;
		return finding;
	}

	/** Days without a login before an active user is listed, from BarnCRM Settings. */
	public static Integer loginDays() {
		return bounded('Unused_Login_Days__c', DEFAULT_LOGIN_DAYS, MIN_LOGIN_DAYS, MAX_LOGIN_DAYS);
	}

	/** Days without a run before a report is listed, from BarnCRM Settings. */
	public static Integer reportDays() {
		return bounded('Unused_Report_Days__c', DEFAULT_REPORT_DAYS, MIN_REPORT_DAYS, MAX_REPORT_DAYS);
	}

	/** The API version below which Apex, triggers and flows are listed, from BarnCRM Settings. */
	public static Integer apiVersion() {
		return bounded('Old_Api_Version__c', DEFAULT_API_VERSION, MIN_API_VERSION, MAX_API_VERSION);
	}

	/** A number setting: empty or unreadable reads as the default, out of range as the nearest end. */
	private static Integer bounded(String key, Integer fallback, Integer minimum, Integer maximum) {
		return DataJobs.wholeNumberSetting(key, fallback, minimum, maximum);
	}

	private static String nameOf(SObject row, String field) {
		if (field.contains('.')) {
			SObject parent = row.getSObject(field.substringBefore('.'));
			return parent == null ? null : String.valueOf(parent.get(field.substringAfter('.')));
		}
		return String.valueOf(row.get(field));
	}
}
