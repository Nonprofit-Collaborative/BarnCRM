/**
 * The guard for the org connection `Barn_Org_Connection`: the running job's session goes out
 * through it only while it points at this org. Every class that calls the org's own APIs
 * through the connection (OrgMetadataApi, ImportNewFieldService, Integration Builder's integration
 * user) asks here first. Only a queued job calls those APIs: a Lightning session cannot.
 */
@NamespaceAccessible
public with sharing class OrgToolingApi {
	public class ToolingException extends Exception {
	}

	/** Set by a test: the org connection's URL, as if an admin had changed it in Setup. */
	@TestVisible
	private static String connectionUrlForTest;

	/**
	 * The running job's session, for a call through the org connection `Barn_Org_Connection`
	 * only, and only while the connection's URL is this org's own address. Set Up Connection
	 * creates it with this org's My Domain, but an admin can change the URL in Setup later, and
	 * the session must never go anywhere else (security review: session ids in callouts). Every
	 * class that sends the session through the connection asks here; it throws, before any
	 * callout, when the URL names another host.
	 */
	@NamespaceAccessible
	public static String connectionSession() {
		String ownHost = URL.getOrgDomainUrl().getHost();
		String target = connectionUrlForTest;
		if (target == null && !Test.isRunningTest()) {
			// The connection is a SecuredEndpoint named credential, whose Endpoint SOQL returns
			// as null; the Connect API returns its callout URL.
			try {
				target = ConnectApi.NamedCredentials.getNamedCredential(ImportNewFieldService.CONNECTION).calloutUrl;
			} catch (Exception notFound) {
				target = null;
			}
		}
		// A test org has no connection; its callouts are mocked and go nowhere.
		if (target == null && Test.isRunningTest()) {
			target = URL.getOrgDomainUrl().toExternalForm();
		}
		String host = hostOf(target);
		if (host == null || !host.equalsIgnoreCase(ownHost)) {
			throw new ToolingException(
				BarnHelp.text(
					'Core',
					'Core_OrgConnection_NotThisOrg',
					new List<Object>{ host ?? String.valueOf(target), ownHost }
				)
			);
		}
		return UserInfo.getSessionId();
	}

	private static String hostOf(String address) {
		try {
			return String.isBlank(address) ? null : new URL(address.trim()).getHost();
		} catch (Exception notAnAddress) {
			return null;
		}
	}
}
