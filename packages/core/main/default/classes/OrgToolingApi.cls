/**
 * The org's own Tooling API, called through the org connection `Barn_Org_Connection`
 * with the running job's session, for the Automation tab's scan, deactivation and restore,
 * and its REST API for the running user's report subscriptions (ADR
 * "Duplicate Rules Starter and report subscriptions through the org connection"). Only a queued
 * job calls it: a Lightning session cannot call the API.
 */
@NamespaceAccessible
public with sharing class OrgToolingApi {
	@TestVisible
	private static final String BASE =
		'callout:' +
		ImportNewFieldService.CONNECTION +
		'/services/data/v' +
		ImportNewFieldService.API_VERSION +
		'/';
	private static final Integer TIMEOUT_MS = 20000;

	public class ToolingException extends Exception {
	}

	/** The rows of a Tooling query, as maps; the first page only (2,000 rows at most). */
	public static List<Object> query(String soql) {
		Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(
			send('GET', 'tooling/query/?q=' + EncodingUtil.urlEncode(soql, 'UTF-8'), null)
		);
		return (List<Object>) body.get('records');
	}

	/** One record of a Tooling object, with its Metadata. */
	public static Map<String, Object> read(String objectName, String recordId) {
		return (Map<String, Object>) JSON.deserializeUntyped(
			send('GET', 'tooling/sobjects/' + objectName + '/' + recordId, null)
		);
	}

	/** A call to the org's REST API; `path` follows `/services/data/vXX.0/`. Returns the body. */
	@NamespaceAccessible
	public static String rest(String method, String path, String body) {
		return send(method, path, body);
	}

	/** Saves new Metadata on a Tooling record. */
	public static void updateMetadata(String objectName, String recordId, Map<String, Object> metadata) {
		send(
			'PATCH',
			'tooling/sobjects/' + objectName + '/' + recordId,
			JSON.serialize(new Map<String, Object>{ 'Metadata' => metadata })
		);
	}

	/** Values for a query's `IN (...)`, each quoted and escaped; `''` when there are none. */
	public static String quoted(Set<String> values) {
		List<String> parts = new List<String>();
		for (String value : values) {
			parts.add('\'' + String.escapeSingleQuotes(value) + '\'');
		}
		return parts.isEmpty() ? '\'\'' : String.join(parts, ',');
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

	// The call already goes through the named credential Barn_Org_Connection; it adds no
	// authorization header, so the job's own session is sent, as ImportNewFieldService
	// sends it in the SOAP header, once `connectionSession` has checked that the connection points
	// at this org. No stored secret is involved.
	@SuppressWarnings('PMD.ApexSuggestUsingNamedCred')
	private static String send(String method, String path, String body) {
		HttpRequest call = new HttpRequest();
		call.setEndpoint(BASE + path);
		call.setMethod(method);
		call.setTimeout(TIMEOUT_MS);
		call.setHeader('Authorization', 'Bearer ' + connectionSession());
		call.setHeader('Content-Type', 'application/json');
		if (body != null) {
			call.setBody(body);
		}
		HttpResponse response = new Http().send(call);
		Integer status = response.getStatusCode();
		if (status >= 200 && status < 300) {
			return response.getBody();
		}
		throw new ToolingException(errorText(response));
	}

	/** The API's own message ("[{"message":..., "errorCode":...}]"), else the HTTP status. */
	@TestVisible
	private static String errorText(HttpResponse response) {
		try {
			List<Object> errors = (List<Object>) JSON.deserializeUntyped(response.getBody());
			List<String> messages = new List<String>();
			for (Object each : errors) {
				messages.add(String.valueOf(((Map<String, Object>) each).get('message')));
			}
			return String.join(messages, ' ');
		} catch (Exception notJson) {
			return response.getStatusCode() + ' ' + response.getStatus();
		}
	}
}
