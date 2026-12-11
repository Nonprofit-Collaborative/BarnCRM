/**
 * The scan that finds the duplicates that were already there.
 *
 * A duplicate rule runs only when somebody saves a record, so the day BarnCRM is installed
 * the platform has never compared last year's imported spreadsheet with itself. The platform's
 * answer, a duplicate job, exists only in the two largest editions. This batch asks the
 * platform to evaluate the org's own active rules against records that already exist, fifty at
 * a time, which is the most one call accepts: people first, then households.
 *
 * It writes nothing but the platform's own duplicate record sets, changes nothing about the
 * records it examines, and merges nothing. It runs as the person who started it, so it
 * sees and records only what they can.
 */
public with sharing class DuplicateScanBatch implements Database.Batchable<SObject>, Database.Stateful {
	/** The Error Log context the scan's summary is written under, and the panel reads. */
	public static final String LOG_CONTEXT = 'Duplicate scan';

	private static final String CONTACT_QUERY = 'SELECT Id FROM Contact';
	private static final String CONTACT_QUERY_WITHOUT_PERSON_ACCOUNTS = 'SELECT Id FROM Contact WHERE IsPersonAccount = false'; // detection-only: used only after isPersonAccountOrg found person accounts, to leave their contact half out of the people pass

	private final String objectName;
	private final List<String> remaining;
	private final Map<String, Id> ruleIdsByName;
	private final List<String> scanned;
	@TestVisible
	private Integer written = 0;
	@TestVisible
	private Integer failedChunks = 0;

	public DuplicateScanBatch(String objectName, List<String> remaining) {
		this(objectName, remaining, new List<String>(), 0, 0);
	}

	/** A later pass, carrying what the passes before it found, so one summary covers the scan. */
	private DuplicateScanBatch(
		String objectName,
		List<String> remaining,
		List<String> scanned,
		Integer written,
		Integer failedChunks
	) {
		this.objectName = objectName;
		this.remaining = remaining == null ? new List<String>() : remaining;
		this.ruleIdsByName = DuplicateSelector.activeRuleIdsByName(new Set<String>{ objectName });
		this.scanned = scanned;
		this.scanned.add(objectName);
		this.written = written;
		this.failedChunks = failedChunks;
	}

	/**
	 * Starts a scan of every reviewed object that has an active duplicate rule, and answers
	 * with the job started, or null when no rule is active for any of them: with nothing to
	 * evaluate, a clean result would be a lie rather than an answer.
	 */
	public static Id start() {
		Set<String> active = DuplicateSelector.objectsWithActiveRules(
			new Set<String>(DuplicateSelector.REVIEWED_OBJECTS)
		);
		List<String> toScan = new List<String>();
		for (String objectName : DuplicateSelector.REVIEWED_OBJECTS) {
			if (active.contains(objectName)) {
				toScan.add(objectName);
			}
		}
		if (toScan.isEmpty()) {
			return null;
		}
		String first = toScan.remove(0);
		return AsyncStarter.batch(
			new DuplicateScanBatch(first, toScan),
			DuplicateService.MAX_RECORDS_PER_CALL,
			'DuplicateScanBatch'
		);
	}

	public Database.QueryLocator start(Database.BatchableContext context) {
		return Database.getQueryLocatorWithBinds(
			queryFor(objectName),
			new Map<String, Object>{ 'householdType' => HouseholdService.householdRecordTypeId() },
			AccessLevel.USER_MODE
		);
	}

	/**
	 * Identifiers only: the matcher reads the records itself. Accounts are households only.
	 * A person stored as an account is kept out of both passes, because the platform
	 * refuses a whole call that includes one when no person account rule is active. In an org
	 * with person accounts their contact half is filtered out by name in the query string, so
	 * nothing here refers to the field where it does not exist.
	 */
	@TestVisible
	private static String queryFor(String objectName) {
		if (objectName == 'Account') {
			return 'SELECT Id FROM Account WHERE RecordTypeId = :householdType';
		}
		return HouseholdService.isPersonAccountOrg() ? CONTACT_QUERY_WITHOUT_PERSON_ACCOUNTS : CONTACT_QUERY;
	}

	public void execute(Database.BatchableContext context, List<SObject> scope) {
		Integer failuresBefore = DuplicateService.failureCount;
		written += scanChunk(scope, ruleIdsByName);
		if (DuplicateService.failureCount > failuresBefore) {
			failedChunks++;
		}
	}

	/**
	 * One chunk: ask the rules, then the match sources, then each installed module's pair source
	 * (`DuplicatePairSource`, such as similar names for people), keep what is new and
	 * actionable, write it down. The rules' pairs come first, so a pair both found is written
	 * once, as the rule's.
	 */
	public static Integer scanChunk(List<SObject> scope, Map<String, Id> ruleIdsByName) {
		List<Id> recordIds = new List<Id>();
		for (SObject record : scope) {
			recordIds.add(record.Id);
		}
		// Checked before the pairs fold together, so a rule's city only household pair never
		// stands in for the same pair a match source found with a real reason.
		List<DuplicateService.Pair> found = DuplicateService.withHouseholdEvidence(
			DuplicateService.matchesFor(recordIds)
		);
		found.addAll(MatchSourceService.pairsFor(recordIds));
		found.addAll(sourcedPairs(recordIds));
		List<DuplicateService.Pair> candidates = DuplicateService.pairsToRecord(
			found,
			DuplicateService.pairsAlreadySuggested(new Set<Id>(recordIds))
		);
		return DuplicateService.recordPairs(
			DuplicateService.withoutDismissed(DuplicateService.actionablePairs(candidates)),
			ruleIdsByName
		);
	}

	/**
	 * The pairs every installed `DuplicatePairSource` finds among these records, in catalog
	 * order. A source that fails is logged and counted as a failed source, and the chunk goes on.
	 */
	@TestVisible
	private static List<DuplicateService.Pair> sourcedPairs(List<Id> recordIds) {
		List<DuplicateService.Pair> found = new List<DuplicateService.Pair>();
		for (Object source : ModuleExtensions.all(DuplicatePairSource.class)) {
			try {
				List<DuplicateService.Pair> pairs = ((DuplicatePairSource) source).pairsFor(recordIds);
				if (pairs != null) {
					found.addAll(pairs);
				}
			} catch (Exception failed) {
				ErrorLogger.log(failed, 'DuplicateScanBatch.sourcedPairs');
				DuplicateService.failureCount++;
			}
		}
		return found;
	}

	/**
	 * Starts the next object, or, after the last one, writes one summary of the whole scan. A
	 * scan that found nothing says so, because "ran and found nothing" and "never ran" are
	 * different facts; and a scan with a chunk it could not check says that at Warning,
	 * because otherwise it would read as a clean result.
	 */
	public void finish(Database.BatchableContext context) {
		// A chunk stopped by a limit was not checked either, and no catch saw it.
		if (DataJobs.chunkStopped(context, null)) {
			failedChunks++;
		}
		if (!remaining.isEmpty()) {
			List<String> next = remaining.clone();
			String objectToScan = next.remove(0);
			Database.executeBatch(
				new DuplicateScanBatch(objectToScan, next, scanned, written, failedChunks),
				DuplicateService.MAX_RECORDS_PER_CALL
			);
			return;
		}
		logSummary();
	}

	@TestVisible
	private void logSummary() {
		List<String> values = new List<String>{
			String.join(scanned, ', '),
			String.valueOf(written),
			String.valueOf(failedChunks)
		};
		String summary = String.format(
			failedChunks > 0
				? BarnHelp.text('Core', 'Core_Duplicates_ScanFinishedWithFailures')
				: BarnHelp.text('Core', 'Core_Duplicates_ScanFinished'),
			values
		);
		ErrorLogger.logMessage(
			summary,
			LOG_CONTEXT,
			failedChunks > 0 ? ErrorLogger.SEVERITY_WARNING : ErrorLogger.SEVERITY_INFO
		);
		// The scan only ever starts from the Duplicates panel, as the person who runs it.
		JobNotifier.aboutSettings(
			UserInfo.getUserId(),
			Label.Core_JobNotice_DuplicateScan,
			false,
			summary,
			JobNotifier.SECTION_DUPLICATE_MATCHING
		);
	}
}
