/**
 * Finds the Setup Assistant extensions dependent packages installed, or answers that there are
 * none, which is the ordinary case in an org with Core alone. Each module
 * registers its class in its catalog row (`ModuleExtensions`), and a class that cannot be built
 * or does not implement the interface is treated as absent and logged, because the assistant
 * must open whatever a module does.
 */
@NamespaceAccessible
public with sharing class SetupAssistantExtensions {
	/** Every installed extension, in catalog order. */
	@NamespaceAccessible
	public static List<SetupAssistantExtension> findAll() {
		List<SetupAssistantExtension> extensions = new List<SetupAssistantExtension>();
		for (Object extension : ModuleExtensions.all(SetupAssistantExtension.class)) {
			extensions.add((SetupAssistantExtension) extension);
		}
		return extensions;
	}
}
