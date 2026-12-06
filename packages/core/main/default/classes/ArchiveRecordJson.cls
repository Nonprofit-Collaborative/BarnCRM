/**
 * The Archived Record JSON:
 * a record and its cascade-delete children written as one row, the people it names, and the
 * records a restore builds from it. Describe and JSON only: no query, no DML.
 */
@NamespaceAccessible
public with sharing class ArchiveRecordJson {
	/** The most characters `Record_JSON__c` holds. */
	@NamespaceAccessible
	public static final Integer MAX_JSON = 131072;
	/** The most characters `Person_Ids__c` holds. */
	public static final Integer MAX_PEOPLE = 32768;
	private static final Integer VERSION = 1;

	/** One kind of child the platform deletes with a record: its object and its lookup field. */
	@NamespaceAccessible
	public class ChildKind {
		@NamespaceAccessible
		public String objectName;
		@NamespaceAccessible
		public String fieldName;

		public ChildKind(String objectName, String fieldName) {
			this.objectName = objectName;
			this.fieldName = fieldName;
		}
	}

	/** What a restore builds from one row: the record, its children, and what it left out. */
	@NamespaceAccessible
	public class Restored {
		@NamespaceAccessible
		public SObject record;
		@NamespaceAccessible
		public Map<String, List<SObject>> childrenByObject = new Map<String, List<SObject>>();
		@NamespaceAccessible
		public Map<String, String> parentFieldByObject = new Map<String, String>();
		@NamespaceAccessible
		public List<String> dropped = new List<String>();
	}

	/**
	 * Cascade-delete children the platform refuses to read by their parent: a query on them must
	 * filter on another field (ActionableListMember only by its ActionableListId), so an archive
	 * cannot copy them. Salesforce still deletes them with the record.
	 */
	private static final Set<String> NOT_READ_BY_PARENT = new Set<String>{ 'ActionableListMember' };

	/**
	 * Children Salesforce reads by their parent only for a person with View All Data: for anyone
	 * else a query on posts and their comments must filter by Id. Left out, and named in the run
	 * log, for such a person.
	 */
	private static final Set<String> READ_BY_PARENT_WITH_VIEW_ALL = new Set<String>{ 'FeedItem', 'FeedComment' };

	private static Map<Id, Set<String>> notReadByParentByUser = new Map<Id, Set<String>>();

	/** The children the running person cannot read by their parent. */
	private static Set<String> notReadByParent() {
		Id userId = UserInfo.getUserId();
		if (!notReadByParentByUser.containsKey(userId)) {
			Set<String> names = new Set<String>(NOT_READ_BY_PARENT);
			Boolean viewsAllData =
				[
					SELECT COUNT()
					FROM PermissionSetAssignment
					WHERE AssigneeId = :userId AND PermissionSet.PermissionsViewAllData = TRUE
					WITH SYSTEM_MODE
				] > 0;
			if (!viewsAllData) {
				names.addAll(READ_BY_PARENT_WITH_VIEW_ALL);
			}
			notReadByParentByUser.put(userId, names);
		}
		return notReadByParentByUser.get(userId);
	}

	/**
	 * The most follows (EntitySubscription) one query may read: Salesforce refuses the query for a
	 * person without View All Data unless its LIMIT is at most 1,000.
	 */
	@NamespaceAccessible
	public static final Integer FOLLOW_READ_LIMIT = 1000;

	/**
	 * The LIMIT a read of these related records may use when `room` rows are left. When it is less
	 * than `room` and the read fills it, the caller treats the records as having more related records
	 * than one step reads (`isCutOff`).
	 */
	@NamespaceAccessible
	public static Integer readLimit(String objectName, Integer room) {
		return objectName == 'EntitySubscription' ? Math.min(room, FOLLOW_READ_LIMIT) : room;
	}

	/**
	 * The related records a query finds, in user mode; none when the related object's feature is
	 * off in this org (GroupSubscription without Chatter groups), which describe does not show.
	 */
	@NamespaceAccessible
	public static List<SObject> readChildren(String soql, Map<String, Object> binds) {
		try {
			return Database.queryWithBinds(soql, binds, AccessLevel.USER_MODE);
		} catch (System.RequiredFeatureMissingException featureOff) {
			return new List<SObject>();
		}
	}

	/** True when a read limited by `readLimit` below `room` came back full, so more may remain. */
	@NamespaceAccessible
	public static Boolean isCutOff(Integer readLimit, Integer room, Integer found) {
		return readLimit < room && found >= readLimit;
	}

	/**
	 * The cascade-delete children of an object the running person may read, as the bulk delete
	 * preview lists them (less sharing, history, feed and change event rows, and the children
	 * that cannot be read by their parent, which `notKept` names).
	 */
	@NamespaceAccessible
	public static List<ChildKind> childKinds(Schema.DescribeSObjectResult described) {
		List<ChildKind> result = new List<ChildKind>();
		Set<String> seen = new Set<String>();
		Set<String> notReadByParent = notReadByParent();
		for (Schema.ChildRelationship child : described.getChildRelationships()) {
			if (!child.isCascadeDelete() || child.getChildSObject() == null || child.getField() == null) {
				continue;
			}
			Schema.DescribeSObjectResult childObject = child.getChildSObject()
				.getDescribe(SObjectDescribeOptions.DEFERRED);
			String name = childObject.getName();
			// A user mode query cannot filter on a field the person cannot read (an event's Name).
			Schema.DescribeFieldResult parentField = child.getField().getDescribe();
			if (
				!childObject.isAccessible() ||
				!childObject.isQueryable() ||
				!parentField.isAccessible() ||
				BulkDeleteService.isSystemChild(name) ||
				notReadByParent.contains(name) ||
				seen.contains(name)
			) {
				continue;
			}
			seen.add(name);
			result.add(new ChildKind(name, parentField.getName()));
		}
		return result;
	}

	/**
	 * The plural labels of the cascade-delete children an archive cannot keep, because the
	 * platform refuses to read them by their parent; the run log names them.
	 */
	@NamespaceAccessible
	public static List<String> notKept(Schema.DescribeSObjectResult described) {
		Set<String> labels = new Set<String>();
		Set<String> notReadByParent = new Set<String>(notReadByParent());
		// Every object lists posts as children; only one with feed tracking can have any.
		if (!described.isFeedEnabled()) {
			notReadByParent.removeAll(READ_BY_PARENT_WITH_VIEW_ALL);
		}
		for (Schema.ChildRelationship child : described.getChildRelationships()) {
			if (
				child.isCascadeDelete() &&
				child.getChildSObject() != null &&
				notReadByParent.contains(String.valueOf(child.getChildSObject()))
			) {
				labels.add(child.getChildSObject().getDescribe(SObjectDescribeOptions.DEFERRED).getLabelPlural());
			}
		}
		List<String> result = new List<String>(labels);
		result.sort();
		return result;
	}

	/** A run log line naming the children an archive cannot keep, starting on a new line; or ''. */
	@NamespaceAccessible
	public static String notKeptLine(Schema.DescribeSObjectResult described) {
		List<String> labels = notKept(described);
		return labels.isEmpty()
			? ''
			: '\n' +
			  BarnHelp.text('Core', 'Core_ArchiveRules_LogNotKept', new List<Object>{ String.join(labels, ', ') });
	}

	/** The JSON of a record and its children, by child object. */
	@NamespaceAccessible
	public static String toJson(
		SObject record,
		Map<String, List<SObject>> childrenByObject,
		Map<String, String> fieldByObject
	) {
		Map<String, Object> children = new Map<String, Object>();
		for (String objectName : childrenByObject.keySet()) {
			List<SObject> rows = childrenByObject.get(objectName);
			if (rows == null || rows.isEmpty()) {
				continue;
			}
			children.put(
				objectName,
				new Map<String, Object>{ 'field' => fieldByObject.get(objectName), 'rows' => rows }
			);
		}
		return JSON.serialize(
			new Map<String, Object>{ 'version' => VERSION, 'record' => record, 'children' => children }
		);
	}

	/**
	 * Contact and Account Ids the record and its children name in their lookups, and the record's
	 * own Id when it is one, comma separated: what erasure looks for.
	 */
	@NamespaceAccessible
	public static String peopleOf(SObject record, List<SObject> children) {
		Set<String> people = new Set<String>();
		List<SObject> all = new List<SObject>{ record };
		all.addAll(children);
		for (SObject one : all) {
			for (Object value : one.getPopulatedFieldsAsMap().values()) {
				if (value instanceof Id) {
					Schema.SObjectType type = ((Id) value).getSObjectType();
					if (type == Contact.SObjectType || type == Account.SObjectType) {
						people.add(String.valueOf(value));
					}
				}
			}
		}
		return people.isEmpty() ? null : String.join(new List<String>(people), ',').left(MAX_PEOPLE);
	}

	/** Whether the people list names this person. */
	@NamespaceAccessible
	public static Boolean names(String people, String personId) {
		return String.isNotBlank(people) && String.isNotBlank(personId) && people.split(',').contains(personId);
	}

	/** The record a row holds, as it was read. */
	@NamespaceAccessible
	public static SObject recordOf(String body) {
		Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(body);
		return (SObject) JSON.deserialize(JSON.serialize(parsed.get('record')), SObject.class);
	}

	/** Each child object's rows as they were read, by child object. */
	@NamespaceAccessible
	public static Map<String, List<SObject>> childrenOf(String body, Map<String, String> fieldByObject) {
		Map<String, List<SObject>> result = new Map<String, List<SObject>>();
		Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(body);
		Map<String, Object> children = (Map<String, Object>) parsed.get('children');
		if (children == null) {
			return result;
		}
		for (String objectName : children.keySet()) {
			Map<String, Object> kind = (Map<String, Object>) children.get(objectName);
			fieldByObject.put(objectName, (String) kind.get('field'));
			result.put(
				objectName,
				(List<SObject>) JSON.deserialize(JSON.serialize(kind.get('rows')), List<SObject>.class)
			);
		}
		return result;
	}

	/**
	 * The new record and children a restore inserts: only fields the running person may create,
	 * and a lookup only when `existing` holds its target. The children's parent lookup is left
	 * for the caller to fill once the parent has its new Id.
	 */
	@NamespaceAccessible
	public static Restored restore(String body, Set<Id> existing) {
		Restored result = new Restored();
		SObject original = recordOf(body);
		result.record = copy(original, null, existing, result.dropped, '');
		Map<String, List<SObject>> children = childrenOf(body, result.parentFieldByObject);
		for (String objectName : children.keySet()) {
			List<SObject> rows = new List<SObject>();
			String parentField = result.parentFieldByObject.get(objectName);
			for (SObject child : children.get(objectName)) {
				SObject made = copy(child, parentField, existing, result.dropped, objectName + '.');
				if (made != null) {
					rows.add(made);
				}
			}
			result.childrenByObject.put(objectName, rows);
		}
		return result;
	}

	/** Every lookup value a row holds, so the caller can ask which targets still exist. */
	@NamespaceAccessible
	public static Set<Id> lookupsOf(String body) {
		Set<Id> result = new Set<Id>();
		List<SObject> all = new List<SObject>{ recordOf(body) };
		for (List<SObject> rows : childrenOf(body, new Map<String, String>()).values()) {
			all.addAll(rows);
		}
		for (SObject one : all) {
			for (String field : one.getPopulatedFieldsAsMap().keySet()) {
				Object value = one.get(field);
				if (value instanceof Id && field != 'Id') {
					result.add((Id) value);
				}
			}
		}
		return result;
	}

	private static SObject copy(
		SObject source,
		String skipField,
		Set<Id> existing,
		List<String> dropped,
		String prefix
	) {
		Schema.SObjectType type = source.getSObjectType();
		if (type == null || !type.getDescribe(SObjectDescribeOptions.DEFERRED).isCreateable()) {
			dropped.add(prefix + 'record');
			return null;
		}
		Map<String, Schema.SObjectField> fields = type.getDescribe(SObjectDescribeOptions.DEFERRED).fields.getMap();
		SObject made = type.newSObject();
		for (String name : source.getPopulatedFieldsAsMap().keySet()) {
			Schema.SObjectField token = fields.get(name);
			if (name == 'Id' || name == skipField || token == null) {
				continue;
			}
			Schema.DescribeFieldResult field = token.getDescribe();
			Object value = source.get(name);
			if (!field.isCreateable() || value == null) {
				if (value != null && !field.isCalculated() && !field.isAutoNumber() && field.isUpdateable()) {
					dropped.add(prefix + name);
				}
				continue;
			}
			if (value instanceof Id && !existing.contains((Id) value)) {
				dropped.add(prefix + name);
				continue;
			}
			made.put(name, value);
		}
		return made;
	}
}
