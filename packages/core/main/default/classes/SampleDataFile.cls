/**
 * A module's sample data set written as JSON and loaded by Core, so a module
 * ships a static resource instead of loader Apex. SampleDataModules finds the file by the same
 * name it would look a module's class up by (for example FundersSampleData), when no class of
 * that name is installed. The format, documented in data/sample/README.md:
 *
 *     {
 *       "module": "Funders",                  the name module detection uses
 *       "countLabel": "Grants",               what the status card's number counts
 *       "count": { "object": "Grant__c", "where": "Sample_Data__c = TRUE" },
 *       "steps": [                            one insert per step, one step per transaction
 *         { "object": "Grant__c", "records": [ { "key": "award", "Name": "...", ... } ] }
 *       ],
 *       "remove": [ { "object": "Grant__c", "where": "Sample_Data__c = TRUE" } ]
 *     }
 *
 * A record is its field values by API name, plus an optional `key` later records point at. A
 * value is a literal, or one of:
 *
 * - `{ "ref": "award" }`: the record of that key this file inserted earlier.
 * - `{ "sample": "H001-1" }`: Core's sample person, household or organization of that key.
 * - `{ "find": "Program__c", "where": "Sample_Data__c = TRUE AND Name = '...'" }`: the newest
 *   record of another module's object the clause matches, read in user mode, so a set can name
 *   a record an earlier module's set loaded; it does not resolve when that object is not
 *   installed or nothing matches.
 * - `{ "hook": "askStage", "input": "Identified" }`: what the module's own hook (SampleDataHook)
 *   answers for that action and input; it does not resolve when the answer is null.
 * - `{ "currentUser": true }`: the person loading the set.
 * - `{ "days": -30, "months": 6, "time": "08:30" }`: today moved by days then months, as a date,
 *   or a date and time (local) for a Date/Time field; `{ "time": "16:00" }` alone for a Time field.
 *   `"zone": "org"` reads the time in the org's time zone instead of the loading person's.
 *
 * A record whose `ref`, `sample`, `find` or `hook` does not resolve is left out, unless the value
 * says `"optional": true`, which leaves that field blank instead: one module never breaks the load
 * because the set it builds on is smaller. A step whose object the person loading cannot create
 * is skipped, and so is a field they cannot set, as the module loaders did. Every insert is in
 * user mode, so the module's own rules run as they would for an administrator.
 *
 * What else a record or a step may say:
 *
 * - A record's `"reuse"`, a value as above: when it resolves, the record is not inserted and its
 *   key stands for the record found instead (the org's own default fund for the set's general
 *   fund). The record found is not the set's, so removal never deletes it.
 * - A step's `"chunk": 100`: its records are inserted that many per stage, for a set larger than
 *   one transaction's automation can take. Keys travel between stages, so a later step (or a
 *   later chunk) points at any record inserted before it.
 * - A step's `"around": "action"`: the module's hook runs that action with the rows about to be
 *   inserted (a `List<SObject>`) before the insert and with null after it, also when it fails,
 *   to stand a rule down for the insert (Giving's default allocation, since every sample gift
 *   carries its own allocations).
 * - A step's `"call": "action"`, with no object: the stage runs the module's hook action and
 *   inserts nothing, so a status comes from the verb the module's daily job or screens use
 *   rather than being typed into the file, and what depends on the org's own settings (the hours
 *   attendance did not already write) is worked out by the module.
 *
 * Removal deletes each `remove` entry's matches in order, a chunk per transaction, with partial
 * success: a record the organization's own records point at refuses the delete (a Restrict lookup
 * or a rule) and is kept, never deleted from under them, and one Warning in the Error Log names
 * each kept record with the reason the platform gave. `where` is SOQL written by the module,
 * never by a user, and must test `Sample_Data__c`. Removal finds and deletes through
 * `SampleDataRemover`, in system mode past sharing, so any admin with Manage BarnCRM Settings
 * removes the whole set, whoever loaded it. An entry may also say:
 *
 * - `"chunk": 100`: rows deleted per stage, below `removeChunkSize`, for records whose delete
 *   runs heavy automation (a gift's rollups and allocations).
 * - `"keep": [ { "where": "Id IN (SELECT ...)", "reason": "..." } ]`: rows of the entry that
 *   records of the organization's own still need, where a delete would not be refused but would
 *   take or blank those records (a master-detail parent, a lookup that clears). Each clause is
 *   added to the entry's `where` (which then has no semi-join of its own) when the entry's turn
 *   comes, after the entries before it are removed; the rows it finds are kept and named in the
 *   same Warning with the clause's reason.
 * - `"around": "action"`: the module's hook runs that action with each chunk's Ids (a
 *   `List<Id>`) before they are deleted and with null after, also when the delete fails: to
 *   reopen Approved hours, which may not be deleted while Approved, or to stand down for the
 *   delete the protection rules that stop a person deleting giving history by accident.
 */
