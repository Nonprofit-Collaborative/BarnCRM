/**
 * The reads a volunteer letter makes, in the user's own access: a letter counts only the
 * hours, and names only the people, the person generating it can see.
 */
public with sharing class VolunteerLetterSelector {
	/** The active templates, one per type, for the record action to offer. */
	public static List<Volunteer_Letter_Template__c> activeTemplates() {
		return [
			SELECT Id, Name, Type__c
			FROM Volunteer_Letter_Template__c
			WHERE Active__c = TRUE
			WITH USER_MODE
			ORDER BY Type__c, Name
		];
	}

	/** The one active template of a type, or null when the type has none. */
	public static Volunteer_Letter_Template__c activeTemplateOfType(String type) {
		List<Volunteer_Letter_Template__c> found = [
			SELECT Id, Name, Type__c, Body__c, Active__c
			FROM Volunteer_Letter_Template__c
			WHERE Active__c = TRUE AND Type__c = :type
			WITH USER_MODE
			ORDER BY LastModifiedDate DESC
			LIMIT 1
		];
		return found.isEmpty() ? null : found[0];
	}

	public static Volunteer_Letter_Template__c template(Id templateId) {
		List<Volunteer_Letter_Template__c> found = [
			SELECT Id, Name, Type__c, Body__c, Active__c
			FROM Volunteer_Letter_Template__c
			WHERE Id = :templateId
			WITH USER_MODE
			LIMIT 1
		];
		return found.isEmpty() ? null : found[0];
	}

	public static List<Contact> contacts(Set<Id> contactIds) {
		return [
			SELECT Id, Name, FirstName, Preferred_Name__c
			FROM Contact
			WHERE Id IN :contactIds
			WITH USER_MODE
		];
	}

	/**
	 * The person accounts among these, or none where person accounts are off. The person fields
	 * are named as text, since they exist only where person accounts are on.
	 */
	public static List<Account> personAccounts(Set<Id> accountIds) {
		if (accountIds.isEmpty() || !OrgShapeDetector.hasPersonAccounts()) {
			return new List<Account>();
		}
		return Database.queryWithBinds(
			'SELECT Id, Name, FirstName, Preferred_Name__c FROM Account ' +
			'WHERE Id IN :accountIds AND RecordTypeId IN :personTypes',
			new Map<String, Object>{
				'accountIds' => accountIds,
				'personTypes' => OrgShapeDetector.personAccountRecordTypeIds()
			},
			AccessLevel.USER_MODE
		);
	}

	/**
	 * Approved hours in the period, summed per person and job, with the job's brand.
	 * Grouped fields carry aliases (`contactId`, `accountId`): an unaliased custom field is keyed
	 * by its full name, which carries the namespace once there is one.
	 */
	public static List<AggregateResult> approvedHoursByJob(Set<Id> personIds, Date fromDate, Date toDate) {
		return [
			SELECT
				Contact__c contactId,
				Account__c accountId,
				Volunteer_Job__r.Name jobName,
				Volunteer_Job__r.Brand__c brandId,
				SUM(Hours__c) total
			FROM Volunteer_Hours__c
			WHERE
				Status__c = :VolunteerHoursService.STATUS_APPROVED
				AND Date_Worked__c >= :fromDate
				AND Date_Worked__c <= :toDate
				AND (Contact__c IN :personIds
				OR Account__c IN :personIds)
			WITH USER_MODE
			GROUP BY Contact__c, Account__c, Volunteer_Job__r.Name, Volunteer_Job__r.Brand__c
			ORDER BY Volunteer_Job__r.Name
		];
	}

	/** Each person (contact or person account) with approved hours in the period, up to a cap. */
	public static List<AggregateResult> peopleWithApprovedHours(Date fromDate, Date toDate, Integer cap) {
		return [
			SELECT Contact__c contactId, Account__c accountId
			FROM Volunteer_Hours__c
			WHERE
				Status__c = :VolunteerHoursService.STATUS_APPROVED
				AND Date_Worked__c >= :fromDate
				AND Date_Worked__c <= :toDate
			WITH USER_MODE
			GROUP BY Contact__c, Account__c
			LIMIT :cap
		];
	}
}
