/**
 * The Giving fund a grant's money is booked to: named by record identifier,
 * never looked up, so Funders installs without Giving.
 *
 * Giving's `Fund__c` is found by describe only, through GrantService's lookups of another
 * module's records. Every read of it runs in user mode, and only its name and Active flag are
 * read.
 */
public with sharing class GrantFundService {
	private static final String FUND_OBJECT = 'Fund__c';
	private static final String ACTIVE_FIELD = 'Active__c';
	private static final Integer FUND_LIMIT = 500;

	/**
	 * Stores each grant's fund in its 18-character form and refuses text that is not a
	 * record identifier, or, where Giving's Fund object exists, an identifier of another object.
	 *
	 * @param grants the grants being saved
	 */
	public static void checkFunds(List<Grant__c> grants) {
		for (SObject refused : GrantService.checkIds(grants, Grant__c.Fund_Id__c, FUND_OBJECT)) {
			refused.addError(Grant__c.Fund_Id__c, BarnHelp.text('Funders', 'Funders_Grant_BadFund'));
		}
	}

	/** Whether funds can be chosen here: Giving is installed and the user can read funds. */
	public static Boolean fundsAvailable() {
		return GrantService.readable(FUND_OBJECT) != null;
	}

	/**
	 * The active funds, by name, as value and label pairs. Empty without Giving.
	 *
	 * @return up to 500 funds the user can see
	 */
	public static List<Map<String, String>> funds() {
		return GrantService.options(FUND_OBJECT, ACTIVE_FIELD, FUND_LIMIT);
	}

	/** The fund's name, or null when Giving is absent or the fund cannot be found. */
	public static String fundName(String fundId) {
		return GrantService.recordName(FUND_OBJECT, fundId);
	}

	/**
	 * Names the fund a grant's money is booked to, or clears it, as the person.
	 *
	 * @param grantId the grant
	 * @param fundId a fund's record identifier, or blank for none
	 */
	public static void setFund(Id grantId, String fundId) {
		String value = GrantService.chosenId(FUND_OBJECT, fundId, BarnHelp.text('Funders', 'Funders_Grant_BadFund'));
		update as user new Grant__c(Id = grantId, Fund_Id__c = value);
	}
}
