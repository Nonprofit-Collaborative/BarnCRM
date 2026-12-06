/**
 * Finds the public page extensions modules installed:
 * event pages, volunteer shift pages and appeal donation pages, each
 * registered in its module's catalog row (`ModuleExtensions`). A failure is logged and answered
 * as "no page": a public address never shows an error's detail. A module turned off in the
 * Module Manager is passed over, so its pages answer as "no page" too.
 */
@NamespaceAccessible
public with sharing class PublicPageExtensions {
	/**
	 * Whether the page being built was asked for with a signed claim the host checked. A page for a person's own record shows only then.
	 */
	private static Boolean signedRequest = false;

	/** The module key of the package that serves public pages (BarnCRM Forms). */
	private static final String HOST_MODULE = 'Forms';

	/** Set by tests: whether a host is installed. */
	@TestVisible
	private static Boolean hostForTest;

	/**
	 * Lets a module's test say whether a host is installed (`@TestVisible` does not cross a
	 * package boundary); null resolves by name again. Ignored outside tests.
	 */
	@NamespaceAccessible
	public static void setHostInstalledForTest(Boolean installed) {
		if (Test.isRunningTest()) {
			hostForTest = installed;
		}
	}

	/** Whether a package that serves public pages (BarnCRM Forms) is installed. */
	@NamespaceAccessible
	public static Boolean hostInstalled() {
		if (hostForTest != null) {
			return hostForTest;
		}
		for (ModuleManagerService.ModuleStatus module : ModuleManagerService.getModules()) {
			if (HOST_MODULE.equalsIgnoreCase(module.getName())) {
				return module.getStatus() != ModuleManagerService.STATUS_NOT_INSTALLED;
			}
		}
		return false;
	}

	/** One record's public page, or null when no module publishes it. */
	@NamespaceAccessible
	public static Map<String, Object> page(Id recordId) {
		return page(recordId, false);
	}

	/**
	 * One record's public page, saying whether the host checked a signed claim for it; a module
	 * reads that with `isSignedRequest()` while building the page.
	 */
	@NamespaceAccessible
	public static Map<String, Object> page(Id recordId, Boolean signed) {
		signedRequest = signed == true;
		try {
			return findPage(recordId);
		} finally {
			signedRequest = false;
		}
	}

	/** Whether the page being built was asked for with a checked signed claim. */
	@NamespaceAccessible
	public static Boolean isSignedRequest() {
		return signedRequest;
	}

	private static Map<String, Object> findPage(Id recordId) {
		if (recordId == null) {
			return null;
		}
		Schema.SObjectType type = recordId.getSObjectType();
		for (PublicPageExtension extension : installed()) {
			try {
				if (extension.handles(type) == true) {
					return extension.page(recordId);
				}
			} catch (Exception failed) {
				ErrorLogger.log(failed, 'PublicPageExtensions.page', recordId);
				return null;
			}
		}
		return null;
	}

	/** The public list of one kind of page, or null when no module offers it. */
	@NamespaceAccessible
	public static Map<String, Object> listPage(String kind) {
		if (String.isBlank(kind)) {
			return null;
		}
		for (PublicPageExtension extension : installed()) {
			try {
				if (kind.trim().equalsIgnoreCase(extension.kind())) {
					return extension.listPage();
				}
			} catch (Exception failed) {
				ErrorLogger.log(failed, 'PublicPageExtensions.listPage');
				return null;
			}
		}
		return null;
	}

	/**
	 * Starts the checkout of the module whose page the record is on, when that module takes
	 * payments. Null when no module
	 * publishes the record or it takes no payment. A failure is raised for the host to log and
	 * answer, since the form must then not be stored.
	 */
	@NamespaceAccessible
	public static Map<String, Object> startCheckout(Id recordId, Map<String, Object> answers, String returnUrl) {
		if (recordId == null) {
			return null;
		}
		Schema.SObjectType type = recordId.getSObjectType();
		for (PublicPageExtension extension : installed()) {
			if (extension.handles(type) == true) {
				return extension instanceof PublicCheckoutExtension
					? ((PublicCheckoutExtension) extension).startCheckout(recordId, answers, returnUrl)
					: null;
			}
		}
		return null;
	}

	/**
	 * The extensions of installed modules that are on: a module turned off in the Module Manager
	 * serves no public page, list or checkout until it is turned on again.
	 */
	private static List<PublicPageExtension> installed() {
		Set<String> off = ModuleManagerService.turnedOff();
		List<PublicPageExtension> found = new List<PublicPageExtension>();
		Map<String, Object> byModule = ModuleExtensions.byModule(PublicPageExtension.class);
		for (String moduleKey : byModule.keySet()) {
			if (!off.contains(moduleKey.toLowerCase())) {
				found.add((PublicPageExtension) byModule.get(moduleKey));
			}
		}
		return found;
	}
}
