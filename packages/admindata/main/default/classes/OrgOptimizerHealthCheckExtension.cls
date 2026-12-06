/**
 * Org Optimizer's Org Checkup findings (through Core's extension seam). Core finds this class by
 * name (the module catalog's `Extensions__c`) and folds the findings into its one report.
 *
 * Two kinds. Storage (`OrgOptimizerStorageChecks`): the org's storage and daily limits, and
 * what BarnCRM's own objects add. Unused setup (`OrgOptimizerSetupChecks`): one information
 * finding per check that found something, with its count, up to five names and Open in Setup,
 * and one finding naming the checks that could not run.
 *
 * Asked only of a viewer who may manage settings. Each part that throws becomes a single
 * "check failed" finding, so the other part still reports.
 *
 * `@NamespaceAccessible`, public, with a public no-argument constructor, because Core resolves it
 * with `Type.forName`.
 */
@NamespaceAccessible
public with sharing class OrgOptimizerHealthCheckExtension implements HealthCheckExtension {
	@TestVisible
	private static final String STORAGE_KEY = 'org_optimizer_storage';
	@TestVisible
	private static final String SETUP_KEY = 'org_optimizer_unused_setup';
	/** The finding key of each unused setup check is this plus the check's key. */
	@TestVisible
	private static final String SETUP_PREFIX = 'org_optimizer_setup_';
	@TestVisible
	private static final String NOT_CHECKED_KEY = 'org_optimizer_setup_not_checked';

	@NamespaceAccessible
	public OrgOptimizerHealthCheckExtension() {
		// Built by name from Core (HealthCheckExtensions), so it needs a public constructor.
	}

	public List<HealthCheckService.Finding> findings() {
		List<HealthCheckService.Finding> found = new List<HealthCheckService.Finding>();
		if (!HealthCheckService.canManageSettings()) {
			return found;
		}
		try {
			addIfAny(found, OrgOptimizerStorageChecks.limitsFinding());
			addIfAny(found, OrgOptimizerStorageChecks.ownObjectsFinding());
		} catch (Exception e) {
			found.add(HealthCheckService.checkFailed(STORAGE_KEY, e));
		}
		try {
			found.addAll(setupFindings(OrgOptimizerSetupChecks.run()));
		} catch (Exception e) {
			found.add(HealthCheckService.checkFailed(SETUP_KEY, e));
		}
		return found;
	}

	/** One finding per check that found something, and one for the checks that could not run. */
	@TestVisible
	private static List<HealthCheckService.Finding> setupFindings(OrgOptimizerSetupChecks.Result result) {
		List<HealthCheckService.Finding> found = new List<HealthCheckService.Finding>();
		List<String> notChecked = new List<String>();
		for (OrgOptimizerSetupChecks.Finding check : result.findings) {
			String title = titleFor(check.key, result);
			if (check.failed == true) {
				notChecked.add(title);
				continue;
			}
			if (check.count == null || check.count == 0) {
				continue;
			}
			String counted = check.moreThan == true
				? String.format(Label.Core_HealthCheck_OrphansMoreThan, new List<Object>{ result.countCap.format() })
				: check.count.format();
			List<String> names = new List<String>();
			for (String name : check.examples) {
				if (String.isNotBlank(name)) {
					names.add(name);
				}
			}
			String detail = names.isEmpty()
				? BarnHelp.text('AdminData', 'Core_OrgOptimizer_SetupFoundDetail', new List<Object>{ counted })
				: BarnHelp.text(
						'AdminData',
						'Core_OrgOptimizer_SetupFoundExamples',
						new List<Object>{ counted, String.join(names, ', ') }
				  );
			HealthCheckService.Finding finding = new HealthCheckService.Finding(
				SETUP_PREFIX + check.key,
				title,
				detail,
				HealthCheckService.SEVERITY_INFO,
				check.kind == OrgOptimizerSetupChecks.KIND_DEBT
					? HealthCheckService.CATEGORY_SETTINGS
					: HealthCheckService.CATEGORY_ORG_SHAPE
			);
			if (String.isNotBlank(check.setupUrl)) {
				finding.withFix(Label.Core_SetupNote_OpenInSetup, check.setupUrl);
			}
			found.add(finding);
		}
		if (!notChecked.isEmpty()) {
			found.add(
				new HealthCheckService.Finding(
					NOT_CHECKED_KEY,
					BarnHelp.text('AdminData', 'Core_OrgOptimizer_SetupNotCheckedTitle'),
					BarnHelp.text(
						'AdminData',
						'Core_OrgOptimizer_SetupNotCheckedDetail',
						new List<Object>{ String.join(notChecked, '; ') }
					),
					HealthCheckService.SEVERITY_INFO,
					HealthCheckService.CATEGORY_ORG_SHAPE
				)
			);
		}
		return found;
	}

	/** A check's title, with the number of days or the API version it uses. */
	private static String titleFor(String key, OrgOptimizerSetupChecks.Result result) {
		switch on key {
			when 'inactiveUsers' {
				return String.format(Label.Core_OrgOptimizer_CheckInactiveUsers, new List<Object>{ result.loginDays });
			}
			when 'unassignedPermissionSets' {
				return Label.Core_OrgOptimizer_CheckUnassignedPermissionSets;
			}
			when 'staleReports' {
				return String.format(Label.Core_OrgOptimizer_CheckStaleReports, new List<Object>{ result.reportDays });
			}
			when 'unusedEmailTemplates' {
				return Label.Core_OrgOptimizer_CheckUnusedEmailTemplates;
			}
			when 'inactiveFlows' {
				return Label.Core_OrgOptimizer_CheckInactiveFlows;
			}
			when 'jobsOfInactiveUsers' {
				return Label.Core_OrgOptimizer_CheckJobsOfInactiveUsers;
			}
			when 'objectsNearFieldLimit' {
				return Label.Core_OrgOptimizer_CheckFieldLimit;
			}
			when 'unusedRecordTypes' {
				return Label.Core_OrgOptimizer_CheckRecordTypes;
			}
			when 'apexOldApi' {
				return String.format(Label.Core_TechDebt_CheckApex, new List<Object>{ result.apiVersion });
			}
			when 'triggersOldApi' {
				return String.format(Label.Core_TechDebt_CheckTriggers, new List<Object>{ result.apiVersion });
			}
			when 'flowsOldApi' {
				return String.format(Label.Core_TechDebt_CheckFlowsApi, new List<Object>{ result.apiVersion });
			}
			when 'flowsNoDescription' {
				return Label.Core_TechDebt_CheckFlowsNoDescription;
			}
			when else {
				return key;
			}
		}
	}

	private static void addIfAny(List<HealthCheckService.Finding> found, HealthCheckService.Finding finding) {
		if (finding != null) {
			found.add(finding);
		}
	}
}
