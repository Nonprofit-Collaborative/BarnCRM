/**
 * Public forms' checks in Org Checkup, in the Settings console (through Core's extension seam). Core finds this
 * class by name (the module catalog's `Extensions__c`).
 *
 * Asked only while a public form is published, of a viewer who may manage settings:
 * - processing not scheduled (fix: schedule it as the viewer);
 * - received submissions waiting over an hour.
 *
 * The Site itself (an active Site, its guest user's `Form_Builder_Public_Guest`, and a guest user that
 * can read people) is Core's one check for every public feature: this class tells Core, through
 * `PublicSiteExtension`, that a published public form needs it.
 *
 * `@NamespaceAccessible`, public, with a public no-argument constructor, because Core resolves it
 * with `Type.forName`.
 */
@NamespaceAccessible
public with sharing class FormsHealthCheckExtension implements HealthCheckExtension, HealthCheckFixExtension, PublicSiteExtension {
	@TestVisible
	private static final String FIX_SCHEDULE = 'forms_public_processing';
	public static final String GUEST_PERMISSION_SET = 'Form_Builder_Public_Guest';
	private static final Integer WAIT_MINUTES = 60;

	@NamespaceAccessible
	public FormsHealthCheckExtension() {
		// Built by name from Core (ModuleExtensions), so it needs a public constructor.
	}

	public List<HealthCheckService.Finding> findings() {
		List<HealthCheckService.Finding> found = new List<HealthCheckService.Finding>();
		if (
			!HealthCheckService.canManageSettings() ||
			ModuleManagerService.turnedOff().contains(FormsPostInstall.MODULE_KEY.toLowerCase())
		) {
			return found;
		}
		try {
			if (publicFormPublished()) {
				addFindings(found);
			}
		} catch (Exception e) {
			found.add(HealthCheckService.checkFailed('forms_public', e));
		}
		return found;
	}

	/** The public form page's guest permission set, for Core's Site check. */
	public String guestPermissionSet() {
		return GUEST_PERMISSION_SET;
	}

	/** True while a public form is published, so a Site must serve it. */
	public Boolean servesPublicPages() {
		return publicFormPublished();
	}

	private static Boolean publicFormPublished() {
		// Read in user mode: an administrator who does not hold the Forms sets yet (Finish Setup
		// not run) cannot read these fields, so there is nothing to check for them.
		return Schema.SObjectType.Form__c.isAccessible() &&
			Schema.SObjectType.Form__c.fields.Public__c.isAccessible() &&
			Schema.SObjectType.Form__c.fields.Status__c.isAccessible() &&
			[
				SELECT COUNT()
				FROM Form__c
				WHERE Public__c = TRUE AND Status__c = 'Published'
				WITH USER_MODE
			] > 0;
	}

	private static void addFindings(List<HealthCheckService.Finding> found) {
		if (!FormPublicProcessor.isScheduled()) {
			found.add(
				finding(
						FIX_SCHEDULE,
						BarnHelp.text('Forms', 'Forms_Health_NotScheduledTitle'),
						BarnHelp.text('Forms', 'Forms_Health_NotScheduledDetail'),
						HealthCheckService.SEVERITY_WARNING
					)
					.withScope(scopeOf(FIX_SCHEDULE))
					.withFix(labelOf(FIX_SCHEDULE), HealthCheckService.FIX_ACTION_PREFIX + FIX_SCHEDULE)
			);
		}
		Datetime before = Datetime.now().addMinutes(-WAIT_MINUTES);
		if (
			[
				SELECT COUNT()
				FROM Form_Submission__c
				WHERE Status__c = :FormIntakeService.RECEIVED AND CreatedDate < :before
				WITH USER_MODE
			] > 0
		) {
			found.add(
				finding(
					'forms_public_waiting',
					BarnHelp.text('Forms', 'Forms_Health_WaitingTitle'),
					BarnHelp.text('Forms', 'Forms_Health_WaitingDetail'),
					HealthCheckService.SEVERITY_WARNING
				)
			);
		}
	}

	private static HealthCheckService.Finding finding(String key, String title, String detail, String severity) {
		return new HealthCheckService.Finding(key, title, detail, severity, HealthCheckService.CATEGORY_SETTINGS);
	}

	public List<String> fixScope(String fixKey) {
		return scopeOf(fixKey);
	}

	public String fixLabel(String fixKey) {
		return labelOf(fixKey);
	}

	private static List<String> scopeOf(String fixKey) {
		return fixKey == FIX_SCHEDULE ? new List<String>{ FormPublicProcessor.JOB_NAME } : null;
	}

	private static String labelOf(String fixKey) {
		return fixKey == FIX_SCHEDULE ? BarnHelp.text('Forms', 'Forms_Health_NotScheduledFix') : null;
	}

	public String runFix(String fixKey, List<String> scope) {
		if (fixKey != FIX_SCHEDULE) {
			return null;
		}
		FormPublicProcessor.schedule();
		return BarnHelp.text('Forms', 'Forms_Health_NotScheduledDone');
	}
}