@NamespaceAccessible
public with sharing class SampleDataFile implements SampleDataModule {
	/** Records each removal stage deletes. Tests, the modules' included, lower it. */
	@NamespaceAccessible
	public static Integer removeChunkSize = 200;

	/** Parsed files by resource name, this transaction. Tests put their own here. */
	@TestVisible
	private static Map<String, Map<String, Object>> filesByName = new Map<String, Map<String, Object>>();

	/** Unparsed bodies read by preload, null for a name with no resource, this transaction. */
	private static Map<String, String> bodiesByName = new Map<String, String>();

	/**
	 * Has a module's test load `body` in place of the static resource of that name, where
	 * `@TestVisible` does not reach once the packages are separate. Does nothing outside a test.
	 */
	@NamespaceAccessible
	public static void useForTest(String resourceName, String body) {
		if (Test.isRunningTest()) {
			filesByName.put(resourceName, (Map<String, Object>) JSON.deserializeUntyped(body));
		}
	}

	/**
	 * Reads the named files in one query, so resolving every module's set costs one query
	 * instead of one each (the status card resolves them all on every poll). Parsing stays lazy.
	 */
	public static void preload(List<String> resourceNames) {
		Set<String> unread = new Set<String>();
		for (String name : resourceNames) {
			if (!filesByName.containsKey(name) && !bodiesByName.containsKey(name)) {
				unread.add(name);
			}
		}
		if (unread.isEmpty()) {
			return;
		}
		Map<String, String> bodies = SetupObjectSelector.staticResourceBodies(unread);
		for (String name : unread) {
			bodiesByName.put(name, bodies.get(name));
		}
	}

	/** Core's sample records by Sample_Data_Key__c, read once per transaction. */
	private static Map<String, Id> sampleIdsByKey;

	private final String resourceName;

	private SampleDataFile(String resourceName) {
		this.resourceName = resourceName;
	}

	/** The module file of this static resource name, or null when no such file is installed. */
	@NamespaceAccessible
	public static SampleDataFile find(String resourceName) {
		if (!filesByName.containsKey(resourceName)) {
			String body = bodiesByName.containsKey(resourceName)
				? bodiesByName.get(resourceName)
				: SetupObjectSelector.staticResourceBody(resourceName);
			filesByName.put(
				resourceName,
				String.isBlank(body) ? null : (Map<String, Object>) JSON.deserializeUntyped(body)
			);
		}
		return filesByName.get(resourceName) == null ? null : new SampleDataFile(resourceName);
	}

	private Map<String, Object> root() {
		find(resourceName);
		return filesByName.get(resourceName);
	}

	private List<Object> listOf(String name) {
		return listOf(root().get(name));
	}

	private static List<Object> listOf(Object value) {
		return value == null ? new List<Object>() : (List<Object>) value;
	}

	/** The module's own hook, registered in its catalog row (SampleDataHook). */
	private SampleDataHook hook() {
		return (SampleDataHook) ModuleExtensions.forModule(SampleDataHook.class, moduleName());
	}

	/** Runs a step's or removal entry's `around` action, if it names one: with `input`, or null after. */
	private void around(Map<String, Object> entry, Object input) {
		if (entry.get('around') != null) {
			hook().run((String) entry.get('around'), input);
		}
	}

	// ------------------------------------------------------------------------- SampleDataModule

	@NamespaceAccessible
	public String moduleName() {
		return (String) root().get('module');
	}

	@NamespaceAccessible
	public String countLabel() {
		return (String) root().get('countLabel');
	}

	@NamespaceAccessible
	public Integer countLoaded() {
		return countOf((Map<String, Object>) root().get('count'), null);
	}

	@NamespaceAccessible
	public Boolean hasSampleRecords() {
		for (Object entry : listOf('remove')) {
			if (countOf((Map<String, Object>) entry, 1) > 0) {
				return true;
			}
		}
		return false;
	}

	@NamespaceAccessible
	public void enqueueLoad() {
		SampleDataStageBatch.start(new LoadStages(resourceName));
	}

	@NamespaceAccessible
	public void enqueueRemove() {
		SampleDataRemoveBatch.startRemoval(new RemoveStages(resourceName));
	}

	// ------------------------------------------------------------------------- load

	/**
	 * The load, one step (or one chunk of a chunked step) per stage. Only the keys inserted so far
	 * travel between stages.
	 */
	@NamespaceAccessible
	public with sharing class LoadStages implements SampleDataStages {
		private final String resourceName;
		private Map<String, Id> idsByKey = new Map<String, Id>();

		@NamespaceAccessible
		public LoadStages(String resourceName) {
			this.resourceName = resourceName;
		}

		@NamespaceAccessible
		public String name() {
			return resourceName + '.load';
		}

		@NamespaceAccessible
		public Integer stageCount() {
			Integer stages = 0;
			for (Object step : find(resourceName).listOf('steps')) {
				stages += chunks((Map<String, Object>) step);
			}
			return stages;
		}

		@NamespaceAccessible
		public void runStage(Integer stage) {
			SampleDataFile file = find(resourceName);
			for (Object raw : file.listOf('steps')) {
				Map<String, Object> step = (Map<String, Object>) raw;
				if (stage < chunks(step)) {
					idsByKey.putAll(file.insertStep(step, stage, idsByKey));
					return;
				}
				stage -= chunks(step);
			}
		}

		@NamespaceAccessible
		public void finish() {
			SampleDataModules.startAfter(find(resourceName).moduleName());
		}
	}

	/** How many stages a step takes: one, or one per `chunk` of its records. */
	private static Integer chunks(Map<String, Object> step) {
		Integer size = toInteger(step.get('chunk'));
		return size == 0 ? 1 : Math.max(1, (listOf(step.get('records')).size() + size - 1) / size);
	}

	/**
	 * Whether a step's `whenSetting` checkbox setting is on, so a step for a feature that is off
	 * by default (its records refused by a rule while it is off) is skipped, never failed:
	 * `"whenSetting": { "object": "Projects_Settings__c", "field": "Requests_Enabled__c" }`.
	 * A step without one always runs.
	 */
	@TestVisible
	private static Boolean settingAllows(Map<String, Object> step) {
		Map<String, Object> setting = (Map<String, Object>) step.get('whenSetting');
		return setting == null || SettingsService.flag((String) setting.get('object'), (String) setting.get('field'));
	}

	/**
	 * Runs one chunk of a step (the whole step when it has no `chunk`) and returns the keys of the
	 * records it inserted or reused, mapped to their Ids.
	 */
	private Map<String, Id> insertStep(Map<String, Object> step, Integer chunk, Map<String, Id> idsByKey) {
		Map<String, Id> inserted = new Map<String, Id>();
		if (step.containsKey('call')) {
			hook().run((String) step.get('call'), null);
			return inserted;
		}
		Schema.SObjectType type = NamespaceUtil.objectType((String) step.get('object'));
		if (type == null || !type.getDescribe().isCreateable() || !settingAllows(step)) {
			return inserted;
		}
		List<Object> records = listOf(step.get('records'));
		Integer size = toInteger(step.get('chunk'));
		Integer last = size == 0 ? records.size() : Math.min(records.size(), size * chunk + size);
		List<SObject> rows = new List<SObject>();
		List<String> keys = new List<String>();
		Date today = OrgDate.today();
		for (Integer index = size * chunk; index < last; index++) {
			Map<String, Object> record = (Map<String, Object>) records[index];
			String key = (String) record.get('key');
			Object reused = record.get('reuse') == null
				? null
				: resolve(null, (Map<String, Object>) record.get('reuse'), idsByKey, today);
			if (reused instanceof Id) {
				inserted.put(key, (Id) reused);
				continue;
			}
			SObject row = buildRow(type, record, idsByKey, today);
			if (row != null) {
				rows.add(row);
				keys.add(key);
			}
		}
		if (rows.isEmpty()) {
			return inserted;
		}
		around(step, rows);
		try {
			Database.insert(rows, AccessLevel.USER_MODE);
		} finally {
			around(step, null);
		}
		for (Integer index = 0; index < rows.size(); index++) {
			if (keys[index] != null) {
				inserted.put(keys[index], rows[index].Id);
			}
		}
		return inserted;
	}

	/** One record, or null when a link it needs does not resolve. */
	private SObject buildRow(
		Schema.SObjectType type,
		Map<String, Object> record,
		Map<String, Id> idsByKey,
		Date today
	) {
		SObject row = type.newSObject();
		for (String name : record.keySet()) {
			Schema.SObjectField field = name == 'key' ? null : NamespaceUtil.field(type, name);
			Schema.DescribeFieldResult described = field?.getDescribe();
			if (field == null || !described.isCreateable()) {
				continue;
			}
			Object raw = record.get(name);
			Object value = raw instanceof Map<String, Object>
				? resolve(described, (Map<String, Object>) raw, idsByKey, today)
				: literal(described, raw);
			if (value instanceof Unresolved) {
				return null;
			}
			row.put(field, value);
		}
		return row;
	}

	/** Marks a link that did not resolve. */
	private class Unresolved {
	}

	private Object resolve(
		Schema.DescribeFieldResult field,
		Map<String, Object> spec,
		Map<String, Id> idsByKey,
		Date today
	) {
		// A link resolves to what it names; any other value leaves `found` the spec itself.
		Object found = spec.containsKey('ref')
			? (Object) idsByKey.get((String) spec.get('ref'))
			: spec.containsKey('sample')
					? (Object) sampleIds().get((String) spec.get('sample'))
					: spec.containsKey('find')
							? (Object) newestMatch((String) spec.get('find'), (String) spec.get('where'))
							: spec.containsKey('hook')
									? hook().run((String) spec.get('hook'), spec.get('input'))
									: spec;
		if (found !== spec) {
			return found == null && spec.get('optional') != true ? (Object) new Unresolved() : found;
		}
		if (spec.get('currentUser') == true) {
			return UserInfo.getUserId();
		}
		Time clock = timeOf((String) spec.get('time'));
		if (field.getType() == Schema.DisplayType.TIME) {
			return clock;
		}
		Date day = today.addDays(toInteger(spec.get('days'))).addMonths(toInteger(spec.get('months')));
		if (field.getType() != Schema.DisplayType.DATETIME) {
			return day;
		}
		clock = clock ?? Time.newInstance(0, 0, 0, 0);
		return spec.get('zone') == 'org'
			? Recurrence.localDatetime(day, clock, OrgDate.zone().getID())
			: Datetime.newInstance(day, clock);
	}

	/** A JSON number put in a number field as a Decimal, which every number field takes. */
	private static Object literal(Schema.DescribeFieldResult field, Object raw) {
		if (raw instanceof Integer || raw instanceof Long || raw instanceof Decimal || raw instanceof Double) {
			Decimal value = Decimal.valueOf(String.valueOf(raw));
			if (field.getType() == Schema.DisplayType.INTEGER) {
				return value.intValue();
			}
			return value;
		}
		return raw;
	}

	private static Integer toInteger(Object value) {
		return value == null ? 0 : Integer.valueOf(value);
	}

	private static Time timeOf(String value) {
		if (String.isBlank(value)) {
			return null;
		}
		List<String> parts = value.split(':');
		return Time.newInstance(Integer.valueOf(parts[0]), Integer.valueOf(parts[1]), 0, 0);
	}

	/**
	 * The newest record of an object the clause matches, or null when the object is not in the
	 * org, the person cannot read it, or nothing matches. The clause is the module's, never a
	 * user's.
	 */
	private static Id newestMatch(String objectName, String condition) {
		Schema.DescribeSObjectResult described = NamespaceUtil.describe(objectName);
		if (described == null || !described.isAccessible() || String.isBlank(condition)) {
			return null;
		}
		List<SObject> rows = Database.queryWithBinds(
			'SELECT Id FROM ' + objectName + ' WHERE ' + condition + ' ORDER BY CreatedDate DESC, Id DESC LIMIT 1',
			new Map<String, Object>(),
			AccessLevel.USER_MODE
		);
		return rows.isEmpty() ? null : rows[0].Id;
	}

	/** Core's sample people and accounts by key; a person wins over an account of the same key. */
	private static Map<String, Id> sampleIds() {
		if (sampleIdsByKey == null) {
			sampleIdsByKey = new Map<String, Id>();
			for (Account account : [
				SELECT Id, Sample_Data_Key__c
				FROM Account
				WHERE Sample_Data__c = TRUE AND Sample_Data_Key__c != NULL
				WITH USER_MODE
			]) {
				sampleIdsByKey.put(account.Sample_Data_Key__c, account.Id);
			}
			for (Contact person : [
				SELECT Id, Sample_Data_Key__c
				FROM Contact
				WHERE Sample_Data__c = TRUE AND Sample_Data_Key__c != NULL
				WITH USER_MODE
			]) {
				sampleIdsByKey.put(person.Sample_Data_Key__c, person.Id);
			}
		}
		return sampleIdsByKey;
	}

	// ------------------------------------------------------------------------- removal

	/**
	 * The removal, a chunk per stage. The Ids kept (a refused delete or an entry's `keep`), and
	 * which entries have had their `keep` read, travel between stages.
	 */
	@NamespaceAccessible
	public with sharing class RemoveStages implements SampleDataStages {
		private final String resourceName;
		private Map<Id, String> kept = new Map<Id, String>();
		private Map<Id, String> reasons = new Map<Id, String>();
		private Set<Integer> keepRead = new Set<Integer>();

		@NamespaceAccessible
		public RemoveStages(String resourceName) {
			this.resourceName = resourceName;
		}

		@NamespaceAccessible
		public String name() {
			return resourceName + '.remove';
		}

		/** Each entry's chunks, counted once when the removal starts. */
		@NamespaceAccessible
		public Integer stageCount() {
			// One spare stage per entry: a row an entry leaves out at the start (a cohort a
			// sample session still uses) can go once an earlier entry has been removed. A spare
			// stage with nothing left to remove deletes nothing.
			Integer stages = 0;
			for (Object raw : find(resourceName).listOf('remove')) {
				Map<String, Object> entry = (Map<String, Object>) raw;
				Integer rows = SampleDataRemover.count((String) entry.get('object'), (String) entry.get('where'));
				stages += (rows + chunkOf(entry) - 1) / chunkOf(entry) + 1;
			}
			return stages;
		}

		/** Deletes the first entry's next chunk that has one; a refused row is kept with its reason. */
		@NamespaceAccessible
		public void runStage(Integer stage) {
			SampleDataFile file = find(resourceName);
			List<Object> entries = file.listOf('remove');
			for (Integer index = 0; index < entries.size(); index++) {
				Map<String, Object> entry = (Map<String, Object>) entries[index];
				String objectName = (String) entry.get('object');
				String condition = (String) entry.get('where');
				for (Object raw : keepRead.add(index) ? listOf(entry.get('keep')) : new List<Object>()) {
					Map<String, Object> keep = (Map<String, Object>) raw;
					String clause = '(' + condition + ') AND ' + keep.get('where');
					for (Id recordId : SampleDataRemover.ids(objectName, clause, null, 10000)) {
						kept.put(recordId, objectName);
						reasons.put(recordId, (String) keep.get('reason'));
					}
				}
				List<Id> ids = SampleDataRemover.ids(objectName, condition, kept.keySet(), chunkOf(entry));
				if (ids.isEmpty()) {
					continue;
				}
				List<Database.DeleteResult> results;
				file.around(entry, ids);
				try {
					results = SampleDataRemover.remove(ids, false);
				} finally {
					file.around(entry, null);
				}
				for (Integer row = 0; row < results.size(); row++) {
					if (!results[row].isSuccess()) {
						kept.put(ids[row], objectName);
						reasons.put(ids[row], reasonOf(results[row]));
					}
				}
				return;
			}
		}

		@NamespaceAccessible
		public void finish() {
			SampleDataFile file = find(resourceName);
			logKept(file.moduleName(), kept, reasons);
			SampleDataModules.removeAfter(file.moduleName());
		}
	}

	/** Rows a removal stage deletes of an entry: its own `chunk`, never more than removeChunkSize. */
	private static Integer chunkOf(Map<String, Object> entry) {
		Integer size = toInteger(entry.get('chunk'));
		return size == 0 ? removeChunkSize : Math.min(size, removeChunkSize);
	}

	/** The platform's first reason for refusing a delete. */
	private static String reasonOf(Database.DeleteResult result) {
		List<Database.Error> errors = result.getErrors();
		return errors.isEmpty() ? '' : errors[0].getMessage();
	}

	/**
	 * One Warning naming each record removal kept, by kind, with the platform's reason for each;
	 * null when none was.
	 */
	@TestVisible
	private static String logKept(String moduleName, Map<Id, String> kept, Map<Id, String> reasons) {
		if (kept.isEmpty()) {
			return null;
		}
		Map<String, Set<Id>> byObject = new Map<String, Set<Id>>();
		for (Id recordId : kept.keySet()) {
			String objectName = kept.get(recordId);
			if (!byObject.containsKey(objectName)) {
				byObject.put(objectName, new Set<Id>());
			}
			byObject.get(objectName).add(recordId);
		}
		List<String> parts = new List<String>();
		for (String objectName : byObject.keySet()) {
			Map<Id, String> namesById = SampleDataRemover.names(objectName, byObject.get(objectName));
			List<String> named = new List<String>();
			for (Id recordId : namesById.keySet()) {
				String reason = reasons == null ? null : reasons.get(recordId);
				named.add(namesById.get(recordId) + (String.isBlank(reason) ? '' : ': ' + reason));
			}
			parts.add(NamespaceUtil.describe(objectName).getLabelPlural() + ' (' + String.join(named, '; ') + ')');
		}
		String message = String.format(
			BarnHelp.text('Core', 'Core_SampleData_Kept'),
			new List<Object>{ moduleName, String.join(parts, ', ') }
		);
		ErrorLogger.logMessage(message, 'SampleDataFile', ErrorLogger.SEVERITY_WARNING);
		return message;
	}

	/**
	 * How many rows an entry matches that the person can see, at most `cap` when one is given;
	 * 0 when the object is not installed or the person cannot read it or a field the clause tests
	 * (a Sample Data field only a module's admin set grants), which user mode refuses with a
	 * QueryException: the status card is read by every BarnCRM admin and must not fail. Removal
	 * counts through `SampleDataRemover`.
	 */
	private static Integer countOf(Map<String, Object> entry, Integer cap) {
		if (entry == null) {
			return 0;
		}
		try {
			return Database.countQueryWithBinds(
				'SELECT COUNT() FROM ' +
					(String) entry.get('object') +
					' WHERE ' +
					(String) entry.get('where') +
					(cap == null ? '' : ' LIMIT ' + cap),
				new Map<String, Object>(),
				AccessLevel.USER_MODE
			);
		} catch (QueryException unreadable) {
			return 0;
		}
	}
}
