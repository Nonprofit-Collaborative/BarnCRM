/**
 * Finds the person erasure extensions dependent packages installed, each registered in its module's
 * catalog row (`ModuleExtensions`), and adds Core's own archive (`ArchiveErasureExtension`).
 *
 * One rule differs from the other seams on purpose: an extension that is installed but cannot be
 * built, or does not implement the interface, refuses the erasure. Leaving it out would erase
 * the person in Core and report done while the module's records about them stayed.
 */
@NamespaceAccessible
public with sharing class PersonErasureExtensions {
	/**
	 * Every installed extension, in catalog order, then the archive.
	 * Throws `PersonErasure.ErasureException` when one is installed but unusable.
	 */
	@NamespaceAccessible
	public static List<PersonErasureExtension> installed() {
		List<String> unusable = ModuleExtensions.unusable(PersonErasureExtension.class);
		if (!unusable.isEmpty()) {
			throw new PersonErasure.ErasureException(
				String.format(BarnHelp.text('Core', 'Core_Erase_ExtensionFailed'), new List<String>{ unusable[0] })
			);
		}
		Map<String, Object> byModule = ModuleExtensions.byModule(PersonErasureExtension.class);
		List<PersonErasureExtension> result = new List<PersonErasureExtension>();
		for (Object extension : byModule.values()) {
			result.add((PersonErasureExtension) extension);
		}
		result.add(new ArchiveErasureExtension());
		return result;
	}
}
