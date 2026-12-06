/**
 * Where the public form page sits on a Salesforce Site. The Sites themselves, their addresses
 * and their guest users, are read once for every public feature by Core's `PublicSites`.
 */
public with sharing class FormsSites {
	/**
	 * The public form page's path on a Site: `/FormsPublic`, or with the package prefix once
	 * there is one, as the platform names the page. The platform gives the page's address in
	 * lower case; Site paths ignore case, so the name is written as the page has it.
	 */
	public static String pagePath() {
		String name = Page.FormsPublic.getUrl().substringAfterLast('/');
		return '/' + name.removeEndIgnoreCase('FormsPublic') + 'FormsPublic';
	}
}
