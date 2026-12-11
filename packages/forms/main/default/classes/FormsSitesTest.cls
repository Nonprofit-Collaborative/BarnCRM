/**
 * The public form page is named on a Site as the platform names it, with the package prefix once
 * there is one.
 */
@IsTest(testFor='ApexClass:FormsSites')
private class FormsSitesTest {
	@IsTest
	static void thePublicPageIsNamedWithThePackagePrefix() {
		// runs-as: deploying user (names only, no DML or SOQL)
		String prefix = NamespaceUtil.prefix();
		Assert.areEqual('/' + prefix + 'FormsPublic', FormsSites.pagePath(), 'The page path');
		Assert.areEqual(
			String.isBlank(prefix) ? 'c' : prefix.removeEnd('__'),
			new FormPublicController().lightningNamespace,
			'The Lightning namespace the page loads its components from'
		);
	}
}
