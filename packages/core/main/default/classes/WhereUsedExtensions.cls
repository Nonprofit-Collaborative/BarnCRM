/**
 * Finds the Where Used extensions dependent packages installed: the Rollup
 * Builder module's rollup definitions, Giving's gift import columns, Programs' eligibility rules,
 * Logic Models' computed indicators and the Connector's recipes (Find steps and the saved maps
 * they link), each registered in its module's catalog row (`ModuleExtensions`). Funders stores
 * no field names, so it has none. A failure is logged: Where Used must still answer for Core
 * when a module cannot.
 */
@NamespaceAccessible
public with sharing class WhereUsedExtensions {
	/** Every installed extension, by module, in catalog order. */
	@NamespaceAccessible
	public static Map<String, WhereUsedExtension> findAll() {
		Map<String, WhereUsedExtension> byName = new Map<String, WhereUsedExtension>();
		Map<String, Object> byModule = ModuleExtensions.byModule(WhereUsedExtension.class);
		for (String module : byModule.keySet()) {
			byName.put(module, (WhereUsedExtension) byModule.get(module));
		}
		return byName;
	}
}
