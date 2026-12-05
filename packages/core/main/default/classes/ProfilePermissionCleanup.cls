/**
 * Keeps BarnCRM's custom permissions off profiles.
 *
 * When an administrator chooses Install for All Users for a BarnCRM package, Salesforce gives
 * every internal profile, Standard User and Minimum Access included, every custom permission
 * the package ships (Manage BarnCRM Settings, Erase People, Bulk Delete Records and the rest),
 * which makes every user a BarnCRM administrator. Install for Admins Only gives them to System
 * Administrator and any profile with Customize Application. BarnCRM's access comes from its
 * permission sets and roles, never from profiles, so Finish Setup, run by an administrator,
 * takes them off every profile but System Administrator (`startQuietly`), and Health Check
 * reports any profile that holds one, with a fix that runs the same removal. An install cannot
 * do it: its queued job runs as the package's install user and the removal does nothing there.
 *
 * Which permissions: every custom permission in this org's namespace (`NamespaceUtil`). Every
 * BarnCRM package shares one namespace, so one pass covers Core's and each installed
 * module's, and never touches the org's own or another package's. An org with no namespace
 * (BarnCRM deployed as source) is left alone: a source deploy gives no profile anything, and
 * without a namespace BarnCRM's custom permissions cannot be told from the org's own, which an
 * administrator may have put on a profile on purpose.
 *
 * Which profile keeps them: the standard System Administrator profile, found as the standard
 * (not custom) profile whose permissions include Modify All Data, never by name, because a
 * profile's name is translated into the org's language. Salesforce lets nobody take Modify All
 * Data off that profile, and no other standard profile has it. A custom profile cloned from it
 * is custom, so it is cleaned. When no such profile is found, nothing is removed: a removal that
 * cannot tell the administrator's profile apart could take BarnCRM away from it. A permission no
 * BarnCRM permission set grants (one the package ships to nobody) comes off System
 * Administrator too (`nobodyByDefault`).
 *
 * A profile's grant is a `SetupEntityAccess` row whose parent is the permission set the profile
 * owns (`IsOwnedByProfile`). Removing one is a setup object write, which the platform will not
 * mix with the ordinary records Finish Setup or a Health Check fix writes, so the removal always
 * runs in a queued job. Nothing here throws from Finish Setup: a failure is written to the
 * Error Log, and Health Check reports what is left.
 */
