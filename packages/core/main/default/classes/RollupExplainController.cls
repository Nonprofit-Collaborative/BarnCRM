/**
 * Explain This Number (Rollup Builder ease of use U5): on a record page, each total a
 * BarnCRM rollup fills there, with what it counts in plain words, how many records counted and
 * how many were left out and why, when it was last calculated, and links to the records read.
 * An administrator also sees what the rollup would calculate now.
 *
 * Everything is read in user mode, as the person looking: the rollups (Rollup Builder User or
 * Admin gives read access), the record's fields (a total whose field they cannot read is not
 * listed), and the records counted (they see the ones they can open; the counts say so).
 * Nothing is written. The card loads nothing until the person asks (Explain These Totals), and
 * an administrator's recalculation runs only when asked for separately.
 *
 * A household or organization can have dozens of totals, so the totals share their reads:
 * rollups with the same target conditions share one answer, an administrator's recalculation
 * plans and calculates them all together, and a query any two rollups ask is read once. When the
 * page load nears its query limit, the rollups not yet explained are counted in a note instead.
 */
public with sharing class RollupExplainController {
	/** Queries left to the page load when the panel stops explaining further totals. */
	@TestVisible
	private static final Integer QUERY_RESERVE = 10;
	/** The most queries one household fan out of the engine takes (`RollupAggregator`). */
	private static final Integer FANOUT_QUERIES = 4;

	/** The totals on one record, explained, and a note when some were left unexplained. */
	public class Panel {
		@AuraEnabled
		public List<Explanation> totals { get; set; }
		/** How many more rollups were not explained, in plain words, or null when none. */
		@AuraEnabled
		public String note { get; set; }
		/** Whether the person may ask what each total would calculate now (an administrator). */
		@AuraEnabled
		public Boolean canCalculateNow { get; set; }
	}

	/** One total on the record, explained. */
	public class Explanation {
		@AuraEnabled
		public String definitionId { get; set; }
		@AuraEnabled
		public String fieldLabel { get; set; }
		@AuraEnabled
		public String value { get; set; }
		@AuraEnabled
		public String sentence { get; set; }
		@AuraEnabled
		public String counts { get; set; }
		@AuraEnabled
		public String lastCalculated { get; set; }
		@AuraEnabled
		public RollupPreviewRows.Detail rows { get; set; }
		/** For an administrator only: what the rollup would write now. */
		@AuraEnabled
		public String calculatedNow { get; set; }
	}

	/**
	 * Each active rollup that fills a field of this record, explained. The card asks only when
	 * the person clicks, and asks for the recalculation (the costliest part) only on a second
	 * click.
	 *
	 * @param recordId the record the page shows
	 * @param calculateNow for an administrator, also what each rollup would calculate now
	 */
	@AuraEnabled
	public static Panel explain(Id recordId, Boolean calculateNow) {
		try {
			Panel explained = new Panel();
			explained.totals = new List<Explanation>();
			Boolean administrator = FeatureManagement.checkPermission('Manage_BarnCRM_Settings');
			explained.canCalculateNow = administrator;
			if (recordId == null) {
				return explained;
			}
			Schema.SObjectType recordType = recordId.getSObjectType();
			Map<String, Schema.SObjectField> fields = recordType.getDescribe(SObjectDescribeOptions.DEFERRED)
				.fields.getMap();
			List<Rollup_Definition__c> definitions = new List<Rollup_Definition__c>();
			Set<String> columns = new Set<String>{ 'Id' };
			for (Rollup_Definition__c definition : RollupSelector.selectAllAsUser()) {
				Schema.SObjectField field = NamespaceUtil.field(fields, definition.Target_Field__c);
				if (
					definition.Active__c == true &&
					SettingsService.typeByName(definition.Target_Object__c) == recordType &&
					field != null &&
					field.getDescribe().isAccessible()
				) {
					definitions.add(definition);
					columns.add(field.getDescribe().getName());
				}
			}
			if (definitions.isEmpty()) {
				return explained;
			}
			Schema.SObjectField stamp = NamespaceUtil.field(fields, RollupService.FRESHNESS_FIELD);
			if (stamp != null && stamp.getDescribe().isAccessible()) {
				columns.add(stamp.getDescribe().getName());
			}
			// The entity and the fields come from describe.
			List<SObject> found = Database.queryWithBinds(
				'SELECT ' +
					String.join(new List<String>(columns), ', ') +
					' FROM ' +
					String.valueOf(recordType) +
					' WHERE Id = :recordId',
				new Map<String, Object>{ 'recordId' => recordId },
				AccessLevel.USER_MODE
			);
			// A record the person cannot open, or one deleted since the page loaded, has no
			// totals to explain to them.
			if (found.isEmpty()) {
				return explained;
			}
			SObject record = found[0];
			List<Rollup_Definition__c> filling = new List<Rollup_Definition__c>();
			Integer unexplained = 0;
			Map<String, Boolean> fillsByCondition = new Map<String, Boolean>();
			for (Integer i = 0; i < definitions.size(); i++) {
				Boolean admits = fills(definitions[i], recordType, recordId, fillsByCondition);
				if (admits == null) {
					unexplained = definitions.size() - i;
					break;
				}
				if (admits) {
					filling.add(definitions[i]);
				}
			}
			Map<Id, RollupEngine.Preview> previews;
			if (administrator && calculateNow == true) {
				Integer before = filling.size();
				previews = previewsOf(recordType, filling, recordId, (queriesLeft() - QUERY_RESERVE) / 2);
				unexplained += before - filling.size();
			}
			RollupPreviewRows.Reads reads = new RollupPreviewRows.Reads(QUERY_RESERVE);
			for (Rollup_Definition__c definition : filling) {
				try {
					explained.totals.add(explanationOf(definition, fields, record, stamp, previews, reads));
				} catch (RollupPreviewRows.OutOfQueriesException stopped) {
					unexplained += filling.size() - explained.totals.size();
					break;
				}
			}
			if (unexplained > 0) {
				explained.note = String.format(
					BarnHelp.text('Rollups', 'Core_RollupEase_ExplainMore'),
					new List<String>{ unexplained.format() }
				);
			}
			return explained;
		} catch (Exception caught) {
			throw UserErrors.wrap(
				caught,
				caught instanceof RollupService.RollupServiceException,
				'RollupExplainController',
				BarnHelp.text('Rollups', 'Core_Rollups_UnexpectedError')
			);
		}
	}

	/** The queries this transaction may still start. */
	private static Integer queriesLeft() {
		return Limits.getLimitQueries() - Limits.getQueries();
	}

	/**
	 * Whether the record meets the rollup's target conditions, so the rollup fills it, or null
	 * when finding out would leave the page load fewer than `QUERY_RESERVE` queries. Rollups with
	 * the same conditions share one answer: the shipped totals of a household all test its record
	 * type.
	 */
	private static Boolean fills(
		Rollup_Definition__c definition,
		Schema.SObjectType recordType,
		Id recordId,
		Map<String, Boolean> fillsByCondition
	) {
		String condition = RollupFilterParser.toWhereClause(definition.Target_Filter_JSON__c, recordType);
		if (String.isBlank(condition)) {
			return true;
		}
		if (!fillsByCondition.containsKey(condition)) {
			if (queriesLeft() <= QUERY_RESERVE) {
				return null;
			}
			// The entity comes from describe and the clause from RollupFilterParser, which checks
			// every name and escapes every value.
			Integer matching = Database.countQueryWithBinds(
				'SELECT COUNT() FROM ' + String.valueOf(recordType) + ' WHERE Id = :recordId AND (' + condition + ')',
				new Map<String, Object>{ 'recordId' => recordId },
				AccessLevel.USER_MODE
			);
			fillsByCondition.put(condition, matching > 0);
		}
		return fillsByCondition.get(condition);
	}

	/**
	 * For an administrator, what each rollup would calculate now, by rollup: all of them planned
	 * and calculated together, so rollups reading the same records share their queries. A rollup
	 * that cannot be planned has no preview here and reads as one that failed.
	 *
	 * The rollups whose calculation would take more than `allowance` queries are removed from the
	 * end of `definitions`, so they are counted as not explained rather than shown without it.
	 */
	private static Map<Id, RollupEngine.Preview> previewsOf(
		Schema.SObjectType recordType,
		List<Rollup_Definition__c> definitions,
		Id recordId,
		Integer allowance
	) {
		RollupPlanner.Plan plan = RollupPlanner.plan(recordType, definitions);
		Integer fit = fitting(plan, allowance);
		if (fit < plan.definitions.size()) {
			Id firstLeftOut = plan.definitions[fit].Id;
			Integer position = 0;
			while (definitions[position].Id != firstLeftOut) {
				position++;
			}
			while (definitions.size() > position) {
				definitions.remove(definitions.size() - 1);
			}
			plan = RollupPlanner.plan(recordType, definitions);
		}
		List<RollupEngine.Preview> calculated = RollupEngine.previewAll(plan, recordId);
		Map<Id, RollupEngine.Preview> previews = new Map<Id, RollupEngine.Preview>();
		for (Integer i = 0; i < plan.definitions.size(); i++) {
			previews.put(plan.definitions[i].Id, calculated[i]);
		}
		return previews;
	}

	/**
	 * How many of the plan's definitions, from the first, can be calculated together within
	 * `allowance` queries. Counted generously: the record and the currency rates, each source
	 * query once (a query folded across rollups counts at the first), each household fan out
	 * in full, and each distinct target filter as a query of its own.
	 */
	@TestVisible
	private static Integer fitting(RollupPlanner.Plan plan, Integer allowance) {
		List<Integer> costs = new List<Integer>();
		Set<String> filters = new Set<String>();
		for (String targetFilter : plan.targetFilters) {
			costs.add(String.isNotBlank(targetFilter) && filters.add(targetFilter) ? 1 : 0);
		}
		Set<String> tokens = new Set<String>();
		for (RollupPlanner.SourceQuery query : plan.queries) {
			Integer first = query.measures[0].definitionIndex;
			for (RollupPlanner.Measure measure : query.measures) {
				first = Math.min(first, measure.definitionIndex);
			}
			Integer cost = 1 + (query.token != null && tokens.add(query.token) ? FANOUT_QUERIES : 0);
			costs[first] = costs[first] + cost;
		}
		Integer spent = 2;
		for (Integer i = 0; i < costs.size(); i++) {
			spent += costs[i];
			if (spent > allowance) {
				return i;
			}
		}
		return costs.size();
	}

	private static Explanation explanationOf(
		Rollup_Definition__c definition,
		Map<String, Schema.SObjectField> fields,
		SObject record,
		Schema.SObjectField stamp,
		Map<Id, RollupEngine.Preview> previews,
		RollupPreviewRows.Reads reads
	) {
		Schema.DescribeFieldResult target = NamespaceUtil.field(fields, definition.Target_Field__c).getDescribe();
		Explanation explanation = new Explanation();
		explanation.definitionId = definition.Id;
		explanation.fieldLabel = target.getLabel();
		explanation.value = RollupBuilderController.display(record.get(target.getName()));
		explanation.sentence = RollupSentence.of(definition);
		explanation.rows = RollupPreviewRows.of(definition, record.Id, reads);
		explanation.counts = String.format(
			BarnHelp.text('Rollups', 'Core_RollupEase_ExplainCounts'),
			new List<String>{
				explanation.rows.counted.format(),
				explanation.rows.total.format(),
				(explanation.rows.total - explanation.rows.counted).format()
			}
		);
		Object stamped = stamp == null || !stamp.getDescribe().isAccessible()
			? null
			: record.get(stamp.getDescribe().getName());
		Datetime calculatedAt = stamped instanceof Datetime ? (Datetime) stamped : definition.Last_Calculated__c;
		explanation.lastCalculated = calculatedAt == null
			? BarnHelp.text('Rollups', 'Core_RollupEase_ExplainNever')
			: String.format(
					BarnHelp.text('Rollups', 'Core_RollupEase_ExplainLast'),
					new List<String>{ calculatedAt.format() }
			  );
		if (previews != null) {
			RollupEngine.Preview preview = previews.get(definition.Id);
			explanation.calculatedNow = RollupBuilderController.describe(
				preview == null ? new RollupEngine.Preview() : preview
			);
		}
		return explanation;
	}
}
