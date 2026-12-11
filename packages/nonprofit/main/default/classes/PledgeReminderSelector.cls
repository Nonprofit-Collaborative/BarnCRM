/**
 * Every read the pledge reminder feature makes.
 *
 * All in user mode, so what a person sees on the page is what their sharing lets them see. The
 * nightly run reads as the user who scheduled it, the same as the acknowledgment send.
 */
public with sharing class PledgeReminderSelector {
	/** The most installments the page counts or a letter file carries. */
	public static final Integer QUEUE_LIMIT = 2000;

	/** The installment statuses that still owe money. */
	private static final Set<String> OPEN_STATUSES = new Set<String>{ 'Scheduled', 'Overdue', 'Partially paid' };

	/** Steps that fire, soonest first. */
	public static List<Pledge_Reminder_Step__c> activeSteps() {
		return [
			SELECT Id, Name, Days_From_Due__c, Channel__c, Email_Template__c, Active__c
			FROM Pledge_Reminder_Step__c
			WHERE Active__c = TRUE
			WITH USER_MODE
			ORDER BY Days_From_Due__c ASC, Name ASC
			LIMIT 200
		];
	}

	/** Every step, active or not, for the page. */
	public static List<Pledge_Reminder_Step__c> allSteps() {
		return [
			SELECT Id, Name, Days_From_Due__c, Channel__c, Email_Template__c, Active__c
			FROM Pledge_Reminder_Step__c
			WITH USER_MODE
			ORDER BY Days_From_Due__c ASC, Name ASC
			LIMIT 200
		];
	}

	/**
	 * The installments still owed, on an Active pledge, due between the two dates, with what a
	 * reminder needs to address the donor. A pledge that is Paused, Completed or Cancelled is
	 * never reminded about.
	 */
	public static Database.QueryLocator openInstallmentsLocator(Date fromDate, Date toDate) {
		return Database.getQueryLocator(
			[
				SELECT
					Id,
					Name,
					Sequence__c,
					Due_Date__c,
					Expected_Amount__c,
					Paid_Amount__c,
					Status__c,
					Commitment__c,
					Commitment__r.Name,
					Commitment__r.Donor_Contact__c,
					Commitment__r.Donor_Account__c,
					Commitment__r.Donor_Account__r.Primary_Contact__c
				FROM Scheduled_Payment__c
				WHERE
					Status__c IN :OPEN_STATUSES
					AND Commitment__r.Status__c = 'Active'
					AND Due_Date__c >= :fromDate
					AND Due_Date__c <= :toDate
				WITH USER_MODE
				ORDER BY Due_Date__c ASC, Id ASC
			]
		);
	}

	/** The same installments as a list, capped, for the page's "due next run" counts. */
	public static List<Scheduled_Payment__c> openInstallments(Date fromDate, Date toDate, Integer maximum) {
		List<Scheduled_Payment__c> found = new List<Scheduled_Payment__c>();
		for (Scheduled_Payment__c installment : [
			SELECT
				Id,
				Name,
				Sequence__c,
				Due_Date__c,
				Expected_Amount__c,
				Paid_Amount__c,
				Status__c,
				Commitment__c,
				Commitment__r.Name,
				Commitment__r.Donor_Contact__c,
				Commitment__r.Donor_Account__c,
				Commitment__r.Donor_Account__r.Primary_Contact__c
			FROM Scheduled_Payment__c
			WHERE
				Status__c IN :OPEN_STATUSES
				AND Commitment__r.Status__c = 'Active'
				AND Due_Date__c >= :fromDate
				AND Due_Date__c <= :toDate
			WITH USER_MODE
			ORDER BY Due_Date__c ASC, Id ASC
			LIMIT :maximum
		]) {
			found.add(installment);
		}
		return found;
	}

	/** The contacts a message can be addressed to, by contact id. */
	public static Map<Id, Contact> contactsById(Set<Id> contactIds) {
		return AcknowledgmentSelector.contactsById(contactIds);
	}

	/** Letters waiting for a file: queued, with no file yet, oldest first. */
	public static List<Message_Log__c> lettersWithoutFile(Integer maximum) {
		return [
			SELECT
				Id,
				Step_Name__c,
				Days_Overdue__c,
				Scheduled_Payment__r.Due_Date__c,
				Scheduled_Payment__r.Expected_Amount__c,
				Scheduled_Payment__r.Paid_Amount__c,
				Scheduled_Payment__r.Sequence__c,
				Commitment__r.Name,
				Commitment__r.Donor_Contact__r.Name,
				Commitment__r.Donor_Contact__r.FirstName,
				Commitment__r.Donor_Contact__r.MailingStreet,
				Commitment__r.Donor_Contact__r.MailingCity,
				Commitment__r.Donor_Contact__r.MailingState,
				Commitment__r.Donor_Contact__r.MailingPostalCode,
				Commitment__r.Donor_Contact__r.MailingCountry,
				Commitment__r.Donor_Account__r.Name,
				Commitment__r.Donor_Account__r.Household_Informal_Greeting__c,
				Commitment__r.Donor_Account__r.BillingStreet,
				Commitment__r.Donor_Account__r.BillingCity,
				Commitment__r.Donor_Account__r.BillingState,
				Commitment__r.Donor_Account__r.BillingPostalCode,
				Commitment__r.Donor_Account__r.BillingCountry
			FROM Message_Log__c
			WHERE
				Kind__c = :PledgeReminderService.KIND
				AND Channel__c = 'Letter'
				AND Status__c = 'Queued'
				AND Letter_File_Document_Id__c = NULL
			WITH USER_MODE
			ORDER BY CreatedDate ASC, Id ASC
			LIMIT :maximum
		];
	}

	/** Letters in a file that a person has not yet said were posted. */
	public static List<Message_Log__c> lettersAwaitingConfirmation() {
		return [
			SELECT Id, Status__c, Letter_File_Document_Id__c
			FROM Message_Log__c
			WHERE
				Kind__c = :PledgeReminderService.KIND
				AND Channel__c = 'Letter'
				AND Status__c = 'Queued'
				AND Letter_File_Document_Id__c != NULL
			WITH USER_MODE
			ORDER BY CreatedDate ASC, Id ASC
			LIMIT 10000
		];
	}

	/** The newest reminders, for the log on the page. */
	public static List<Message_Log__c> recent(Integer howMany) {
		return [
			SELECT
				Id,
				Name,
				Step_Name__c,
				Channel__c,
				Status__c,
				Sent_On__c,
				Failure_Reason__c,
				Letter_File_Document_Id__c,
				Scheduled_Payment__c,
				Scheduled_Payment__r.Name,
				Commitment__c,
				Commitment__r.Name
			FROM Message_Log__c
			WHERE Kind__c = :PledgeReminderService.KIND
			WITH USER_MODE
			ORDER BY CreatedDate DESC, Id DESC
			LIMIT :howMany
		];
	}
}
