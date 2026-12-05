/**
 * Fills a blank Brand on new records of any object that has a `Brand__c` lookup.
 * A module registers this Core class in its own Automation Registry row for its object, so
 * Core names no module object and the module ships no Apex for it. The parent whose brand is
 * copied is found by describe: the first custom lookup, in field name order, to an object that
 * itself has a Brand (an appeal for a gift). Does nothing while brands are off.
 */
public with sharing class BrandDefaultHandler extends TriggerHandler {
	public override void beforeInsert() {
		List<SObject> records = newRecords();
		if (records.isEmpty() || !BrandService.isEnabled()) {
			return;
		}
		try {
			BrandService.applyDefaults(records, parentField(records[0].getSObjectType()));
		} catch (Exception thrown) {
			reportFailure(
				thrown,
				records,
				'BrandDefaultHandler.beforeInsert',
				BarnHelp.text('Core', 'Core_Brand_SaveFailed')
			);
		}
	}

	/** Each object's parent field, found once per transaction: it never changes for the object. */
	private static Map<Schema.SObjectType, String> parentFields = new Map<Schema.SObjectType, String>();

	@TestVisible
	private static String parentField(Schema.SObjectType type) {
		if (!parentFields.containsKey(type)) {
			parentFields.put(type, findParentField(type));
		}
		return parentFields.get(type);
	}

	private static String findParentField(Schema.SObjectType type) {
		Map<String, Schema.SObjectField> fields = type.getDescribe(SObjectDescribeOptions.DEFERRED).fields.getMap();
		List<String> names = new List<String>(fields.keySet());
		names.sort();
		// The brand field itself, by its full name: it carries the prefix once there is one.
		Schema.SObjectField brandField = NamespaceUtil.field(fields, BrandService.BRAND_FIELD);
		for (String name : names) {
			Schema.SObjectField token = fields.get(name);
			Schema.DescribeFieldResult field = token.getDescribe();
			if (
				field.isCustom() &&
				field.getType() == Schema.DisplayType.REFERENCE &&
				token != brandField &&
				field.getReferenceTo().size() == 1 &&
				NamespaceUtil.field(field.getReferenceTo()[0], BrandService.BRAND_FIELD) != null
			) {
				return field.getName();
			}
		}
		return null;
	}
}
