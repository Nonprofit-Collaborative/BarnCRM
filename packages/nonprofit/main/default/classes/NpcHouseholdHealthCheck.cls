/**
 * The household drift finding for Health Check: Accounts whose Household Model and Nonprofit
 * Cloud household group disagree. `GivingHealthCheckExtension` adds it to Fundraising's
 * findings, so it needs no catalog row of its own.
 *
 * Every native name is text resolved through describe at run time, and every read is in the
 * viewer's access, so without the native object, or without read access to it, only the
 * check that needs no native object runs.
 */
public with sharing class NpcHouseholdHealthCheck {
	public static final String HOUSEHOLD_DRIFT_KEY = 'household_model_drift';

	private static final String GROUP_OBJECT = 'partyrelationshipgroup'; // detection-only: describe key of the native household group
	/** Accounts a native household group of type Household points at. */
	private static final String GROUPED =
		'Id IN (SELECT AccountId FROM PartyRelationshipGroup' + // detection-only: text
		' WHERE Type = \'Household\')';
	private static final Integer DRIFT_MOST = 1000;

	/** Test seam: the Accounts said to carry a native household group, in place of the query. */
	@TestVisible
	private static Set<Id> groupedForTest;

	/** The finding, when there is drift to report; empty otherwise. */
	public static List<HealthCheckService.Finding> findings() {
		List<HealthCheckService.Finding> found = new List<HealthCheckService.Finding>();
		HealthCheckService.Finding drift = householdDrift();
		if (drift != null) {
			found.add(drift);
		}
		return found;
	}

	/**
	 * The household drift report: Accounts whose Household Model and native household group disagree, counted and the
	 * first ten named. A warning that changes nothing; a failed read is reported as such.
	 */
	private static HealthCheckService.Finding householdDrift() {
		if (!HealthCheckService.canManageSettings()) {
			return null;
		}
		try {
			Drift drift = drift(10);
			return drift.count == 0
				? null
				: new HealthCheckService.Finding(
						HOUSEHOLD_DRIFT_KEY,
						BarnHelp.text('Giving', 'Mirror_HealthCheck_HouseholdDriftTitle'),
						BarnHelp.text(
							'Giving',
							'Mirror_HealthCheck_HouseholdDriftDetail',
							new List<Object>{ drift.count, String.join(drift.names, ', ') }
						),
						HealthCheckService.SEVERITY_WARNING,
						HealthCheckService.CATEGORY_SETTINGS
				  );
		} catch (Exception e) {
			return HealthCheckService.checkFailed(HOUSEHOLD_DRIFT_KEY, e);
		}
	}

	/** Accounts whose model and native group disagree: how many, and the first few names. */
	@TestVisible
	private class Drift {
		public Integer count = 0;
		public List<String> names = new List<String>();
	}

	/**
	 * (a) a BarnCRM household with a native household group not marked Converted, (b) marked
	 * Nonprofit Cloud with no native household group, (c) marked Converted but no longer a
	 * BarnCRM household. Read in the viewer's access; (a) and (b) need the native object. At
	 * most 1,000 of each kind are counted.
	 */
	@TestVisible
	private static Drift drift(Integer shown) {
		Drift result = new Drift();
		Map<String, Object> binds = new Map<String, Object>{
			'household' => HouseholdService.householdRecordTypeId(),
			'converted' => HouseholdSelector.MODEL_CONVERTED,
			'pinned' => HouseholdSelector.MODEL_NATIVE,
			'groupedForTest' => groupedForTest
		};
		List<String> queries = new List<String>{ 'RecordTypeId != :household AND Household_Model__c = :converted' };
		if (groupedForTest != null || readable(GROUP_OBJECT)) {
			queries.add(
				'RecordTypeId = :household AND (Household_Model__c = null OR ' +
					'Household_Model__c != :converted) AND ' +
					grouped(true)
			);
			queries.add('Household_Model__c = :pinned AND ' + grouped(false));
		}
		for (String condition : queries) {
			for (
				SObject account : Database.queryWithBinds(
					'SELECT Name FROM Account WHERE ' + condition + ' ORDER BY Name LIMIT ' + DRIFT_MOST,
					binds,
					AccessLevel.USER_MODE
				)
			) {
				result.count++;
				if (result.names.size() < shown) {
					result.names.add((String) account.get('Name'));
				}
			}
		}
		return result;
	}

	/** The condition "carries (or does not carry) a native household group". */
	private static String grouped(Boolean has) {
		if (groupedForTest != null) {
			return has ? 'Id IN :groupedForTest' : 'Id NOT IN :groupedForTest';
		}
		return has ? GROUPED : GROUPED.replace('Id IN', 'Id NOT IN');
	}

	private static Boolean readable(String objectName) {
		Schema.SObjectType type = NamespaceUtil.globalDescribe().get(objectName);
		return type != null && type.getDescribe(SObjectDescribeOptions.DEFERRED).isAccessible();
	}
}
