/**
 * Lets a module's tests stand in for Forms' catalog extension, since Apex tests of a module that
 * does not depend on Forms cannot rely on Forms being installed. Test only.
 */
@IsTest
@NamespaceAccessible
public class FormCatalogTestSupport {
	/** Makes the extension the one `FormCatalogExtensions` finds, or none when null, for the running test. */
	@NamespaceAccessible
	public static void install(FormCatalogExtension extension) {
		ModuleExtensions.stubForTest(FormCatalogExtension.class, 'Forms', extension, true);
	}
}
