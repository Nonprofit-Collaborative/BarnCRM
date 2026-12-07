/**
 * The namespace this package is running under, worked out at runtime.
 *
 * The namespace is deferred and will be registered later, at which point every
 * packaged tab, page, object, and page state parameter gains a prefix. Nothing may hard-code
 * either state: source that names `BarnCRM_Settings` breaks once the namespace exists, and
 * source that writes a prefix in front of it fails the namespace check today and breaks in an
 * unmanaged org.
 *
 * So the answer is asked for rather than assumed. In a managed package a class reports its
 * name as `namespace.ClassName`; with no namespace there is no dot, and the prefix is empty.
 *
 * Lightning web components must never build these names themselves. They read them from
 * Apex, which is why they appear on the report a controller returns.
 */
@NamespaceAccessible
public with sharing class NamespaceUtil {
	@TestVisible
	private static String cachedPrefix;

	/**
	 * The package prefix, `mynamespace__` in a managed package and empty everywhere else.
	 */
	@NamespaceAccessible
	public static String prefix() {
		if (cachedPrefix == null) {
			String className = NamespaceUtil.class.getName();
			cachedPrefix = className.contains('.') ? className.substringBefore('.') + '__' : '';
		}
		return cachedPrefix;
	}

	/**
	 * The namespace as setup objects store it in `NamespacePrefix` (`mynamespace`), or null
	 * when there is none, so `NamespacePrefix = :value` matches this package's own rows only.
	 */
	@NamespaceAccessible
	public static String namespacePrefix() {
		return String.isBlank(prefix()) ? null : prefix().removeEnd('__');
	}

	/**
	 * The address path of one of this package's Apex REST resources, from its `urlMapping`
	 * (`barncrm/connector/v1/hook`, with or without a leading slash). Salesforce serves a managed
	 * package's resource at `/services/apexrest/<namespace>/<urlMapping>` and an unmanaged one at
	 * `/services/apexrest/<urlMapping>`, so every address shown to an admin or called is built
	 * here, never written out.
	 */
	@NamespaceAccessible
	public static String restPath(String urlMapping) {
		return restPath(urlMapping, namespacePrefix());
	}

	/**
	 * The same path under a given namespace (none when blank), for a call to another org whose
	 * namespace may differ from this one's (an unmanaged install calling a managed one).
	 */
	@NamespaceAccessible
	public static String restPath(String urlMapping, String namespace) {
		String mapping = urlMapping == null ? '' : urlMapping.trim().removeStart('/');
		return '/services/apexrest/' + (String.isBlank(namespace) ? '' : namespace.trim() + '/') + mapping;
	}

	/**
	 * A packaged API name with whatever prefix this org needs, for example a tab or page name.
	 */
	@NamespaceAccessible
	public static String qualify(String apiName) {
		return String.isBlank(apiName) ? apiName : prefix() + apiName;
	}

	/**
	 * Packaged tab names as this org needs them, keyed by the name as written (`Record_Finder`), for the
	 * `c/barnTabs` module every package's Lightning components open tabs through. Every package
	 * shares one namespace, so one prefix serves Core's tabs and modules' alike.
	 */
	@AuraEnabled(cacheable=true)
	public static Map<String, String> tabApiNames(List<String> tabs) {
		Map<String, String> names = new Map<String, String>();
		for (String tab : tabs == null ? new List<String>() : tabs) {
			names.put(tab, qualify(tab));
		}
		return names;
	}

	/** Stands in for the org's global describe in tests, keyed by lower-case API name. */
	@TestVisible
	private static Map<String, Schema.SObjectType> describeOverride;

	/** Objects by trimmed lower-case name, null when absent, looked up once per transaction. */
	@TestVisible
	private static Map<String, Schema.SObjectType> typesByName = new Map<String, Schema.SObjectType>();

	/**
	 * The object a metadata row or setting names. Rows name objects without a prefix, so this
	 * package's own object (`prefix() + name`) is tried first, then the name exactly as written:
	 * a standard object, the subscriber's own object, or a name that already carries a prefix.
	 * There is no match on the part after some other prefix, which could pick another package's
	 * object (NPSP's `Address__c`). Null when nothing matches.
	 */
	@NamespaceAccessible
	public static Schema.SObjectType objectType(String apiName) {
		if (String.isBlank(apiName)) {
			return null;
		}
		String name = apiName.trim().toLowerCase();
		if (!typesByName.containsKey(name)) {
			Schema.SObjectType type = packagedObjectType(name);
			typesByName.put(name, type != null ? type : globalDescribe().get(name));
		}
		return typesByName.get(name);
	}

	/**
	 * This package's own object of that name, or null. Never the subscriber's object or another
	 * package's, even when its name ends the same way, so it is safe for asking whether a
	 * BarnCRM object is in the org.
	 */
	@NamespaceAccessible
	public static Schema.SObjectType packagedObjectType(String apiName) {
		if (String.isBlank(apiName)) {
			return null;
		}
		return globalDescribe().get(qualify(apiName.trim()).toLowerCase());
	}

	/**
	 * A field of an object by its unprefixed name, as `objectType` finds objects (N10):
	 * this package's field (`prefix() + name`) first, then the name as written (a standard
	 * field, or the subscriber's own). A describe field map is keyed by the full name, so a
	 * literal `fields.getMap().get('Amount__c')` finds nothing once the namespace exists. Null
	 * when neither is there.
	 */
	@NamespaceAccessible
	public static Schema.SObjectField field(Schema.SObjectType type, String localName) {
		return type == null
			? null
			: field(type.getDescribe(SObjectDescribeOptions.DEFERRED).fields.getMap(), localName);
	}

	/** The same lookup in a describe field map the caller already holds. */
	@NamespaceAccessible
	public static Schema.SObjectField field(Map<String, Schema.SObjectField> fields, String localName) {
		if (fields == null || String.isBlank(localName)) {
			return null;
		}
		String name = localName.trim();
		Schema.SObjectField packaged = String.isBlank(prefix()) ? null : fields.get(qualify(name));
		return packaged != null ? packaged : fields.get(name);
	}

	/**
	 * The key a populated field map (`SObject.getPopulatedFieldsAsMap()`) holds for a field named
	 * without a prefix, or null when the record does not carry it. The map is keyed by the full,
	 * case-sensitive API name, so `get('Contact__c')` misses the package's field once the
	 * namespace exists: this package's field (`prefix() + name`) is tried first, then the name as
	 * written (a standard field, or the subscriber's own).
	 */
	public static String populatedKey(Map<String, Object> values, String localName) {
		if (values == null || String.isBlank(localName)) {
			return null;
		}
		String name = localName.trim();
		if (String.isNotBlank(prefix()) && values.containsKey(qualify(name))) {
			return qualify(name);
		}
		return values.containsKey(name) ? name : null;
	}

	/** A populated field's value by its unprefixed name, found as `populatedKey` finds it. */
	@NamespaceAccessible
	public static Object populated(Map<String, Object> values, String localName) {
		String key = populatedKey(values, localName);
		return key == null ? null : values.get(key);
	}

	/** The same value read straight from a record. */
	@NamespaceAccessible
	public static Object populated(SObject record, String localName) {
		return record == null ? null : populated(record.getPopulatedFieldsAsMap(), localName);
	}

	/** A field's label, from `field`, or the name given when there is no such field. */
	@NamespaceAccessible
	public static String fieldLabel(Schema.SObjectType type, String localName) {
		Schema.SObjectField found = field(type, localName);
		return found == null ? localName : found.getDescribe().getLabel();
	}

	/**
	 * The describe of an object named by a row, setting or query, found as `objectType` finds
	 * it, or null when there is none. Use it in place of `Schema.describeSObjects` with a name
	 * that has no prefix, which throws for a packaged object once the namespace exists.
	 */
	@NamespaceAccessible
	public static Schema.DescribeSObjectResult describe(String apiName) {
		Schema.SObjectType type = objectType(apiName);
		return type == null ? null : type.getDescribe(SObjectDescribeOptions.DEFERRED);
	}

	/**
	 * The org's global describe, read once per transaction. Building it costs about 12 ms of
	 * CPU in an org with a thousand objects and one save used to ask for it ten times or more,
	 * while the objects an org has cannot change within a transaction. A stub always wins.
	 */
	@TestVisible
	private static Map<String, Schema.SObjectType> orgDescribe;

	/** The user `orgDescribe` was read as (a test's `System.runAs` changes it). */
	private static Id orgDescribeUserId;

	/**
	 * The org's global describe, the same map `Schema.getGlobalDescribe()` returns, read once per
	 * transaction and running user: the describe is filtered by the running user's licences,
	 * so a test's `System.runAs` reads it afresh. Every class asks here rather than
	 * calling `Schema.getGlobalDescribe()` itself. Callers read the map and never change it.
	 */
	@NamespaceAccessible
	public static Map<String, Schema.SObjectType> globalDescribe() {
		if (describeOverride != null) {
			return describeOverride;
		}
		Id runningUserId = UserInfo.getUserId();
		if (orgDescribe == null || orgDescribeUserId != runningUserId) {
			orgDescribe = Schema.getGlobalDescribe();
			orgDescribeUserId = runningUserId;
		}
		return orgDescribe;
	}

	/** The record identifier the text holds, trimmed, or null when it holds none. */
	@NamespaceAccessible
	public static Id idOf(String text) {
		return idOf(text, null);
	}

	/**
	 * The record identifier the text holds, trimmed, or null when it is blank, not an
	 * identifier, or (when `expected` is given) another object's.
	 */
	@NamespaceAccessible
	public static Id idOf(String text, Schema.SObjectType expected) {
		Id found;
		try {
			found = String.isBlank(text) ? null : Id.valueOf(text.trim());
		} catch (Exception notAnId) {
			return null;
		}
		return found == null || expected == null || found.getSObjectType() == expected ? found : null;
	}

	/**
	 * An Apex class by name: in this package's namespace first, then with none (today, and
	 * unmanaged deploys), or null when neither is visible. A class name is not an API name, so
	 * the prefix goes in without its `__` (dynamic-apex.md section 3). Every "find the module's
	 * class by name" seam resolves through this one place.
	 */
	@NamespaceAccessible
	public static Type resolveType(String className) {
		if (String.isBlank(className)) {
			return null;
		}
		String packagePrefix = prefix();
		Type found = String.isBlank(packagePrefix) ? null : Type.forName(packagePrefix.removeEnd('__'), className);
		return found == null ? Type.forName(className) : found;
	}

	/**
	 * A module's class built by name for an extension seam, or null when it is not installed.
	 * A class that does not implement `expected` or cannot be built is logged under `context` and
	 * answered as null too, so the seam carries on as if the module were absent. The caller
	 * casts the result to `expected`.
	 */
	@NamespaceAccessible
	public static Object build(String className, Type expected, String context) {
		Type found = resolveType(className);
		if (found == null) {
			return null;
		}
		if (!expected.isAssignableFrom(found)) {
			ErrorLogger.log(new System.TypeException(className + ' does not implement ' + expected.getName()), context);
			return null;
		}
		try {
			return found.newInstance();
		} catch (Exception cannotBuild) {
			ErrorLogger.log(cannotBuild, context);
			return null;
		}
	}

	/**
	 * The key a page state parameter has to use. Lightning namespaces these too: a package
	 * with no namespace uses the `c__` prefix, and a managed package uses its own.
	 */
	@NamespaceAccessible
	public static String stateKey(String parameterName) {
		if (String.isBlank(parameterName)) {
			return parameterName;
		}
		String packagePrefix = prefix();
		return String.isBlank(packagePrefix) ? 'c__' + parameterName : packagePrefix + parameterName;
	}
}
