/**
 * The household drift finding for Health Check: Accounts whose Household Model and Nonprofit
 * Cloud household group disagree. `GivingHealthCheckExtension` adds it to Fundraising's
 * findings, so it needs no catalog row of its own.
 */
public with sharing class NpcHouseholdHealthCheck {
	public static final String HOUSEHOLD_DRIFT_KEY = 'household_model_drift';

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
			NpcHouseholdSource.Drift drift = NpcHouseholdSource.drift(10);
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
}
