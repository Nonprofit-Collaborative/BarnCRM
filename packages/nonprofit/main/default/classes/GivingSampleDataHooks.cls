/**
 * The Fundraising sample set's own steps: GivingSampleData.json is loaded and removed by Core's
 * SampleDataFile, and names these actions where a field value cannot say what the module's rules
 * own (SampleDataHook). Registered for the seam in the Giving module catalog row.
 *
 * - `ownDefaultFund` (a fund's `reuse`): the org's own default fund, which stands in for the
 *   set's unrestricted General Fund, so the org never has two general funds; null when the org
 *   has none, or its default is still the Uncategorized fund a new org starts with, which holds
 *   only gifts nobody designated, so the sample General Fund is created beside it. The org's
 *   fund is not flagged as sample data, so removal never deletes it.
 * - `askStage` (an ask's stage): the org's stage the file's packaged stage names; null when the
 *   org has removed it, and the ask rules then give the ask the org's first stage, so the load
 *   never fails on settings.
 * - `noDefaultAllocations` (around the gift inserts): every sample gift carries its own
 *   allocations, inserted in their own step across the set's funds, so the rule that would put
 *   an unallocated gift in the default fund is stood down for the insert and the caller's own
 *   value restored after it. Without this each gift would arrive with a default allocation and
 *   then a second, real one.
 * - `markOverdue` (a step, last): marks the installments already past due Overdue with the same
 *   method the daily job calls, so the set's lapsed monthly donor is genuinely overdue rather
 *   than labelled overdue. A failure is logged, not thrown: a set that loaded is worth more than
 *   a status that did not settle.
 * - `standDownProtection` (around the removal's deletes): stands down for the delete the two
 *   rules that stop a person deleting giving history by accident. An installment a sample gift
 *   paid still reads as paid until the rollups next run, so without this the sample commitments
 *   would refuse to go. The bypass is per transaction and cleared after each chunk, so the
 *   administrator's own next delete is protected as usual.
 *
 * Nothing in the set is receipted: a receipt number locks a gift against deletion, and a sample
 * set that cannot be removed is worse than none. Rollup fields are not recalculated by the load:
 * gift rollups run on the nightly reconciliation, and the admin guide sends the reader to
 * Recalculate on the Rollups page.
 */
@NamespaceAccessible
public with sharing class GivingSampleDataHooks implements SampleDataHook {
	private static final String CONTEXT = 'GivingSampleDataHooks';

	/** The registry rows whose delete protection the removal stands down. */
	private static final List<String> PROTECTION = new List<String>{ 'Commitment_Schedule', 'Installment_Protection' };

	/** The default allocation rule's setting before the sample gift insert stood it down. */
	private static Boolean callerSuppression = false;

	@NamespaceAccessible
	public GivingSampleDataHooks() {
		// Built by name from Core (ModuleExtensions), so it needs a public constructor.
		return;
	}

	public Object run(String action, Object input) {
		switch on action {
			when 'ownDefaultFund' {
				return ownDefaultFund();
			}
			when 'askStage' {
				return AskRules.matchStage((String) input, AskRules.stages());
			}
			when 'noDefaultAllocations' {
				if (input != null) {
					callerSuppression = GiftService.suppressDefaultAllocations;
				}
				GiftService.suppressDefaultAllocations = input != null || callerSuppression;
			}
			when 'standDownProtection' {
				for (String automation : PROTECTION) {
					if (input != null) {
						AutomationControl.bypass(automation);
					} else {
						AutomationControl.clearBypass(automation);
					}
				}
			}
			when 'markOverdue' {
				try {
					CommitmentService.markOverdue();
				} catch (Exception failed) {
					ErrorLogger.log(failed, CONTEXT);
				}
			}
			when else {
				throw new IllegalArgumentException(action);
			}
		}
		return null;
	}

	/** The org's own default fund, unless it is the Uncategorized fund a new org starts with. */
	private static Id ownDefaultFund() {
		Id fundId = GiftService.resolveDefaultFundId();
		for (Fund__c fund : FundSelector.selectById(new Set<Id>{ fundId })) {
			if (fund.Name != Label.Giving_Fund_DefaultName) {
				return fund.Id;
			}
		}
		return null;
	}
}
