/**
 * The standard Log a Call, New Task and New Event actions on BarnCRM's page layouts.
 *
 * A managed package whose layout lists those global actions fails to install into any org
 * without its namespace, so no packaged layout lists them (`check-layout-standard-actions.py`).
 * Core adds them in the customer's org instead, through the Apex Metadata API: it retrieves each
 * wanted layout, appends whichever of the three it lacks after its other actions, and deploys
 * the changed layouts in one container. Only an administrator starts it, from first-run setup
 * or Health Check's fix, never an install or upgrade, so an action an administrator removed on
 * purpose stays removed.
 *
 * Which layouts: Core's own Household and Organization layout, and every layout a module lists
 * in its Setting Module row's `Activity_Layouts__c`, so Core names no module layout. A layout
 * that is not in the org is skipped.
 *
 * A deployment is a setup operation, refused in a transaction that has written records, so the
 * work runs in a queued job of its own (`AddJob`). Tests cannot call the Metadata API, so they
 * get the in-memory gateway, which holds the layouts a test gives it.
 */
@NamespaceAccessible
public with sharing class LayoutActivityActions {
	/** The Health Check fix key. */
	public static final String FIX_KEY = 'addActivityActions';
	/** The Error Log context of this work. */
	public static final String ERROR_CONTEXT = 'Activity actions';
	/** The standard global actions, in the order they are added. */
	public static final List<String> ACTIONS = new List<String>{ 'LogACall', 'NewTask', 'NewEvent' };

	/** Core's own layout that wants them, as Setting Module rows write a module's. */
	private static final String CORE_LAYOUT = 'Account-Household and Organization Layout';
	private static final String SEPARATOR = ';';
	/** Layouts asked for per retrieve call. */
	private static final Integer RETRIEVE_SIZE = 10;

	/** Reads and deploys layouts. Tests cannot call the Metadata API, so they get the in-memory one. */
	private interface Gateway {
		List<Metadata.Metadata> retrieve(List<String> fullNames);
		Id deploy(Metadata.DeployContainer container, Metadata.DeployCallback callback);
	}

	private class PlatformGateway implements Gateway {
		public List<Metadata.Metadata> retrieve(List<String> fullNames) {
			return Metadata.Operations.retrieve(Metadata.MetadataType.Layout, fullNames);
		}

		public Id deploy(Metadata.DeployContainer container, Metadata.DeployCallback callback) {
			return Metadata.Operations.enqueueDeployment(container, callback);
		}
	}

	/** The layouts a test put here, by full name; a deployment is kept and succeeds at once. */
	@TestVisible
	private class InMemoryGateway implements Gateway {
		public List<Metadata.Metadata> retrieve(List<String> fullNames) {
			List<Metadata.Metadata> found = new List<Metadata.Metadata>();
			for (String name : fullNames) {
				if (layoutsForTest.containsKey(name)) {
					found.add(layoutsForTest.get(name));
				}
			}
			return found;
		}

		public Id deploy(Metadata.DeployContainer container, Metadata.DeployCallback callback) {
			if (refusalForTest != null) {
				throw refusalForTest;
			}
			for (Metadata.Metadata item : container.getMetadata()) {
				deployedForTest.add((Metadata.Layout) item);
			}
			return null;
		}
	}

	@TestVisible
	private static Map<String, Metadata.Layout> layoutsForTest = new Map<String, Metadata.Layout>();
	@TestVisible
	private static List<Metadata.Layout> deployedForTest = new List<Metadata.Layout>();
	@TestVisible
	private static Exception refusalForTest;
	@TestVisible
	private static Gateway gateway = Test.isRunningTest() ? (Gateway) new InMemoryGateway() : new PlatformGateway();

	/** True once this transaction queued the work: Health Check then leaves the finding for the next run. */
	private static Boolean queued = false;

	/** The full names, as this org needs them, of every layout that wants the actions. */
	@TestVisible
	private static List<String> wantedLayouts() {
		List<String> entries = new List<String>{ CORE_LAYOUT };
		for (Setting_Module__mdt row : ModuleSettings.modules().values()) {
			if (String.isNotBlank(row.Activity_Layouts__c)) {
				entries.addAll(row.Activity_Layouts__c.split(SEPARATOR));
			}
		}
		List<String> names = new List<String>();
		for (String entry : entries) {
			String objectName = entry.substringBefore('-').trim();
			String layoutName = entry.substringAfter('-').trim();
			if (String.isNotBlank(objectName) && String.isNotBlank(layoutName)) {
				objectName = objectName.endsWithIgnoreCase('__c') ? NamespaceUtil.qualify(objectName) : objectName;
				names.add(objectName + '-' + NamespaceUtil.qualify(layoutName));
			}
		}
		return names;
	}

	/** The wanted layouts in this org that lack any of the actions, retrieved as they are now. */
	private static List<Metadata.Layout> needing() {
		List<String> wanted = wantedLayouts();
		List<Metadata.Layout> found = new List<Metadata.Layout>();
		for (Integer start = 0; start < wanted.size(); start += RETRIEVE_SIZE) {
			List<String> batch = new List<String>();
			for (Integer i = start; i < Math.min(start + RETRIEVE_SIZE, wanted.size()); i++) {
				batch.add(wanted[i]);
			}
			for (Metadata.Metadata item : gateway.retrieve(batch)) {
				Metadata.Layout layout = (Metadata.Layout) item;
				if (!missing(layout).isEmpty()) {
					found.add(layout);
				}
			}
		}
		return found;
	}

	/**
	 * The actions this layout lacks, in the order they are added. A layout with no action list
	 * of its own shows the org's global publisher actions, so it lacks nothing: giving it a list
	 * would replace those with only these three.
	 */
	private static List<String> missing(Metadata.Layout layout) {
		Set<String> present = new Set<String>();
		if (layout.platformActionList == null) {
			return new List<String>();
		}
		if (layout.platformActionList.platformActionListItems != null) {
			for (Metadata.PlatformActionListItem item : layout.platformActionList.platformActionListItems) {
				present.add(String.valueOf(item.actionName).toLowerCase());
			}
		}
		List<String> lacking = new List<String>();
		for (String action : ACTIONS) {
			if (!present.contains(action.toLowerCase())) {
				lacking.add(action);
			}
		}
		return lacking;
	}

	/** A layout's name as Setup shows it, without its object or prefix. */
	private static String shownName(Metadata.Layout layout) {
		return String.valueOf(layout.fullName).substringAfter('-').removeStart(NamespaceUtil.prefix());
	}

	/** The names shown of the layouts that lack any of the actions: the finding's fix scope. */
	private static List<String> missingNames() {
		List<String> names = new List<String>();
		for (Metadata.Layout layout : needing()) {
			names.add(shownName(layout));
		}
		names.sort();
		return names;
	}

	/** Appends the missing actions after the layout's other actions. */
	private static void addMissing(Metadata.Layout layout) {
		if (layout.platformActionList.platformActionListItems == null) {
			layout.platformActionList.platformActionListItems = new List<Metadata.PlatformActionListItem>();
		}
		Integer next = 0;
		for (Metadata.PlatformActionListItem item : layout.platformActionList.platformActionListItems) {
			next = Math.max(next, item.sortOrder == null ? 0 : item.sortOrder + 1);
		}
		for (String action : missing(layout)) {
			Metadata.PlatformActionListItem item = new Metadata.PlatformActionListItem();
			item.actionName = action;
			item.actionType = Metadata.PlatformActionTypeEnum.QuickAction;
			item.sortOrder = next++;
			layout.platformActionList.platformActionListItems.add(item);
		}
	}

	/**
	 * Adds the missing actions now, in one deployment, and returns its Id (null when nothing
	 * lacks them, and in a test). Must run where no record was written: `AddJob` runs it. A
	 * refusal is written to the Error Log with the Setup switch it usually means.
	 */
	@TestVisible
	private static Id addNow() {
		List<Metadata.Layout> layouts = needing();
		if (layouts.isEmpty()) {
			return null;
		}
		Metadata.DeployContainer container = new Metadata.DeployContainer();
		List<String> names = new List<String>();
		for (Metadata.Layout layout : layouts) {
			addMissing(layout);
			container.addMetadata(layout);
			names.add(shownName(layout));
		}
		try {
			return gateway.deploy(container, new AddedCallback(String.join(names, ', ')));
		} catch (Exception refused) {
			ErrorLogger.logWithMessage(
				refused,
				ERROR_CONTEXT,
				BarnHelp.text('Core', 'Core_ActivityActions_DeployRefused')
			);
			return null;
		}
	}

	/**
	 * Queues the work and returns the job's Id. Throws `AsyncStarter.BusyException` when the org
	 * has no room for it now. The caller checks Manage BarnCRM Settings.
	 */
	public static Id start() {
		Id jobId = AsyncStarter.queue(new AddJob(), ERROR_CONTEXT);
		queued = true;
		return jobId;
	}

	/** The same, for a step that must not fail over it (first-run setup): a refusal is logged. */
	public static void startQuietly() {
		try {
			start();
		} catch (Exception e) {
			ErrorLogger.log(e, ERROR_CONTEXT);
		}
	}

	/** The work, in a transaction of its own with no record written before the deployment. */
	private with sharing class AddJob implements Queueable {
		public void execute(QueueableContext context) {
			addNow();
		}
	}

	/** Writes a failed deployment to the Error Log, with the deployment Id as its record. */
	@TestVisible
	private with sharing class AddedCallback implements Metadata.DeployCallback {
		private final String names;

		@TestVisible
		AddedCallback(String names) {
			this.names = names;
		}

		public void handleResult(Metadata.DeployResult result, Metadata.DeployCallbackContext context) {
			if (result != null && result.status == Metadata.DeployStatus.Succeeded) {
				return;
			}
			ErrorLogger.logMessage(
				String.format(
					BarnHelp.text('Core', 'Core_ActivityActions_DeployFailed'),
					new List<Object>{ names, CustomMetadataDeployCallback.reasonOf(result) }
				),
				ERROR_CONTEXT,
				ErrorLogger.SEVERITY_ERROR,
				context == null ? null : context.getCallbackJobId()
			);
		}
	}

	/** What the fix would change now: the names shown of the layouts that lack any action. */
	public static List<String> fixScope() {
		return missingNames();
	}

	/**
	 * Health Check's fix, once `HealthCheckFixes` has checked that the scope is still the one the
	 * administrator confirmed: queues the work and returns the sentence that says so.
	 */
	public static String runFix(List<String> scope) {
		start();
		return String.format(
			BarnHelp.text('Core', 'Core_HealthCheck_ActivityActionsStarted'),
			new List<Object>{ String.join(scope, ', ') }
		);
	}

	/**
	 * The Health Check finding: BarnCRM layouts in this org that lack any of the actions, with
	 * the fix that adds them. Asked only for a viewer who may manage settings, who alone can
	 * press it. Right after the fix queued the work, the finding waits for the next run.
	 */
	@NamespaceAccessible
	public class MissingCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			if (queued) {
				return null;
			}
			List<String> names = missingNames();
			if (names.isEmpty()) {
				return null;
			}
			List<Object> values = new List<Object>{ String.valueOf(names.size()), String.join(names, ', ') };
			return new HealthCheckService.Finding(
					'activity_actions_missing',
					HealthCheckService.forCount(
						names.size(),
						BarnHelp.text('Core', 'Core_HealthCheck_ActivityActionsTitleOne'),
						BarnHelp.text('Core', 'Core_HealthCheck_ActivityActionsTitle'),
						values
					),
					String.format(BarnHelp.text('Core', 'Core_HealthCheck_ActivityActionsDetail'), values),
					HealthCheckService.SEVERITY_INFO,
					HealthCheckService.CATEGORY_SETTINGS
				)
				.withScope(names)
				.withFix(
					BarnHelp.text('Core', 'Core_HealthCheck_ActivityActionsFix'),
					HealthCheckService.FIX_ACTION_PREFIX + FIX_KEY
				);
		}
	}
}
