/**
 * The rules of a grant: which stages
 * are open, the stage dates and the program named by record identifier.
 *
 * The program is the Programs module's `Program__c`, found by describe only, so Funders installs
 * without Programs. Every read of it runs in user mode.
 */
public with sharing class GrantService {
	public static final String STAGE_PROSPECT = 'Prospect';
	public static final String STAGE_INQUIRY = 'Letter of Inquiry';
	public static final String STAGE_INVITED = 'Invited to Apply';
	public static final String STAGE_APPLIED = 'Applied';
	public static final String STAGE_AWARDED = 'Awarded';
	public static final String STAGE_DECLINED = 'Declined';
	public static final String STAGE_WITHDRAWN = 'Withdrawn';

	/** Every stage, in order: the open ones first. */
	public static final List<String> STAGES = new List<String>{
		STAGE_PROSPECT,
		STAGE_INQUIRY,
		STAGE_INVITED,
		STAGE_APPLIED,
		STAGE_AWARDED,
		STAGE_DECLINED,
		STAGE_WITHDRAWN
	};

	/** The open stages, in board order. */
	public static final List<String> OPEN_STAGES = new List<String>{
		STAGE_PROSPECT,
		STAGE_INQUIRY,
		STAGE_INVITED,
		STAGE_APPLIED
	};

	/** The open stages before anything is submitted: an application deadline still matters. */
	public static final List<String> BEFORE_SUBMITTING = new List<String>{
		STAGE_PROSPECT,
		STAGE_INQUIRY,
		STAGE_INVITED
	};

	private static final Set<String> DECIDED = new Set<String>{ STAGE_AWARDED, STAGE_DECLINED, STAGE_WITHDRAWN };

	private static final String PROGRAM_OBJECT = 'Program__c';
	private static final Integer PROGRAM_LIMIT = 500;

	/** Thrown with a message a person can act on. */
	public class GrantException extends Exception {
	}

	/**
	 * An empty Submitted Date becomes today when a grant reaches Applied, and an empty
	 * Decision Date when it reaches Awarded, Declined or Withdrawn. A date already there is kept.
	 *
	 * @param grants the grants being saved
	 * @param oldById their saved versions, null on insert
	 */
	public static void fillStageDates(List<Grant__c> grants, Map<Id, Grant__c> oldById) {
		Date today = Date.today();
		for (Grant__c grant : grants) {
			Grant__c old = oldById == null ? null : oldById.get(grant.Id);
			if (old != null && old.Stage__c == grant.Stage__c) {
				continue;
			}
			if (grant.Stage__c == STAGE_APPLIED && grant.Submitted_Date__c == null) {
				grant.Submitted_Date__c = today;
			}
			if (DECIDED.contains(grant.Stage__c) && grant.Decision_Date__c == null) {
				grant.Decision_Date__c = today;
			}
		}
	}

	/**
	 * Stores each grant's program in its 18-character form and refuses text that is not a
	 * record identifier, or, where Programs is installed, an identifier of another object.
	 *
	 * @param grants the grants being saved
	 */
	public static void checkPrograms(List<Grant__c> grants) {
		for (SObject refused : checkIds(grants, Grant__c.Program_Id__c, PROGRAM_OBJECT)) {
			refused.addError(Grant__c.Program_Id__c, BarnHelp.text('Funders', 'Funders_Grant_BadProgram'));
		}
	}

	// ------------------------------------------------------------------------------ programs

	/** Whether programs can be chosen here: Programs is installed and the user can read it. */
	public static Boolean programsAvailable() {
		return readable(PROGRAM_OBJECT) != null;
	}

	/**
	 * The programs a grant can pay for, by name, as value and label pairs. Empty without Programs.
	 *
	 * @return up to 500 programs the user can see
	 */
	public static List<Map<String, String>> programs() {
		return options(PROGRAM_OBJECT, null, PROGRAM_LIMIT);
	}

	/** The program's name, or null when Programs is absent or the program cannot be found. */
	public static String programName(String programId) {
		return recordName(PROGRAM_OBJECT, programId);
	}

	/**
	 * Names the program a grant pays for, or clears it. Saved in user mode, so the rules of
	 * the program link and the user's own access apply.
	 *
	 * @param grantId the grant
	 * @param programId a program's record identifier, or blank for none
	 */
	public static void setProgram(Id grantId, String programId) {
		String value = chosenId(PROGRAM_OBJECT, programId, BarnHelp.text('Funders', 'Funders_Grant_BadProgram'));
		update as user new Grant__c(Id = grantId, Program_Id__c = value);
	}

	// ------------------------------------------------------------- records of another module

	/**
	 * Another module's object, found by describe only, or null where that module is not
	 * installed or the user cannot read the object.
	 */
	public static Schema.SObjectType readable(String apiName) {
		Schema.SObjectType type = NamespaceUtil.packagedObjectType(apiName);
		return type == null || !type.getDescribe(SObjectDescribeOptions.DEFERRED).isAccessible() ? null : type;
	}

	/**
	 * Up to `maxRows` records of that object the user can see, by name, as value and label pairs:
	 * only the active ones where the object has `activeField`. Empty where it is not readable.
	 */
	public static List<Map<String, String>> options(String apiName, String activeField, Integer maxRows) {
		List<Map<String, String>> options = new List<Map<String, String>>();
		Schema.SObjectType type = readable(apiName);
		if (type == null) {
			return options;
		}
		Schema.DescribeSObjectResult describe = type.getDescribe(SObjectDescribeOptions.DEFERRED);
		Schema.SObjectField active = activeField == null
			? null
			: NamespaceUtil.field(describe.fields.getMap(), activeField);
		// Object and field names come from describe, never from the user.
		String soql =
			'SELECT Id, Name FROM ' +
			describe.getName() +
			(active == null ? '' : ' WHERE ' + active.getDescribe().getName() + ' = true') +
			' ORDER BY Name LIMIT :maxRows';
		for (
			SObject row : Database.queryWithBinds(
				soql,
				new Map<String, Object>{ 'maxRows' => maxRows },
				AccessLevel.USER_MODE
			)
		) {
			options.add(new Map<String, String>{ 'value' => (String) row.Id, 'label' => (String) row.get('Name') });
		}
		return options;
	}

	/** A record's name, or null where its object is not readable or the record cannot be found. */
	public static String recordName(String apiName, String recordId) {
		Schema.SObjectType type = readable(apiName);
		if (type == null || String.isBlank(recordId)) {
			return null;
		}
		String soql =
			'SELECT Name FROM ' +
			type.getDescribe(SObjectDescribeOptions.DEFERRED).getName() +
			' WHERE Id = :recordId LIMIT 1';
		List<SObject> rows = Database.queryWithBinds(
			soql,
			new Map<String, Object>{ 'recordId' => recordId },
			AccessLevel.USER_MODE
		);
		return rows.isEmpty() ? null : (String) rows[0].get('Name');
	}

	/**
	 * The record a person chose, in its 18-character form, or null when the text is blank.
	 * Refused with `refusal` when the object is not readable or the text is not an identifier
	 * of it.
	 */
	public static String chosenId(String apiName, String text, String refusal) {
		if (String.isBlank(text)) {
			return null;
		}
		Schema.SObjectType type = readable(apiName);
		Id parsed = type == null ? null : NamespaceUtil.idOf(text, type);
		if (parsed == null) {
			throw new GrantException(refusal);
		}
		return String.valueOf(parsed);
	}

	/**
	 * Stores each record's `field` in its 18-character form, or blank as null, and returns the
	 * records whose text is not a record identifier, or, where the object exists, an identifier
	 * of another object, for the caller to refuse.
	 */
	public static List<SObject> checkIds(List<SObject> records, Schema.SObjectField field, String apiName) {
		List<SObject> refused = new List<SObject>();
		Schema.SObjectType expected = null;
		Boolean looked = false;
		for (SObject record : records) {
			String text = (String) record.get(field);
			if (String.isBlank(text)) {
				record.put(field, null);
				continue;
			}
			Id parsed = NamespaceUtil.idOf(text);
			if (parsed != null && !looked) {
				expected = NamespaceUtil.packagedObjectType(apiName);
				looked = true;
			}
			if (parsed == null || (expected != null && parsed.getSObjectType() != expected)) {
				refused.add(record);
				continue;
			}
			record.put(field, String.valueOf(parsed));
		}
		return refused;
	}
}
