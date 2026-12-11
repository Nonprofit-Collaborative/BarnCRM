/**
 * The Budget panel on the event page's Details tab: the event's expense lines, its sponsors and
 * partners (the money they agreed to give and what has come in), what registrations have paid,
 * and, when the event names a Fundraising appeal, what that appeal has raised. Thin by design: it
 * only reads, in user mode; the totals and net cost are worked out by the browser module
 * `eventBudgetModel`, and lines are added, changed and removed through the platform's record form
 * and record API, so the person's own access decides.
 *
 * The appeal is held as a record ID on the event (`Appeal_Id__c`) and read by name at run time,
 * so Events never depends on Fundraising: without it, or without access, the panel says nothing
 * about an appeal.
 */
public with sharing class EventBudgetController {
	private static final String CONTEXT = 'EventBudgetController';
	private static final Integer ROW_LIMIT = 500;
	/** A declined sponsor gives nothing, so it is left out of the funding. */
	private static final String DECLINED = 'Declined';
	private static final String APPEAL_OBJECT = 'Appeal__c';
	private static final String APPEAL_RAISED_FIELD = 'Total_Raised__c';

	/** Everything the panel draws. */
	public class Budget {
		@AuraEnabled
		public List<ExpenseRow> expenses = new List<ExpenseRow>();
		@AuraEnabled
		public List<FundingRow> funding = new List<FundingRow>();
		/** What the event's registrations have paid, less refunds. */
		@AuraEnabled
		public Decimal registrationsPaid = 0;
		/** The event's appeal, when one is named, installed and readable; otherwise null. */
		@AuraEnabled
		public AppealRow appeal;
		@AuraEnabled
		public Boolean canAddExpense = false;
		@AuraEnabled
		public Boolean canAddFunding = false;
		@AuraEnabled
		public Boolean canEdit = false;
		/** Field and object labels by key, so the panel needs no labels of its own. */
		@AuraEnabled
		public Map<String, String> fieldLabels = new Map<String, String>();
	}

	/** One expense line. */
	public class ExpenseRow {
		@AuraEnabled
		public String id;
		@AuraEnabled
		public String name;
		@AuraEnabled
		public String category;
		@AuraEnabled
		public Decimal budgeted;
		@AuraEnabled
		public Decimal actual;
		@AuraEnabled
		public String vendor;
		@AuraEnabled
		public String status;
		@AuraEnabled
		public Date dueDate;
	}

	/** One sponsor or partner, as funding. */
	public class FundingRow {
		@AuraEnabled
		public String id;
		@AuraEnabled
		public String name;
		@AuraEnabled
		public String type;
		@AuraEnabled
		public String organizationName;
		@AuraEnabled
		public Decimal expected;
		@AuraEnabled
		public Decimal received;
	}

	/** The event's appeal: its name and what it has raised. */
	public class AppealRow {
		@AuraEnabled
		public String id;
		@AuraEnabled
		public String name;
		@AuraEnabled
		public Decimal raised;
	}

	/**
	 * The event's expense lines, sponsors and partners, registration payments and appeal.
	 *
	 * @param eventId the event
	 * @return the panel's contents and what the person may do
	 */
	@AuraEnabled
	public static Budget getBudget(Id eventId) {
		try {
			Budget result = new Budget();
			result.canAddExpense = Schema.SObjectType.Event_Expense__c.isCreateable();
			result.canAddFunding = Schema.SObjectType.Event_Sponsor__c.isCreateable();
			result.canEdit =
				Schema.SObjectType.Event_Expense__c.isUpdateable() ||
				Schema.SObjectType.Event_Sponsor__c.isUpdateable();
			fillLabels(result);
			for (Event_Expense__c line : [
				SELECT
					Id,
					Name,
					toLabel(Category__c),
					Budgeted__c,
					Actual__c,
					Vendor__c,
					toLabel(Status__c),
					Due_Date__c
				FROM Event_Expense__c
				WHERE Event__c = :eventId
				WITH USER_MODE
				ORDER BY Category__c, Name
				LIMIT :ROW_LIMIT
			]) {
				ExpenseRow row = new ExpenseRow();
				row.id = line.Id;
				row.name = line.Name;
				row.category = line.Category__c;
				row.budgeted = line.Budgeted__c;
				row.actual = line.Actual__c;
				row.vendor = line.Vendor__c;
				row.status = line.Status__c;
				row.dueDate = line.Due_Date__c;
				result.expenses.add(row);
			}
			for (Event_Sponsor__c sponsor : [
				SELECT Id, Name, toLabel(Type__c), Account__r.Name, Amount__c, Received__c
				FROM Event_Sponsor__c
				WHERE Event__c = :eventId AND Status__c != :DECLINED
				WITH USER_MODE
				ORDER BY Name
				LIMIT :ROW_LIMIT
			]) {
				FundingRow row = new FundingRow();
				row.id = sponsor.Id;
				row.name = sponsor.Name;
				row.type = sponsor.Type__c;
				row.organizationName = sponsor.Account__r?.Name;
				row.expected = sponsor.Amount__c;
				row.received = sponsor.Received__c;
				result.funding.add(row);
			}
			result.registrationsPaid = registrationsPaid(eventId);
			result.appeal = appealOf(eventId);
			return result;
		} catch (Exception e) {
			ErrorLogger.log(e, CONTEXT + '.getBudget', eventId);
			throw UserErrors.wrapShowingDml(e, BarnHelp.text('Events', 'Events_Budget_LoadFailed'));
		}
	}

	/** What the event's registrations have paid, as the person can read it; zero when none. */
	public static Decimal registrationsPaid(Id eventId) {
		AggregateResult total = [
			SELECT SUM(Amount_Paid__c) paid
			FROM Event_Registration__c
			WHERE Event__c = :eventId
			WITH USER_MODE
		];
		Decimal paid = (Decimal) total.get('paid');
		return paid == null ? 0 : paid;
	}

	/**
	 * The event's sponsors and partners that have not declined, as the person can read them:
	 * `lines` is how many, `received` what they have given so far.
	 */
	public static AggregateResult sponsorMoney(Id eventId) {
		return [
			SELECT COUNT(Id) lines, SUM(Received__c) received
			FROM Event_Sponsor__c
			WHERE Event__c = :eventId AND Status__c != :DECLINED
			WITH USER_MODE
		];
	}

	/**
	 * The appeal the event names, read as the person: null when the event names none, when
	 * Fundraising is not installed, when the value is not an appeal's ID, or when the person may
	 * not read it.
	 */
	@TestVisible
	private static AppealRow appealOf(Id eventId) {
		List<Event__c> events = [SELECT Appeal_Id__c FROM Event__c WHERE Id = :eventId WITH USER_MODE];
		if (events.isEmpty() || String.isBlank(events[0].Appeal_Id__c)) {
			return null;
		}
		Schema.SObjectType appealType = NamespaceUtil.objectType(APPEAL_OBJECT);
		Schema.SObjectField raisedField = NamespaceUtil.field(appealType, APPEAL_RAISED_FIELD);
		Id appealId = idOrNull(events[0].Appeal_Id__c);
		if (appealType == null || raisedField == null || appealId == null || appealId.getSObjectType() != appealType) {
			return null;
		}
		String raisedName = raisedField.getDescribe().getName();
		try {
			List<SObject> appeals = Database.queryWithBinds(
				'SELECT Id, Name, ' +
					raisedName +
					' FROM ' +
					appealType.getDescribe().getName() +
					' WHERE Id = :appealId',
				new Map<String, Object>{ 'appealId' => appealId },
				AccessLevel.USER_MODE
			);
			if (appeals.isEmpty()) {
				return null;
			}
			AppealRow row = new AppealRow();
			row.id = appeals[0].Id;
			row.name = (String) appeals[0].get('Name');
			row.raised = (Decimal) appeals[0].get(raisedName);
			return row;
		} catch (QueryException noAccess) {
			// The person cannot read appeals or their totals: say nothing about the appeal.
			return null;
		}
	}

	private static Id idOrNull(String value) {
		try {
			return Id.valueOf(value.trim());
		} catch (Exception notAnId) {
			return null;
		}
	}

	private static void fillLabels(Budget result) {
		result.fieldLabels.put('Expenses', Schema.SObjectType.Event_Expense__c.getLabelPlural());
		result.fieldLabels.put('Funding', Schema.SObjectType.Event_Sponsor__c.getLabelPlural());
		Map<String, Schema.SObjectField> expenseFields = Schema.SObjectType.Event_Expense__c.fields.getMap();
		for (
			String name : new List<String>{
				'Name',
				'Category__c',
				'Budgeted__c',
				'Actual__c',
				'Vendor__c',
				'Status__c',
				'Due_Date__c'
			}
		) {
			result.fieldLabels.put(
				'Expense_' + name,
				NamespaceUtil.field(expenseFields, name).getDescribe().getLabel()
			);
		}
		Map<String, Schema.SObjectField> sponsorFields = Schema.SObjectType.Event_Sponsor__c.fields.getMap();
		// The panel's funding columns, by key, and the sponsor field each one shows.
		Map<String, String> fundingKeys = new Map<String, String>{
			'Name' => 'Name',
			'Type__c' => 'Type__c',
			'Account__c' => 'Account__c',
			'Expected__c' => 'Amount__c',
			'Received__c' => 'Received__c'
		};
		for (String key : fundingKeys.keySet()) {
			result.fieldLabels.put(
				'Funding_' + key,
				NamespaceUtil.field(sponsorFields, fundingKeys.get(key)).getDescribe().getLabel()
			);
		}
	}
}
