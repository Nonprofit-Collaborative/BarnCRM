/**
 * A portal template: the JSON parsed and checked against this org's schema. The same shape
 * is checked in the client by `portal-client/src/template.js`; this class is the one the server
 * trusts. A template that fails any check is refused whole, never partly used.
 *
 * Shape (`schemaVersion` 1): `{ key, title, requiresModules: [..], pages: [{ key, title, kind:
 * person | related | catalog, object, personField, fields: [{ field, label, edit, required, scan }],
 * where: [{ field, op, value }], orderBy, limit, search, download, calendar: { title, start, end,
 * location }, personScope: { field, object, personField, valueField, where }, actions: ["update",
 * "create", { extension, label }] }] }`. `personScope`, `calendar`, `download` and `scan` are
 * optional page keys.
 */
public with sharing class PortalTemplate {
	public static final Integer SCHEMA_VERSION = 1;
	public static final String KIND_PERSON = 'person';
	public static final String KIND_RELATED = 'related';
	public static final String KIND_CATALOG = 'catalog';
	/** Where values read when the page is queried: today's date (midnight), and now. */
	public static final String TODAY = 'TODAY';
	public static final String NOW = 'NOW';
	private static final Integer MAX_PAGES = 20;
	private static final Integer MAX_FIELDS = 40;
	private static final Integer MAX_ROWS = 200;
	private static final Set<String> OPS = new Set<String>{
		'equals',
		'notEquals',
		'greaterOrEqual',
		'lessOrEqual',
		'isBlank',
		'isNotBlank'
	};
	/** Portal Builder's own objects, which no template may name. */
	private static final Set<String> OWN_OBJECTS = new Set<String>{
		'portal__c',
		'portal_access__c',
		'portal_session__c'
	};
	/** Field types a person may edit. Lookups, formulas and system fields never are. */
	private static final Set<Schema.DisplayType> EDITABLE_TYPES = new Set<Schema.DisplayType>{
		Schema.DisplayType.STRING,
		Schema.DisplayType.TEXTAREA,
		Schema.DisplayType.EMAIL,
		Schema.DisplayType.PHONE,
		Schema.DisplayType.URL,
		Schema.DisplayType.DATE,
		Schema.DisplayType.DATETIME,
		Schema.DisplayType.BOOLEAN,
		Schema.DisplayType.DOUBLE,
		Schema.DisplayType.INTEGER,
		Schema.DisplayType.PICKLIST,
		Schema.DisplayType.MULTIPICKLIST
	};

	/** Why a template cannot be used; the message names the page and field. */
	public class TemplateException extends Exception {
	}

	public String key;
	public String title;
	public List<String> requiresModules = new List<String>();
	public List<PageSpec> pages = new List<PageSpec>();

	public class PageSpec {
		public String key;
		public String title;
		public String kind;
		public Schema.SObjectType objectType;
		public String personField;
		/** True when the person is reached through one parent (`Parent__r.Contact__c`): read only. */
		public Boolean personViaParent = false;
		public List<FieldSpec> fields = new List<FieldSpec>();
		public List<Condition> conditions = new List<Condition>();
		public String orderBy;
		public Integer rowLimit = 50;
		public Boolean canUpdate = false;
		public Boolean canCreate = false;
		/** The client shows a search box that filters the records already sent. */
		public Boolean search = false;
		/** The client offers Download CSV of the records shown. */
		public Boolean download = false;
		/** Add to Calendar: `title`, `start`, `end`, `location`, each a field path on the page. */
		public Map<String, String> calendar;
		/** A catalog page limited to records tied to the person through another object. */
		public ScopeSpec scope;
		public Map<String, String> extensionLabels = new Map<String, String>();

		public FieldSpec field(String path) {
			for (FieldSpec spec : fields) {
				if (spec.path.equalsIgnoreCase(path)) {
					return spec;
				}
			}
			return null;
		}
	}

	public class FieldSpec {
		public String path;
		public String label;
		public Boolean edit = false;
		public Boolean required = false;
		/** The client's add and edit form offers Scan (a QR code) for this text field. */
		public Boolean scan = false;
		/** The field itself, or for `Parent__r.Name` the parent's field. */
		public Schema.DescribeFieldResult describe;
	}

	/**
	 * `personScope`: the page shows records whose `field` is one of the `valueField` values of
	 * the scope object's records whose `personField` is the person and that pass `conditions`.
	 */
	public class ScopeSpec {
		public String field;
		public Schema.SObjectType objectType;
		public String personField;
		public String valueField;
		public List<Condition> conditions = new List<Condition>();
	}

	public class Condition {
		public String field;
		public String op;
		/** Typed for the field at parse time, or the word TODAY or NOW, read when queried. */
		public Object value;
		public Schema.DisplayType fieldType;
	}

	/** Parses and checks a template, or throws TemplateException saying what is wrong. */
	public static PortalTemplate parse(String source) {
		return parse(source, false);
	}

	/**
	 * The same for a template being saved, except that a field marked `edit` which only the
	 * running user's own access stops them editing is kept, so `accessGaps` can name it with
	 * everything else they lack.
	 */
	public static PortalTemplate parseForSaving(String source) {
		return parse(source, true);
	}

	private static PortalTemplate parse(String source, Boolean saving) {
		if (String.isBlank(source)) {
			throw new TemplateException('The portal has no template');
		}
		Map<String, Object> root;
		try {
			root = (Map<String, Object>) JSON.deserializeUntyped(source);
		} catch (Exception notJson) {
			throw new TemplateException('The template is not valid JSON');
		}
		if (asInteger(root.get('schemaVersion')) != SCHEMA_VERSION) {
			throw new TemplateException('schemaVersion must be ' + SCHEMA_VERSION);
		}
		PortalTemplate template = new PortalTemplate();
		template.key = asText(root.get('key'));
		template.title = asText(root.get('title'));
		for (Object module : asList(root.get('requiresModules'))) {
			template.requiresModules.add(String.valueOf(module));
		}
		List<Object> pages = asList(root.get('pages'));
		if (pages.isEmpty() || pages.size() > MAX_PAGES) {
			throw new TemplateException('A template has 1 to ' + MAX_PAGES + ' pages');
		}
		Set<String> keys = new Set<String>();
		for (Object raw : pages) {
			PageSpec page = parsePage(asMap(raw, 'page'), saving);
			if (!keys.add(page.key)) {
				throw new TemplateException('Two pages have the key ' + page.key);
			}
			template.pages.add(page);
		}
		return template;
	}

	/** The page with this key, or null. */
	public PageSpec page(String pageKey) {
		for (PageSpec candidate : pages) {
			if (candidate.key == pageKey) {
				return candidate;
			}
		}
		return null;
	}

	/**
	 * What the running user cannot do themselves that these pages do: read each object and each
	 * field shown, filtered or sorted on, edit each field marked `edit`, edit the object where a
	 * page updates it and create it where a page creates. Each is a phrase naming the object and
	 * field by label, listed once; empty when nothing is missing.
	 */
	public List<String> accessGaps() {
		Set<String> gaps = new Set<String>();
		for (PageSpec page : pages) {
			List<String> read = new List<String>{ page.personField };
			for (FieldSpec spec : page.fields) {
				read.add(spec.path);
			}
			if (page.orderBy != null) {
				read.add(page.orderBy.substringBefore(' '));
			}
			if (page.scope != null) {
				read.add(page.scope.field);
				addReadGaps(
					page.scope.objectType,
					new List<String>{ page.scope.personField, page.scope.valueField },
					page.scope.conditions,
					gaps
				);
			}
			addReadGaps(page.objectType, read, page.conditions, gaps);
			addWriteGaps(page, gaps);
		}
		return new List<String>(gaps);
	}

	private static void addReadGaps(
		Schema.SObjectType objectType,
		List<String> paths,
		List<Condition> conditions,
		Set<String> gaps
	) {
		List<String> read = new List<String>(paths);
		for (Condition condition : conditions) {
			read.add(condition.field);
		}
		addObjectReadGap(objectType, gaps);
		Map<String, Schema.SObjectField> fieldMap = objectType.getDescribe().fields.getMap();
		for (String path : read) {
			if (String.isBlank(path)) {
				continue;
			}
			if (path.contains('.')) {
				// The value comes through the lookup, from the parent.
				Schema.DescribeFieldResult link = lookupOf(objectType, fieldMap, path);
				Schema.SObjectType parentType = link.getReferenceTo()[0];
				addFieldReadGap(link, objectType, gaps);
				addObjectReadGap(parentType, gaps);
				addFieldReadGap(parentFieldOf(objectType, fieldMap, path), parentType, gaps);
			} else {
				addFieldReadGap(describePath(path, objectType, fieldMap), objectType, gaps);
			}
		}
	}

	private static void addWriteGaps(PageSpec page, Set<String> gaps) {
		Schema.DescribeSObjectResult described = page.objectType.getDescribe();
		if (page.canUpdate && !described.isUpdateable()) {
			gaps.add(BarnHelp.text('Portal', 'Portal_Save_GapEdit', new List<Object>{ described.getLabelPlural() }));
		}
		if (page.canCreate && !described.isCreateable()) {
			gaps.add(BarnHelp.text('Portal', 'Portal_Save_GapCreate', new List<Object>{ described.getLabelPlural() }));
		}
		for (FieldSpec spec : page.fields) {
			if (spec.edit && !spec.describe.isUpdateable()) {
				gaps.add(BarnHelp.text('Portal', 'Portal_Save_GapEditField', labelsOf(spec.describe, page.objectType)));
			}
		}
	}

	private static void addObjectReadGap(Schema.SObjectType objectType, Set<String> gaps) {
		Schema.DescribeSObjectResult described = objectType.getDescribe();
		if (!described.isAccessible()) {
			gaps.add(BarnHelp.text('Portal', 'Portal_Save_GapRead', new List<Object>{ described.getLabelPlural() }));
		}
	}

	private static void addFieldReadGap(
		Schema.DescribeFieldResult field,
		Schema.SObjectType objectType,
		Set<String> gaps
	) {
		if (!field.isAccessible()) {
			gaps.add(BarnHelp.text('Portal', 'Portal_Save_GapReadField', labelsOf(field, objectType)));
		}
	}

	private static List<Object> labelsOf(Schema.DescribeFieldResult field, Schema.SObjectType objectType) {
		return new List<Object>{ field.getLabel(), objectType.getDescribe().getLabelPlural() };
	}

	private static PageSpec parsePage(Map<String, Object> raw, Boolean saving) {
		PageSpec page = new PageSpec();
		page.key = asText(raw.get('key'));
		page.title = asText(raw.get('title'));
		page.kind = asText(raw.get('kind'));
		if (String.isBlank(page.key) || !page.key.isAlphanumeric()) {
			throw new TemplateException('Each page needs a key of letters and numbers');
		}
		String at = 'Page ' + page.key + ': ';
		if (page.kind == KIND_PERSON) {
			page.objectType = Contact.SObjectType;
		} else if (page.kind == KIND_RELATED || page.kind == KIND_CATALOG) {
			page.objectType = customObject(asText(raw.get('object')), at);
		} else {
			throw new TemplateException(at + 'kind must be person, related or catalog');
		}
		Map<String, Schema.SObjectField> fieldMap = page.objectType.getDescribe().fields.getMap();
		if (page.kind == KIND_RELATED) {
			page.personField = asText(raw.get('personField'));
			page.personViaParent = page.personField != null && page.personField.contains('.');
			if (!isPersonLink(page.personField, page.objectType, fieldMap)) {
				throw new TemplateException(at + 'personField must be a lookup to Contact');
			}
		}
		List<Object> fields = asList(raw.get('fields'));
		if (fields.isEmpty() || fields.size() > MAX_FIELDS) {
			throw new TemplateException(at + 'list 1 to ' + MAX_FIELDS + ' fields');
		}
		for (Object rawField : fields) {
			page.fields.add(parseField(asMap(rawField, 'field'), page, fieldMap, at, saving));
		}
		for (Object rawCondition : asList(raw.get('where'))) {
			page.conditions.add(parseCondition(asMap(rawCondition, 'where test'), fieldMap, at));
		}
		if (page.kind == KIND_CATALOG && page.conditions.isEmpty()) {
			throw new TemplateException(at + 'a catalog page needs at least one where test');
		}
		parseOrder(page, asText(raw.get('orderBy')), fieldMap, at);
		Integer rows = asInteger(raw.get('limit'));
		if (rows != null) {
			page.rowLimit = Math.max(1, Math.min(rows, MAX_ROWS));
		}
		parseActions(page, asList(raw.get('actions')), at);
		page.search = raw.get('search') == true;
		page.download = raw.get('download') == true;
		if (raw.get('calendar') != null) {
			page.calendar = parseCalendar(asMap(raw.get('calendar'), 'calendar'), page, at);
		}
		if (raw.get('personScope') != null) {
			if (page.kind != KIND_CATALOG) {
				throw new TemplateException(at + 'personScope is for catalog pages');
			}
			page.scope = parseScope(asMap(raw.get('personScope'), 'personScope'), page, fieldMap, at);
		}
		return page;
	}

	/** Each calendar entry names a field already on the page; title and a date start are needed. */
	private static Map<String, String> parseCalendar(Map<String, Object> raw, PageSpec page, String at) {
		Map<String, String> calendar = new Map<String, String>();
		for (String part : new List<String>{ 'title', 'start', 'end', 'location' }) {
			String path = asText(raw.get(part));
			if (String.isBlank(path)) {
				continue;
			}
			FieldSpec spec = page.field(path);
			Boolean isTime =
				spec != null &&
				(spec.describe.getType() == Schema.DisplayType.DATE ||
				spec.describe.getType() == Schema.DisplayType.DATETIME);
			if (spec == null || ((part == 'start' || part == 'end') && !isTime)) {
				throw new TemplateException(at + 'calendar ' + part + ' must be a field on the page');
			}
			calendar.put(part, spec.path);
		}
		if (!calendar.containsKey('title') || !calendar.containsKey('start')) {
			throw new TemplateException(at + 'calendar needs a title and a start');
		}
		return calendar;
	}

	/**
	 * `field` is a lookup on the page's object (or `Id`) and `valueField` a lookup on the scope
	 * object to the same object; either may be one parent hop. The scope object follows a page's
	 * rules and its `personField` is a lookup to Contact.
	 */
	private static ScopeSpec parseScope(
		Map<String, Object> raw,
		PageSpec page,
		Map<String, Schema.SObjectField> fieldMap,
		String at
	) {
		ScopeSpec scope = new ScopeSpec();
		String scopeAt = at + 'personScope ';
		scope.field = asText(raw.get('field'));
		Set<Schema.SObjectType> targets = new Set<Schema.SObjectType>();
		if (scope.field != null && scope.field.equalsIgnoreCase('Id')) {
			scope.field = 'Id';
			targets.add(page.objectType);
		} else if (String.isNotBlank(scope.field)) {
			Schema.DescribeFieldResult link = describePath(scope.field, page.objectType, fieldMap);
			if (link != null && link.getType() == Schema.DisplayType.REFERENCE) {
				targets.addAll(link.getReferenceTo());
			}
		}
		if (targets.isEmpty()) {
			throw new TemplateException(scopeAt + 'field must be a lookup or Id');
		}
		scope.objectType = customObject(asText(raw.get('object')), scopeAt);
		Map<String, Schema.SObjectField> scopeFields = scope.objectType.getDescribe().fields.getMap();
		scope.personField = asText(raw.get('personField'));
		if (!isPersonLink(scope.personField, scope.objectType, scopeFields)) {
			throw new TemplateException(scopeAt + 'personField must be a lookup to Contact');
		}
		scope.valueField = asText(raw.get('valueField'));
		Schema.DescribeFieldResult value = String.isBlank(scope.valueField)
			? null
			: describePath(scope.valueField, scope.objectType, scopeFields);
		Boolean fits = false;
		if (value != null && value.getType() == Schema.DisplayType.REFERENCE) {
			for (Schema.SObjectType target : value.getReferenceTo()) {
				fits = fits || targets.contains(target);
			}
		}
		if (!fits) {
			throw new TemplateException(scopeAt + 'valueField must be a lookup to what field names');
		}
		for (Object rawCondition : asList(raw.get('where'))) {
			scope.conditions.add(parseCondition(asMap(rawCondition, 'where test'), scopeFields, scopeAt));
		}
		return scope;
	}

	/** A lookup to Contact, or `Parent__r.Contact__c`: one parent hop to a lookup to Contact. */
	private static Boolean isPersonLink(
		String path,
		Schema.SObjectType objectType,
		Map<String, Schema.SObjectField> fieldMap
	) {
		if (String.isBlank(path)) {
			return false;
		}
		Schema.DescribeFieldResult link;
		if (!path.contains('.')) {
			Schema.SObjectField field = NamespaceUtil.field(fieldMap, path);
			link = field == null ? null : field.getDescribe();
		} else {
			link = parentFieldOf(objectType, fieldMap, path);
		}
		return link != null && link.getReferenceTo().contains(Contact.SObjectType);
	}

	private static Schema.SObjectType customObject(String name, String at) {
		// A template names objects without a prefix: BarnCRM's own first, then the org's.
		Schema.SObjectType type = NamespaceUtil.objectType(name);
		if (
			type == null ||
			!type.getDescribe().isCustom() ||
			type.getDescribe().isCustomSetting() ||
			OWN_OBJECTS.contains(type.getDescribe().getLocalName().toLowerCase())
		) {
			throw new TemplateException(at + 'object must be a custom object of this org');
		}
		return type;
	}

	private static FieldSpec parseField(
		Map<String, Object> raw,
		PageSpec page,
		Map<String, Schema.SObjectField> fieldMap,
		String at,
		Boolean saving
	) {
		FieldSpec spec = new FieldSpec();
		spec.path = asText(raw.get('field'));
		spec.edit = raw.get('edit') == true;
		spec.required = raw.get('required') == true;
		if (String.isBlank(spec.path)) {
			throw new TemplateException(at + 'each field needs a field name');
		}
		spec.describe = describePath(spec.path, page.objectType, fieldMap);
		if (spec.describe == null) {
			throw new TemplateException(at + spec.path + ' is not a field here');
		}
		spec.label = String.isBlank(asText(raw.get('label'))) ? spec.describe.getLabel() : asText(raw.get('label'));
		if (spec.edit) {
			// While saving, a field that more access would open is left to `accessGaps`; a system
			// field, which nobody can be given, is refused here either way.
			Boolean accessCouldOpen =
				saving && (spec.describe.isPermissionable() || !page.objectType.getDescribe().isUpdateable());
			Boolean editable =
				page.kind != KIND_CATALOG &&
				!page.personViaParent &&
				!spec.path.contains('.') &&
				(spec.describe.isUpdateable() || accessCouldOpen) &&
				!spec.describe.isAutoNumber() &&
				!spec.describe.isCalculated() &&
				EDITABLE_TYPES.contains(spec.describe.getType()) &&
				!spec.path.equalsIgnoreCase(page.personField);
			if (!editable) {
				throw new TemplateException(at + spec.path + ' cannot be edited in a portal');
			}
		}
		spec.scan = raw.get('scan') == true;
		if (spec.scan && !(spec.edit && spec.describe.getType() == Schema.DisplayType.STRING)) {
			throw new TemplateException(at + spec.path + ' can be scanned only as an edited text field');
		}
		return spec;
	}

	/** A field, or one parent hop (`Parent__r.Name`, `Account.Name`) for reading. */
	private static Schema.DescribeFieldResult describePath(
		String path,
		Schema.SObjectType objectType,
		Map<String, Schema.SObjectField> fieldMap
	) {
		if (!path.contains('.')) {
			Schema.SObjectField field = NamespaceUtil.field(fieldMap, path);
			return field == null ? null : field.getDescribe();
		}
		return parentFieldOf(objectType, fieldMap, path);
	}

	/** Each object's single-target lookups by lower-case relationship name, built once. */
	private static final Map<SObjectType, Map<String, DescribeFieldResult>> LOOKUPS = new Map<SObjectType, Map<String, DescribeFieldResult>>();

	/**
	 * The parent's field a one-hop path (`Parent__r.Name`) names, or null. Every portal request
	 * parses the whole template, so finding a relationship by name used to describe the
	 * object's fields one by one for each such path; the lookups are indexed once a
	 * transaction instead.
	 */
	private static Schema.DescribeFieldResult parentFieldOf(
		Schema.SObjectType objectType,
		Map<String, Schema.SObjectField> fieldMap,
		String path
	) {
		String parentField = path.substringAfter('.');
		Schema.DescribeFieldResult link = parentField.contains('.') ? null : lookupOf(objectType, fieldMap, path);
		if (link == null) {
			return null;
		}
		Schema.SObjectField target = NamespaceUtil.field(link.getReferenceTo()[0], parentField);
		return target == null ? null : target.getDescribe();
	}

	/** The single-target lookup a one-hop path goes through (`Parent__r` of `Parent__r.Name`), or null. */
	private static Schema.DescribeFieldResult lookupOf(
		Schema.SObjectType objectType,
		Map<String, Schema.SObjectField> fieldMap,
		String path
	) {
		if (!LOOKUPS.containsKey(objectType)) {
			Map<String, Schema.DescribeFieldResult> byName = new Map<String, Schema.DescribeFieldResult>();
			for (Schema.SObjectField field : fieldMap.values()) {
				Schema.DescribeFieldResult describe = field.getDescribe();
				String name = describe.getRelationshipName();
				if (name != null && describe.getReferenceTo().size() == 1 && !byName.containsKey(name.toLowerCase())) {
					byName.put(name.toLowerCase(), describe);
				}
			}
			LOOKUPS.put(objectType, byName);
		}
		// A packaged lookup's relationship name carries the prefix, as its field's name does.
		String relationship = path.substringBefore('.');
		Map<String, Schema.DescribeFieldResult> lookups = LOOKUPS.get(objectType);
		Schema.DescribeFieldResult link = lookups.get(NamespaceUtil.qualify(relationship).toLowerCase());
		return link == null ? lookups.get(relationship.toLowerCase()) : link;
	}

	private static Condition parseCondition(
		Map<String, Object> raw,
		Map<String, Schema.SObjectField> fieldMap,
		String at
	) {
		Condition condition = new Condition();
		condition.field = asText(raw.get('field'));
		condition.op = asText(raw.get('op'));
		condition.value = raw.get('value');
		Schema.SObjectField token = NamespaceUtil.field(fieldMap, condition.field);
		if (token == null) {
			throw new TemplateException(at + 'a where test names no field of the object');
		}
		Schema.DescribeFieldResult described = token.getDescribe();
		condition.field = described.getName();
		condition.fieldType = described.getType();
		if (!OPS.contains(condition.op)) {
			throw new TemplateException(at + 'where op ' + condition.op + ' is not known');
		}
		Object value = condition.value;
		Boolean plain =
			value == null ||
			value instanceof String ||
			value instanceof Boolean ||
			value instanceof Decimal ||
			value instanceof Integer ||
			value instanceof Long;
		if (!plain) {
			throw new TemplateException(at + 'a where value must be text, a number or true or false');
		}
		if (value != null && condition.op != 'isBlank' && condition.op != 'isNotBlank') {
			try {
				condition.value = typed(condition.fieldType, value);
			} catch (Exception unfit) {
				throw new TemplateException(
					at +
						'the where value ' +
						value +
						' does not fit ' +
						condition.field +
						' (' +
						String.valueOf(condition.fieldType).toLowerCase() +
						')'
				);
			}
		}
		return condition;
	}

	/**
	 * A where value as the field's type, so the query never fails on it. TODAY and NOW stay words
	 * for a date or date and time field, read when the page is queried.
	 */
	@TestVisible
	private static Object typed(Schema.DisplayType fieldType, Object value) {
		String text = String.valueOf(value).trim();
		Boolean word = text.equals(TODAY) || text.equals(NOW);
		switch on fieldType {
			when DATE, DATETIME {
				if (word) {
					return text;
				}
				if (!(value instanceof String)) {
					throw new TemplateException('Not a date');
				}
				return fieldType == Schema.DisplayType.DATE
					? (Object) Date.valueOf(text)
					: (Object) JSON.deserialize('"' + text + '"', Datetime.class);
			}
			when INTEGER {
				return Integer.valueOf(text);
			}
			when DOUBLE, CURRENCY, PERCENT, LONG {
				return Decimal.valueOf(text);
			}
			when BOOLEAN {
				if (!text.equalsIgnoreCase('true') && !text.equalsIgnoreCase('false')) {
					throw new TemplateException('Not true or false');
				}
				return text.equalsIgnoreCase('true');
			}
			when else {
				if (word) {
					throw new TemplateException('TODAY and NOW are for dates');
				}
				return text;
			}
		}
	}

	private static void parseOrder(
		PageSpec page,
		String orderBy,
		Map<String, Schema.SObjectField> fieldMap,
		String at
	) {
		if (String.isBlank(orderBy)) {
			return;
		}
		String field = orderBy.trim().substringBefore(' ');
		String direction = orderBy.trim().substringAfter(' ').trim().toUpperCase();
		Schema.SObjectField token = NamespaceUtil.field(fieldMap, field);
		if (token == null || !(direction == '' || direction == 'ASC' || direction == 'DESC')) {
			throw new TemplateException(at + 'orderBy must be a field, then ASC or DESC');
		}
		page.orderBy = token.getDescribe().getName() + (direction == '' ? '' : ' ' + direction);
	}

	private static void parseActions(PageSpec page, List<Object> actions, String at) {
		for (Object action : actions) {
			if (action == 'update' && page.kind != KIND_CATALOG && !page.personViaParent) {
				page.canUpdate = true;
			} else if (action == 'create' && page.kind == KIND_RELATED && !page.personViaParent) {
				page.canCreate = true;
			} else if (action instanceof Map<String, Object>) {
				Map<String, Object> extension = (Map<String, Object>) action;
				String name = asText(extension.get('extension'));
				if (name == null || !name.contains('.')) {
					throw new TemplateException(at + 'an extension action is named Module.Action');
				}
				String label = asText(extension.get('label'));
				page.extensionLabels.put(name, label == null ? name.substringAfter('.') : label);
			} else {
				throw new TemplateException(at + 'action ' + action + ' is not allowed here');
			}
		}
	}

	private static String asText(Object value) {
		return value == null ? null : String.valueOf(value).trim();
	}

	private static Integer asInteger(Object value) {
		if (value instanceof Integer) {
			return (Integer) value;
		}
		if (value instanceof Decimal) {
			return ((Decimal) value).intValue();
		}
		if (value instanceof Long) {
			return ((Long) value).intValue();
		}
		return null;
	}

	private static List<Object> asList(Object value) {
		return value instanceof List<Object> ? (List<Object>) value : new List<Object>();
	}

	private static Map<String, Object> asMap(Object value, String what) {
		if (!(value instanceof Map<String, Object>)) {
			throw new TemplateException('Each ' + what + ' must be a JSON object');
		}
		return (Map<String, Object>) value;
	}
}
