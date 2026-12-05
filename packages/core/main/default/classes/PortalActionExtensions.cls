/**
 * Finds the portal action extensions modules installed: Volunteers, Event
 * Management, Governance Hub, Scholarships, Memberships and
 * Giving's Pay Online, each registered in its catalog row (`ModuleExtensions`). A
 * failure is logged: a portal works without any module's actions.
 */
@NamespaceAccessible
public with sharing class PortalActionExtensions {
	/** The installed extension offering this action, or null when no installed module does. */
	@NamespaceAccessible
	public static PortalActionExtension forAction(String actionName) {
		if (String.isBlank(actionName)) {
			return null;
		}
		for (Object found : ModuleExtensions.all(PortalActionExtension.class)) {
			PortalActionExtension extension = (PortalActionExtension) found;
			try {
				Set<String> names = extension.actionNames();
				if (names != null && names.contains(actionName)) {
					return extension;
				}
			} catch (Exception failed) {
				ErrorLogger.log(failed, 'PortalActionExtensions.forAction');
			}
		}
		return null;
	}
}