@NamespaceAccessible
public with sharing class ProfilePermissionCleanup {
	/** The Health Check fix (`HealthCheckFixes`): the key after the action prefix. */
	public static final String FIX_KEY = 'removeProfilePermissions';

	/** What Finish Setup's failure is logged under. */
	private static final String FIRST_RUN_CONTEXT = 'FirstRunController.removeProfilePermissions';
	private static final String FIX_CONTEXT = 'ProfilePermissionCleanup.fix';

	/** What a finding puts between one profile and the next; a profile's permissions use commas. */
	private static final String PROFILE_SEPARATOR = HealthCheckService.JOB_SEPARATOR;

	/** The most grants one job reads and removes, inside the 10,000 DML rows. */
	@TestVisible
	private static Integer rowLimit = 9000;

	/** Set by a test to act as a managed (true) or unmanaged (false) org; null reads the org. */
	@TestVisible
	private static Boolean managedForTest;

	/** Set by a test to act as if no System Administrator profile could be found. */
	@TestVisible
	private static Boolean noAdministratorForTest = false;

	/** Raised when the removal cannot run safely; the message is for the Error Log. */
	public class CleanupException extends Exception {
	}

	/**
	 * What Finish Setup calls: queues the removal for every profile, as the
	 * administrator who finishes setup. Does nothing in an org with no namespace. Never throws.
	 */
	public static void startQuietly() {
		if (!applies()) {
			return;
		}
		try {
			AsyncStarter.queue(new Job(null, FIRST_RUN_CONTEXT), FIRST_RUN_CONTEXT);
		} catch (Exception e) {
			ErrorLogger.log(e, FIRST_RUN_CONTEXT);
		}
	}

	/**
	 * The Health Check fix: queues the removal of exactly this scope and returns the sentence
	 * the panel shows. Throws `AsyncStarter.BusyException` when the org cannot start a job now.
	 *
	 * @param scope the profile entries the confirmed finding listed
	 */
	public static String requestFix(List<String> scope) {
		AsyncStarter.queue(new Job(scope, FIX_CONTEXT), FIX_CONTEXT);
		return BarnHelp.text('Core', 'Core_ProfilePermissions_FixStarted');
	}

	/**
	 * Each profile other than System Administrator that holds a BarnCRM custom permission, and
	 * System Administrator when it holds one shipped to nobody (`nobodyByDefault`), as
	 * "Profile: Permission, Permission", in profile name order: the finding's text and the fix
	 * scope. Empty in an org with no namespace.
	 */
	public static List<String> scope() {
		List<String> entries = new List<String>(grantsByEntry().keySet());
		entries.sort();
		return entries;
	}

	/**
	 * Removes the grants of the profiles in `onlyEntries` (every profile when null) and returns
	 * how many were removed. A grant the platform refuses to remove is written to the Error Log
	 * under `context`. Throws `CleanupException` when the System Administrator profile cannot be
	 * found.
	 */
	@TestVisible
	private static Integer remove(List<String> onlyEntries, String context) {
		Map<String, ProfileGrants> byEntry = grantsByEntry();
		Set<String> wanted = onlyEntries == null ? byEntry.keySet() : new Set<String>(onlyEntries);
		List<Id> accessIds = new List<Id>();
		for (String entry : byEntry.keySet()) {
			if (wanted.contains(entry)) {
				accessIds.addAll(byEntry.get(entry).accessIds);
			}
		}
		if (accessIds.isEmpty()) {
			return 0;
		}
		Integer removed = 0;
		List<String> refusals = new List<String>();
		for (Database.DeleteResult result : Database.delete(accessIds, false, AccessLevel.SYSTEM_MODE)) {
			if (result.isSuccess()) {
				removed++;
			} else if (refusals.isEmpty() && !result.getErrors().isEmpty()) {
				refusals.add(result.getErrors()[0].getMessage());
			}
		}
		if (removed < accessIds.size()) {
			ErrorLogger.logMessage(
				String.format(
					BarnHelp.text('Core', 'Core_ProfilePermissions_NotRemoved'),
					new List<Object>{ accessIds.size() - removed, String.join(refusals, '') }
				),
				context,
				ErrorLogger.SEVERITY_WARNING
			);
		}
		return removed;
	}

	/** Set by a test: the permissions a BarnCRM permission set grants; null reads the org. */
	@TestVisible
	private static Set<Id> grantedBySetsForTest;

	/**
	 * The permissions no BarnCRM permission set grants: the package ships them to nobody on
	 * purpose (Override Receipt Lock, Override Posting Lock), so an installer's grant
	 * comes off System Administrator too, and an administrator gives them person by person.
	 */
	private static Set<Id> nobodyByDefault(Set<Id> permissionIds, String namespace) {
		Set<Id> granted = grantedBySetsForTest;
		if (granted == null) {
			granted = new Set<Id>();
			for (SetupEntityAccess access : [
				SELECT SetupEntityId
				FROM SetupEntityAccess
				WHERE
					SetupEntityId IN :permissionIds
					AND Parent.IsOwnedByProfile = FALSE
					AND Parent.NamespacePrefix = :namespace
				WITH SYSTEM_MODE
			]) {
				granted.add(access.SetupEntityId);
			}
		}
		Set<Id> result = new Set<Id>(permissionIds);
		result.removeAll(granted);
		return result;
	}

	/** One profile's BarnCRM custom permissions and the grant rows that give them. */
	private class ProfileGrants {
		String profileName;
		List<String> labels = new List<String>();
		List<Id> accessIds = new List<Id>();

		String entry() {
			List<String> sorted = labels.clone();
			sorted.sort();
			return profileName + ': ' + String.join(sorted, ', ');
		}
	}

	/** The grants to remove, keyed by their profile's scope entry. */
	private static Map<String, ProfileGrants> grantsByEntry() {
		Map<String, ProfileGrants> byEntry = new Map<String, ProfileGrants>();
		if (!applies()) {
			return byEntry;
		}
		Set<Id> keep = administratorProfileIds();
		if (keep.isEmpty()) {
			throw new CleanupException(BarnHelp.text('Core', 'Core_ProfilePermissions_NoAdministrator'));
		}
		String namespace = NamespaceUtil.namespacePrefix();
		Map<Id, CustomPermission> permissions = new Map<Id, CustomPermission>(
			[SELECT Id, MasterLabel FROM CustomPermission WHERE NamespacePrefix = :namespace WITH SYSTEM_MODE]
		);
		if (permissions.isEmpty()) {
			return byEntry;
		}
		Set<Id> nobodyByDefault = nobodyByDefault(permissions.keySet(), namespace);
		Map<Id, ProfileGrants> byProfile = new Map<Id, ProfileGrants>();
		for (SetupEntityAccess access : [
			SELECT Id, SetupEntityId, Parent.ProfileId, Parent.Profile.Name
			FROM SetupEntityAccess
			WHERE
				SetupEntityId IN :permissions.keySet()
				AND Parent.IsOwnedByProfile = TRUE
				AND (Parent.ProfileId NOT IN :keep
				OR SetupEntityId IN :nobodyByDefault)
			WITH SYSTEM_MODE
			LIMIT :rowLimit
		]) {
			ProfileGrants grants = byProfile.get(access.Parent.ProfileId);
			if (grants == null) {
				grants = new ProfileGrants();
				grants.profileName = access.Parent.Profile.Name;
				byProfile.put(access.Parent.ProfileId, grants);
			}
			grants.labels.add(permissions.get(access.SetupEntityId).MasterLabel);
			grants.accessIds.add(access.Id);
		}
		for (ProfileGrants grants : byProfile.values()) {
			byEntry.put(grants.entry(), grants);
		}
		return byEntry;
	}

	/**
	 * The System Administrator profile: a standard profile (its permission set is not custom)
	 * on the Salesforce user license with Modify All Data. Never matched by name, which is
	 * translated. The license test leaves out the standard Service Cloud profile, which also
	 * has Modify All Data in some orgs.
	 */
	@TestVisible
	private static Set<Id> administratorProfileIds() {
		Set<Id> ids = new Set<Id>();
		if (noAdministratorForTest) {
			return ids;
		}
		for (PermissionSet owned : [
			SELECT ProfileId
			FROM PermissionSet
			WHERE
				IsOwnedByProfile = TRUE
				AND IsCustom = FALSE
				AND PermissionsModifyAllData = TRUE
				AND Profile.UserType = 'Standard'
				AND Profile.UserLicense.LicenseDefinitionKey = 'SFDC'
			WITH SYSTEM_MODE
		]) {
			ids.add(owned.ProfileId);
		}
		return ids;
	}

	/** Whether this org's BarnCRM runs under a namespace, the only case the removal acts in. */
	private static Boolean applies() {
		return managedForTest != null ? managedForTest : NamespaceUtil.namespacePrefix() != null;
	}

	/**
	 * The queued removal. Declares its sharing because an inner class does not take its outer
	 * class's; its reads and its write are system mode on setup objects either way.
	 */
	public with sharing class Job implements Queueable {
		private final List<String> scope;
		private final String context;

		/**
		 * @param scope the profile entries to clean, or null for every profile
		 * @param context what a failure is logged under
		 */
		public Job(List<String> scope, String context) {
			this.scope = scope;
			this.context = context;
		}

		public void execute(QueueableContext jobContext) {
			try {
				remove(scope, context);
			} catch (Exception e) {
				ErrorLogger.log(e, context);
			}
		}
	}

	/**
	 * Health Check: BarnCRM Permissions on Profiles, with a fix that removes them. Asked only
	 * for a viewer who may manage settings, who alone can press it.
	 */
	@NamespaceAccessible
	public class HealthCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			List<String> entries = scope();
			if (entries.isEmpty()) {
				return null;
			}
			List<Object> values = new List<Object>{ entries.size(), String.join(entries, PROFILE_SEPARATOR) };
			return new HealthCheckService.Finding(
					'profile_permissions',
					BarnHelp.text('Core', 'Core_ProfilePermissions_Title'),
					HealthCheckService.forCount(
						entries.size(),
						BarnHelp.text('Core', 'Core_ProfilePermissions_DetailOne'),
						BarnHelp.text('Core', 'Core_ProfilePermissions_Detail'),
						values
					),
					HealthCheckService.SEVERITY_ERROR,
					HealthCheckService.CATEGORY_ACCESS
				)
				.withScope(entries)
				.withFix(
					BarnHelp.text('Core', 'Core_ProfilePermissions_Fix'),
					HealthCheckService.FIX_ACTION_PREFIX + FIX_KEY
				);
		}
	}
}
