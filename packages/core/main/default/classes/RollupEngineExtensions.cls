/**
 * Finds Rollup Builder's engine (`RollupsEngineExtension`), or answers that there is none, which
 * Core's tests use to see an org without it. The engine itself does nothing while Rollup
 * Builder is turned off in BarnCRM Settings.
 *
 * Found by namespace and class name, as `ModuleExtensions` finds the other seams.
 * A class that cannot be built, or does not implement the interface, is treated as
 * absent and logged: a save, a merge or the home page must not fail over totals Core can do
 * without.
 */
public with sharing class RollupEngineExtensions {
	/** The engine's class name. */
	public static final String EXTENSION_CLASS = 'RollupsEngineExtension';

	/** Injected by Core's tests, to see what a save or merge asks of the engine. */
	@TestVisible
	private static RollupEngineExtension extensionOverride;

	/** Set by Core's tests to see the org as having no engine. */
	@TestVisible
	private static Boolean noneForTest = false;

	private static Boolean looked = false;
	private static RollupEngineExtension found;

	/** The engine, or null when it cannot be built. Looked up once. */
	public static RollupEngineExtension find() {
		if (extensionOverride != null) {
			return extensionOverride;
		}
		if (noneForTest == true) {
			return null;
		}
		if (!looked) {
			found = resolve(EXTENSION_CLASS);
			looked = true;
		}
		return found;
	}

	@TestVisible
	private static RollupEngineExtension resolve(String className) {
		return (RollupEngineExtension) NamespaceUtil.build(
			className,
			RollupEngineExtension.class,
			'RollupEngineExtensions.resolve'
		);
	}
}
