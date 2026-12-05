/**
 * The Org Optimizer page's two tile badges: the unread Error Log count and the last Health Check
 * run. Both are Core's (`ErrorLogController.tile`, `HealthCheckLastRun.read`), reached from here
 * since a component may call only Apex in its own package. Health Check itself is on Core's Org
 * Checkup tab, which the page opens.
 */
public with sharing class OrgOptimizerPageController {
	/** The Error Log tile: the unread count the Errors badge shows. */
	@AuraEnabled(cacheable=true)
	public static ErrorLogController.ErrorLogTileView getErrorLogTile(Integer rowCount) {
		return ErrorLogController.tile(rowCount);
	}

	/** When Health Check last ran in full and its counts, without running it. */
	@AuraEnabled
	public static HealthCheckLastRun.Summary getLastRun() {
		try {
			return HealthCheckLastRun.read();
		} catch (Exception e) {
			throw UserErrors.wrap(
				e,
				false,
				System.Label.Core_HealthCheck_Title,
				BarnHelp.text('Core', 'Core_HealthCheck_LoadFailed')
			);
		}
	}
}
