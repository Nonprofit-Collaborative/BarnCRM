/**
 * Test setup for the rollup timing setting.
 *
 * By default a save queues its real-time totals and the Rollup Queue recalculates them just
 * after the save, so a test reads them after `Test.stopTest`. The tests that check what the
 * engine calculates, often several saves in one test method with a read after each, switch the
 * org to recalculating in the save instead. The two paths run the same engine over the same
 * marked records; `RollupBackgroundTest` and the Giving `GiftSaveRollupCostTest` pin the queued
 * path and its cost.
 *
 * The setting is the module's `Rollup_Processing` row in the settings store, put there as if deployed.
 */
@IsTest
@NamespaceAccessible
public class RollupTestSupport {
	/** Real-time totals are recalculated in the save. */
	@NamespaceAccessible
	public static void recalculateInTheSave() {
		saveProcessing(RollupService.PROCESSING_IN_SAVE);
	}

	/** Real-time totals are queued and recalculated just after the save: the default. */
	@NamespaceAccessible
	public static void recalculateJustAfterTheSave() {
		saveProcessing(RollupService.PROCESSING_BACKGROUND);
	}

	private static void saveProcessing(String value) {
		ModuleSettings.setForTest('Rollup_Processing', value);
	}

	/**
	 * An unsaved organization account, the child of another when a parent is given: rollups
	 * count an organization's child organizations through `ParentId`.
	 *
	 * @param name the account name
	 * @param parentId the parent organization, or null
	 */
	public static Account organization(String name, Id parentId) {
		return TestDataFactory.organization(
			new Account(
				Name = name,
				ParentId = parentId,
				RecordTypeId = AccountKindsTestData.organizationRecordTypeId()
			)
		);
	}

	/**
	 * A filter document with one condition, as the Rollup Builder saves it.
	 *
	 * @param field the field the condition tests
	 * @param operator the operator, as the builder names it
	 * @param value the value compared
	 */
	public static String filter(String field, String operator, Object value) {
		return JSON.serialize(
			new Map<String, Object>{
				'version' => 1,
				'conditions' => new List<Object>{
					new Map<String, Object>{ 'id' => 1, 'field' => field, 'operator' => operator, 'value' => value }
				}
			}
		);
	}
}
