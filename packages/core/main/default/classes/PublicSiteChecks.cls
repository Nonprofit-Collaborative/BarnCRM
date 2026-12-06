/**
 * Org Checkup's one Site check for every public feature. Each installed, turned-on module that
 * serves public pages on a Salesforce Site says so through `PublicSiteExtension`, with the guest
 * permission set its pages need; Core then reports, for all of them at once:
 * - no active Site to serve them (warning; creating a Site is a Setup step Salesforce forces);
 * - Site guest users missing a module's guest set (warning, with one fix that gives each of
 *   them every set it lacks, as the viewer);
 * - a Site guest user that can read people or organizations (error, never changed
 *   automatically: no BarnCRM public page needs it).
 *
 * Asked only of a viewer who may manage settings (`HealthCheckRunner`).
 */
public with sharing class PublicSiteChecks {
	/** The Org Checkup fix key. */
	public static final String FIX_KEY = 'publicSiteGuestAccess';
	private static final String ERROR_CONTEXT = 'Public Site';
	private static final String SCOPE_SEPARATOR = ': ';

	/**
	 * The guest permission set of every installed, turned-on module that serves public pages now,
	 * by the module's label. A module whose answer fails is left out and logged, so one module
	 * never costs the others their check. Asked once a transaction: the three checks share it.
	 */
	@TestVisible
	private static Map<String, String> guestSetByModule() {
		if (servingModules == null) {
			servingModules = askModules();
		}
		return servingModules;
	}

	private static Map<String, String> servingModules;

	private static Map<String, String> askModules() {
		Map<String, String> found = new Map<String, String>();
		Set<String> off = ModuleManagerService.turnedOff();
		Map<String, String> labels = moduleLabels();
		Map<String, Object> byModule = ModuleExtensions.byModule(PublicSiteExtension.class);
		for (String module : byModule.keySet()) {
			if (off.contains(module.toLowerCase())) {
				continue;
			}
			try {
				PublicSiteExtension extension = (PublicSiteExtension) byModule.get(module);
				String guestSet = extension.guestPermissionSet();
				if (extension.servesPublicPages() == true && String.isNotBlank(guestSet)) {
					found.put(labels.containsKey(module) ? labels.get(module) : module, guestSet);
				}
			} catch (Exception e) {
				ErrorLogger.log(e, ERROR_CONTEXT);
			}
		}
		return found;
	}

	private static Map<String, String> moduleLabels() {
		Map<String, String> labels = new Map<String, String>();
		for (BarnCRM_Module__mdt row : ModuleDetectionService.installedCatalog()) {
			labels.put(row.DeveloperName, String.isBlank(row.MasterLabel) ? row.DeveloperName : row.MasterLabel);
		}
		return labels;
	}

	/**
	 * Each assignment the fix would make, by the line the administrator reads
	 * ("Donations: Form Builder Public Guest"), Site by Site in name order.
	 */
	private static Map<String, PermissionSetAssignment> missing() {
		Map<String, PermissionSetAssignment> byLine = new Map<String, PermissionSetAssignment>();
		List<String> needed = new List<String>(new Set<String>(guestSetByModule().values()));
		Set<Id> guests = PublicSites.guestUserIds();
		if (needed.isEmpty() || guests.isEmpty()) {
			return byLine;
		}
		needed.sort();
		Map<String, PermissionSet> sets = SetupObjectSelector.permissionSets(new Set<String>(needed));
		Set<Id> setIds = new Set<Id>();
		for (PermissionSet one : sets.values()) {
			setIds.add(one.Id);
		}
		Set<String> held = new Set<String>();
		for (PermissionSetAssignment assignment : [
			SELECT AssigneeId, PermissionSetId
			FROM PermissionSetAssignment
			WHERE AssigneeId IN :guests AND PermissionSetId IN :setIds
			WITH SYSTEM_MODE
		]) {
			held.add(assignment.AssigneeId + ':' + assignment.PermissionSetId);
		}
		for (PublicSites.SiteInfo site : PublicSites.active()) {
			if (site.guestUserId == null) {
				continue;
			}
			for (String name : needed) {
				PermissionSet guestSet = sets.get(name);
				if (guestSet != null && !held.contains(site.guestUserId + ':' + guestSet.Id)) {
					byLine.put(
						site.name + SCOPE_SEPARATOR + guestSet.Label,
						new PermissionSetAssignment(AssigneeId = site.guestUserId, PermissionSetId = guestSet.Id)
					);
				}
			}
		}
		return byLine;
	}

	/** What the fix would give, one line per Site and set; empty when nothing is missing. */
	public static List<String> fixScope() {
		return new List<String>(missing().keySet());
	}

	/** The fix: gives the named Sites' guest users the sets they lack, as the viewer. */
	public static String runFix(List<String> scope) {
		Map<String, PermissionSetAssignment> now = missing();
		List<PermissionSetAssignment> added = new List<PermissionSetAssignment>();
		List<String> given = new List<String>();
		for (String line : scope == null ? new List<String>() : scope) {
			if (now.containsKey(line)) {
				added.add(now.get(line));
				given.add(line);
			}
		}
		insert as user added;
		return BarnHelp.text('Core', 'Core_PublicSite_GuestAccessDone', new List<Object>{ String.join(given, '; ') });
	}

	/** True when any active Site's guest user may read Contact or Account. */
	@TestVisible
	private static Boolean guestsReadPeople() {
		Set<Id> guests = PublicSites.guestUserIds();
		if (guests.isEmpty()) {
			return false;
		}
		Set<Id> permissionSetIds = new Set<Id>();
		for (PermissionSetAssignment assignment : [
			SELECT PermissionSetId
			FROM PermissionSetAssignment
			WHERE AssigneeId IN :guests
			WITH SYSTEM_MODE
		]) {
			permissionSetIds.add(assignment.PermissionSetId);
		}
		return [
				SELECT COUNT()
				FROM ObjectPermissions
				WHERE ParentId IN :permissionSetIds AND SobjectType IN ('Contact', 'Account') AND PermissionsRead = TRUE
				WITH SYSTEM_MODE
			] > 0;
	}

	private static HealthCheckService.Finding finding(String key, String title, String detail, String severity) {
		return new HealthCheckService.Finding(key, title, detail, severity, HealthCheckService.CATEGORY_SETTINGS);
	}

	/** No active Site while a module serves public pages. */
	public class SiteMissingCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			List<String> modules = new List<String>(guestSetByModule().keySet());
			if (modules.isEmpty() || !PublicSites.active().isEmpty()) {
				return null;
			}
			modules.sort();
			return finding(
				'public_site_missing',
				BarnHelp.text('Core', 'Core_PublicSite_MissingTitle'),
				BarnHelp.text('Core', 'Core_PublicSite_MissingDetail', new List<Object>{ String.join(modules, ', ') }),
				HealthCheckService.SEVERITY_WARNING
			);
		}
	}

	/** Site guest users missing a serving module's guest set, with the fix that gives them. */
	public class GuestAccessCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			List<String> scope = fixScope();
			if (scope.isEmpty()) {
				return null;
			}
			return finding(
					'public_site_guest_access',
					BarnHelp.text('Core', 'Core_PublicSite_GuestAccessTitle'),
					BarnHelp.text(
						'Core',
						'Core_PublicSite_GuestAccessDetail',
						new List<Object>{ String.join(scope, '; ') }
					),
					HealthCheckService.SEVERITY_WARNING
				)
				.withScope(scope)
				.withFix(
					BarnHelp.text('Core', 'Core_PublicSite_GuestAccessFix'),
					HealthCheckService.FIX_ACTION_PREFIX + FIX_KEY
				);
		}
	}

	/** A Site guest user that can read people or organizations, while a module serves public pages. */
	public class GuestReadsPeopleCheck implements HealthCheckService.Check {
		public HealthCheckService.Finding run() {
			if (guestSetByModule().isEmpty() || !guestsReadPeople()) {
				return null;
			}
			return finding(
				'public_site_guest_reads_people',
				BarnHelp.text('Core', 'Core_PublicSite_GuestReadsPeopleTitle'),
				BarnHelp.text('Core', 'Core_PublicSite_GuestReadsPeopleDetail'),
				HealthCheckService.SEVERITY_ERROR
			);
		}
	}
}
