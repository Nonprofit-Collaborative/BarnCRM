/**
 * The module's own bookkeeping on Connector Recipe and Connector Run, past sharing (without sharing register). A Flow action queues a run for someone who
 * cannot see the private recipe, and the runner and the recipe clock, as a recipe identity, read
 * and update every recipe and run of their lane. Its own queries and writes touch no other
 * object; the two exceptions are `runInSystemMode` and `pollInSystemMode`, through which only a
 * recipe an admin set to System runs its steps and polls its object. The webhook receiver's
 * Site guest, which has no object access, finds its recipe by token hash and stores a Received
 * run here, and reads its own Error Log warnings to write one an hour. An App Poll's
 * runs are saved here, and a person's erasure, whoever erases, finds and deletes the
 * runs that name them.
 */
public without sharing class ConnectorRunStore {
	public static final String QUEUED = 'Queued';
	/** A webhook post stored by the receiver, run as a Queued run is. */
	public static final String RECEIVED = 'Received';
	/** The statuses the runner takes. */
	public static final Set<String> READY = new Set<String>{ QUEUED, RECEIVED };
	/**
	 * Taken by a runner job before it starts (a write cannot come before a callout in the job
	 * itself): the next job runs it, and a job that dies fails the ones it had begun.
	 */
	public static final String RUNNING = 'Running';
	public static final String WAITING = 'Waiting';
	public static final String SUCCEEDED = 'Succeeded';
	public static final String SKIPPED = 'Skipped';
	public static final String FAILED = 'Failed';
	public static final String ACTIVE = 'Active';
	public static final String PAUSED = 'Paused';
	public static final String PAUSED_BY_FAILURES = 'PausedByFailures';
	/** The trigger kinds the clock runs. */
	public static final Set<String> CLOCK_KINDS = new Set<String>{ 'Schedule', 'RecordChange', 'AppPoll' };
	/** Runs the nightly step may delete. */
	public static final Set<String> FINISHED = new Set<String>{ SUCCEEDED, SKIPPED, FAILED };
	public static final Set<String> ALL_RUN_AS = new Set<String>{ 'Automation', 'System', 'IntegrationUser' };
	/** The longest a run's input, state or step log may be (Long Text Area 131072). */
	public static final Integer MAX_TEXT = 131072;
	/** Runs the nightly step deletes at most in one night. */
	public static final Integer MOST_DELETED = 9000;
	/** A batch run's input stays well under the 131,072 a run's Input holds. */
	public static final Integer BATCH_TEXT = 120000;

	/** Each recipe a job's runs need, read once per job (definition, or draft for Test runs). */
	private static Map<Id, Integration_Builder_Recipe__c> recipes = new Map<Id, Integration_Builder_Recipe__c>();

	/**
	 * A lane's Queued runs, oldest first, with what the runner needs of them: Test runs, and runs
	 * of Active recipes unless `testsOnly` (paused).
	 */
	public static List<Integration_Builder_Run__c> queued(Integer most, Set<String> runAs, Boolean testsOnly) {
		return runsIn(READY, most, runAs, testsOnly);
	}

	/** The runs a runner job of the lane took before it started (`claim`), oldest first. */
	public static List<Integration_Builder_Run__c> running(Integer most, Set<String> runAs, Boolean testsOnly) {
		return runsIn(new Set<String>{ RUNNING }, most, runAs, testsOnly);
	}

	private static List<Integration_Builder_Run__c> runsIn(
		Set<String> statuses,
		Integer most,
		Set<String> runAs,
		Boolean testsOnly
	) {
		Set<String> runnable = runnableStatuses(testsOnly);
		return [
			SELECT
				Id,
				Name,
				Recipe__c,
				Recipe__r.Name,
				Recipe__r.Record_Owner_Id__c,
				Recipe__r.Retry_Attempts__c,
				Recipe__r.Watermark__c,
				Status__c,
				Started_By__c,
				Event_Key__c,
				Ran_As__c,
				Recipe_Version__c,
				Input_JSON__c,
				State_JSON__c,
				Step_Log_JSON__c,
				Attempt__c,
				Failed_Step__c,
				Started_At__c,
				Records_Written__c,
				Is_Test__c
			FROM Integration_Builder_Run__c
			WHERE
				Status__c IN :statuses
				AND Ran_As__c IN :runAs
				AND (Is_Test__c = TRUE
				OR Recipe__r.Status__c IN :runnable)
			WITH SYSTEM_MODE
			ORDER BY CreatedDate, Id
			LIMIT :most
		];
	}

	/** Whether the lane has runs to run: Queued, or Running and not yet run. */
	public static Boolean anyQueued(Set<String> runAs, Boolean testsOnly) {
		Set<String> runnable = runnableStatuses(testsOnly);
		Set<String> open = new Set<String>{ QUEUED, RECEIVED, RUNNING };
		return [
				SELECT COUNT()
				FROM Integration_Builder_Run__c
				WHERE
					Status__c IN :open
					AND Ran_As__c IN :runAs
					AND (Is_Test__c = TRUE
					OR Recipe__r.Status__c IN :runnable)
				WITH SYSTEM_MODE
				LIMIT 1
			] > 0;
	}

	/**
	 * Takes the lane's oldest Queued runs for the next runner job, up to `most` Running in all,
	 * and says whether that job has any. Called only where a write may follow every callout: the
	 * start event's trigger and the end of a job.
	 */
	public static Boolean claim(Integer most, Set<String> runAs, Boolean testsOnly) {
		Integer taken = running(most, runAs, testsOnly).size();
		List<Integration_Builder_Run__c> next = taken >= most
			? new List<Integration_Builder_Run__c>()
			: queued(most - taken, runAs, testsOnly);
		for (Integration_Builder_Run__c run : next) {
			run.Status__c = RUNNING;
		}
		update as system next;
		return taken + next.size() > 0;
	}

	/** Reads, once, the recipes a job's runs need: the published definition, or the draft for a Test. */
	public static void loadRecipes(List<Integration_Builder_Run__c> runs) {
		Set<Id> live = new Set<Id>();
		Set<Id> tested = new Set<Id>();
		for (Integration_Builder_Run__c run : runs) {
			if (run.Is_Test__c == true) {
				tested.add(run.Recipe__c);
			} else {
				live.add(run.Recipe__c);
			}
		}
		for (Integration_Builder_Recipe__c row : [
			SELECT Id, Version__c, Definition_JSON__c
			FROM Integration_Builder_Recipe__c
			WHERE Id IN :live
			WITH SYSTEM_MODE
		]) {
			recipes.put(row.Id, row);
		}
		for (Integration_Builder_Recipe__c row : [
			SELECT Id, Version__c, Definition_JSON__c, Draft_JSON__c
			FROM Integration_Builder_Recipe__c
			WHERE Id IN :tested
			WITH SYSTEM_MODE
		]) {
			recipes.put(row.Id, row);
		}
	}

	/** The recipe document a run runs: its draft for a Test, else the published definition. */
	public static String definitionOf(Integration_Builder_Run__c run) {
		Integration_Builder_Recipe__c recipe = recipeOf(run);
		return recipe == null ? null : (run.Is_Test__c == true ? recipe.Draft_JSON__c : recipe.Definition_JSON__c);
	}

	/** The recipe's current version, the one a run now runs. */
	public static Decimal versionOf(Integration_Builder_Run__c run) {
		Integration_Builder_Recipe__c recipe = recipeOf(run);
		return recipe == null ? null : recipe.Version__c;
	}

	private static Integration_Builder_Recipe__c recipeOf(Integration_Builder_Run__c run) {
		Integration_Builder_Recipe__c recipe = recipes.get(run.Recipe__c);
		if (recipe == null || (run.Is_Test__c == true && !recipe.isSet('Draft_JSON__c'))) {
			loadRecipes(new List<Integration_Builder_Run__c>{ run });
			recipe = recipes.get(run.Recipe__c);
		}
		return recipe;
	}

	/**
	 * Items in order, in chunks whose JSON stays under `room` characters (a batch run's input):
	 * a single item over it is a chunk of its own.
	 */
	public static List<List<Object>> chunks(List<Object> items, Integer room) {
		List<List<Object>> found = new List<List<Object>>();
		List<Object> chunk = new List<Object>();
		Integer size = 0;
		for (Object item : items) {
			Integer length = JSON.serialize(item).length();
			if (!chunk.isEmpty() && size + length > room) {
				found.add(chunk);
				chunk = new List<Object>();
				size = 0;
			}
			chunk.add(item);
			size += length;
		}
		found.add(chunk);
		return found;
	}

	/** An Active recipe by name, for the Flow action, whoever runs the flow. */
	public static Integration_Builder_Recipe__c activeByName(String name) {
		for (Integration_Builder_Recipe__c recipe : [
			SELECT Id, Name, Run_As__c, Version__c, Trigger_Kind__c
			FROM Integration_Builder_Recipe__c
			WHERE Name = :name AND Status__c = :ACTIVE
			WITH SYSTEM_MODE
			LIMIT 1
		]) {
			return recipe;
		}
		return null;
	}

	private static Set<String> runnableStatuses(Boolean testsOnly) {
		return testsOnly == true ? new Set<String>() : new Set<String>{ ACTIVE };
	}

	/**
	 * Whether a lane needs its heartbeat: an Active Schedule or Record Change recipe, or a
	 * Waiting or Queued run it may run. A Running run counts as Queued: it is claimed for a runner
	 * job, and if that job could not be queued the beat's start event is what starts one.
	 */
	public static Boolean clockNeeded(Set<String> runAs) {
		Set<String> open = new Set<String>{ QUEUED, RECEIVED, RUNNING, WAITING };
		return [
				SELECT COUNT()
				FROM Integration_Builder_Recipe__c
				WHERE Status__c = :ACTIVE AND Trigger_Kind__c IN :CLOCK_KINDS AND Run_As__c IN :runAs
				WITH SYSTEM_MODE
				LIMIT 1
			] > 0 ||
			[
				SELECT COUNT()
				FROM Integration_Builder_Run__c
				WHERE
					Status__c IN :open
					AND Ran_As__c IN :runAs
					AND (Is_Test__c = TRUE
					OR Recipe__r.Status__c = :ACTIVE)
				WITH SYSTEM_MODE
				LIMIT 1
			] > 0;
	}

	/** A lane's Active Schedule and Record Change recipes that are due, most overdue first. */
	public static List<Integration_Builder_Recipe__c> due(Set<String> runAs, Datetime now) {
		return [
			SELECT
				Id,
				Name,
				Status__c,
				Run_As__c,
				Version__c,
				Trigger_Kind__c,
				Definition_JSON__c,
				Watermark__c,
				Next_Run_At__c,
				Ignore_Own_Changes__c,
				Consecutive_Failures__c,
				Pause_After_Failures__c
			FROM Integration_Builder_Recipe__c
			WHERE
				Status__c = :ACTIVE
				AND Trigger_Kind__c IN :CLOCK_KINDS
				AND Run_As__c IN :runAs
				AND (Next_Run_At__c = NULL
				OR Next_Run_At__c <= :now)
			WITH SYSTEM_MODE
			ORDER BY Next_Run_At__c NULLS FIRST
			LIMIT 50
		];
	}

	/**
	 * Waiting runs whose time has come are queued again: a retry, which has a failed step,
	 * counts an attempt; a run waiting on a Load Rows pass does not.
	 */
	public static void releaseWaiting(Set<String> runAs) {
		Datetime now = Datetime.now();
		List<Integration_Builder_Run__c> due = [
			SELECT Id, Attempt__c, Failed_Step__c
			FROM Integration_Builder_Run__c
			WHERE Status__c = :WAITING AND Ran_As__c IN :runAs AND Next_Attempt_At__c <= :now
			WITH SYSTEM_MODE
			LIMIT 200
		];
		for (Integration_Builder_Run__c run : due) {
			run.Status__c = QUEUED;
			if (run.Failed_Step__c != null) {
				run.Attempt__c = (run.Attempt__c == null ? 0 : run.Attempt__c) + 1;
			}
			run.Failed_Step__c = null;
			run.Error_Message__c = null;
			run.Next_Attempt_At__c = null;
		}
		update as system due;
	}

	/** The clock's writes for one beat: the runs it started and the recipes it moved on. */
	public static void clockSave(List<Integration_Builder_Run__c> runs, List<Integration_Builder_Recipe__c> recipes) {
		insert as system runs;
		update as system recipes;
	}

	/**
	 * Inserts Queued runs and publishes each lane's start event after commit; its trigger starts
	 * the runner as that lane's identity, never as the person asking.
	 */
	public static List<Integration_Builder_Run__c> queue(List<Integration_Builder_Run__c> runs) {
		Set<String> lanes = new Set<String>();
		for (Integration_Builder_Run__c run : runs) {
			run.Status__c = QUEUED;
			lanes.add(ConnectorClock.laneOf(run.Ran_As__c));
			if (run.Input_JSON__c != null && run.Input_JSON__c.length() > MAX_TEXT) {
				throw new ConnectorRecipeDocument.DocumentException(
					BarnHelp.text('Connector', 'Connector_Run_ErrorTooLarge')
				);
			}
		}
		insert as system runs;
		ConnectorClock.publish(lanes);
		return runs;
	}

	/**
	 * Saves what the runner did and each finished recipe's Last Run At, and counts failures in a
	 * row: a finished non-test run resets the count or adds one, and a recipe that reaches
	 * its Pause After Failures is Paused by Failures. Returns an Error Log line per paused recipe.
	 */
	public static List<String> save(List<Integration_Builder_Run__c> runs, Map<Id, Datetime> lastRuns) {
		update as system runs;
		Map<Id, Integration_Builder_Recipe__c> recipes = new Map<Id, Integration_Builder_Recipe__c>(
			[
				SELECT Id, Name, Status__c, Consecutive_Failures__c, Pause_After_Failures__c
				FROM Integration_Builder_Recipe__c
				WHERE Id IN :lastRuns.keySet()
				WITH SYSTEM_MODE
			]
		);
		List<String> paused = new List<String>();
		for (Integration_Builder_Run__c run : runs) {
			Integration_Builder_Recipe__c recipe = recipes.get(run.Recipe__c);
			if (recipe != null && run.Is_Test__c != true) {
				count(recipe, run.Status__c, paused);
			}
		}
		for (Id recipeId : lastRuns.keySet()) {
			if (recipes.containsKey(recipeId)) {
				recipes.get(recipeId).Last_Run_At__c = lastRuns.get(recipeId);
			}
		}
		update as system recipes.values();
		return paused;
	}

	private static void count(Integration_Builder_Recipe__c recipe, String status, List<String> paused) {
		if (status == SUCCEEDED || status == SKIPPED) {
			recipe.Consecutive_Failures__c = 0;
		} else if (status == FAILED) {
			recipe.Consecutive_Failures__c =
				(recipe.Consecutive_Failures__c == null ? 0 : recipe.Consecutive_Failures__c) + 1;
			if (recipe.Status__c == ACTIVE && recipe.Consecutive_Failures__c >= ConnectorRecipes.pauseAfter(recipe)) {
				recipe.Status__c = PAUSED_BY_FAILURES;
				paused.add(
					BarnHelp.text(
						'Connector',
						'Connector_Log_Paused',
						new List<Object>{ recipe.Name, recipe.Consecutive_Failures__c.intValue() }
					)
				);
			}
		}
	}

	/** Failed runs queued again from their failed steps; the start events follow. */
	public static void retry(List<Integration_Builder_Run__c> runs) {
		Set<String> lanes = new Set<String>();
		for (Integration_Builder_Run__c run : runs) {
			run.Status__c = QUEUED;
			run.Attempt__c = (run.Attempt__c == null ? 0 : run.Attempt__c) + 1;
			run.Failed_Step__c = null;
			run.Error_Message__c = null;
			run.Finished_At__c = null;
			run.Next_Attempt_At__c = null;
			lanes.add(ConnectorClock.laneOf(run.Ran_As__c));
		}
		update as system runs;
		ConnectorClock.publish(lanes);
	}

	public static void retry(Integration_Builder_Run__c run) {
		retry(new List<Integration_Builder_Run__c>{ run });
	}

	/**
	 * A System recipe's steps: the admin chose, with a confirmation, that this recipe skips
	 * object, field and sharing checks, and Org Checkup lists it. `ConnectorStepRunner` runs every
	 * query and write of such a run in system mode; calling it from here skips sharing too.
	 */
	public static Integration_Builder_Run__c runInSystemMode(ConnectorStepRunner steps) {
		return steps.execute();
	}

	/** A System recipe's Record Change poll, past sharing, for the same reason. */
	public static List<Integration_Builder_Run__c> pollInSystemMode(ConnectorTriggers poller) {
		return poller.poll();
	}

	/** Marks runs a crashed runner left mid-way as failed, with a plain message (the Finalizer). */
	public static void failStopped(Set<Id> runIds, String message) {
		List<Integration_Builder_Run__c> runs = new List<Integration_Builder_Run__c>();
		for (Id runId : runIds) {
			runs.add(
				new Integration_Builder_Run__c(
					Id = runId,
					Status__c = FAILED,
					Error_Message__c = message.left(1000),
					Finished_At__c = Datetime.now()
				)
			);
		}
		update as system runs;
	}

	/**
	 * The nightly cleanup: finished runs older than their recipe's Keep Runs Days, at most
	 * 9,000 a night; what is left goes the next night. Returns how many were deleted.
	 */
	public static Integer deleteExpired() {
		Map<Integer, Set<Id>> byDays = new Map<Integer, Set<Id>>();
		for (Integration_Builder_Recipe__c recipe : [
			SELECT Id, Keep_Runs_Days__c
			FROM Integration_Builder_Recipe__c
			WITH SYSTEM_MODE
			LIMIT 2000
		]) {
			Integer days = ConnectorRecipes.keepDays(recipe);
			if (!byDays.containsKey(days)) {
				byDays.put(days, new Set<Id>());
			}
			byDays.get(days).add(recipe.Id);
		}
		Integer deleted = 0;
		for (Integer days : byDays.keySet()) {
			Integer room = MOST_DELETED - deleted;
			if (room <= 0) {
				break;
			}
			Set<Id> recipeIds = byDays.get(days);
			Datetime cutoff = Datetime.now().addDays(-days);
			List<Integration_Builder_Run__c> old = [
				SELECT Id
				FROM Integration_Builder_Run__c
				WHERE Recipe__c IN :recipeIds AND CreatedDate < :cutoff AND Status__c IN :FINISHED
				WITH SYSTEM_MODE
				LIMIT :room
			];
			delete as system old;
			deleted += old.size();
		}
		return deleted;
	}

	/** How many runs it may run have waited Queued or Running longer than the minutes given. */
	public static Integer queuedLongerThan(Integer minutes) {
		Datetime before = Datetime.now().addMinutes(-minutes);
		Set<String> open = new Set<String>{ QUEUED, RECEIVED, RUNNING };
		return [
			SELECT COUNT()
			FROM Integration_Builder_Run__c
			WHERE
				Status__c IN :open
				AND LastModifiedDate < :before
				AND (Is_Test__c = TRUE
				OR Recipe__r.Status__c = :ACTIVE)
			WITH SYSTEM_MODE
		];
	}

	// ---------------------------------------------------------------------------------------
	// The webhook receiver: the Site guest has no object access
	// ---------------------------------------------------------------------------------------

	/** A published Webhook recipe by its token hash, or null. */
	public static Integration_Builder_Recipe__c webhookRecipe(String tokenHash) {
		for (Integration_Builder_Recipe__c recipe : [
			SELECT Id, Name, Run_As__c, Version__c, Definition_JSON__c, Webhook_Hourly_Cap__c
			FROM Integration_Builder_Recipe__c
			WHERE
				Webhook_Token_Hash__c = :tokenHash
				AND Trigger_Kind__c = :ConnectorWebhooks.WEBHOOK
				AND Status__c != :ConnectorRecipes.DRAFT
			WITH SYSTEM_MODE
			LIMIT 1
		]) {
			return recipe;
		}
		return null;
	}

	/** Posts stored for a recipe since a time, counted up to `most`. */
	public static Integer webhookPostsSince(Id recipeId, Datetime since, Integer most) {
		return [
			SELECT COUNT()
			FROM Integration_Builder_Run__c
			WHERE Recipe__c = :recipeId AND Started_By__c = :ConnectorWebhooks.WEBHOOK AND CreatedDate > :since
			WITH SYSTEM_MODE
			LIMIT :most
		];
	}

	/** Whether the receiver already wrote an Error Log entry about this recipe since a time. */
	public static Boolean loggedSince(String context, Id recipeId, Datetime since) {
		String reference = String.valueOf(recipeId);
		return [
				SELECT COUNT()
				FROM Error_Log__c
				WHERE Context__c = :context AND Record_Reference__c = :reference AND CreatedDate > :since
				WITH SYSTEM_MODE
				LIMIT 1
			] > 0;
	}

	/**
	 * Stores a Received run. Returns its Reference, or, when its Event Key was stored before (a
	 * resend), the first run's Reference and stores nothing.
	 */
	public static String storeReceived(Integration_Builder_Run__c run) {
		Database.SaveResult saved = Database.insert(run, false, AccessLevel.SYSTEM_MODE);
		if (saved.isSuccess()) {
			return run.Reference__c;
		}
		if (run.Event_Key__c == null || saved.getErrors()[0].getStatusCode() != StatusCode.DUPLICATE_VALUE) {
			throw new DmlException(BarnHelp.text('Connector', 'Connector_Log_WebhookStore'));
		}
		for (Integration_Builder_Run__c first : [
			SELECT Reference__c
			FROM Integration_Builder_Run__c
			WHERE Event_Key__c = :run.Event_Key__c
			WITH SYSTEM_MODE
			LIMIT 1
		]) {
			return first.Reference__c;
		}
		return '';
	}

	// ---------------------------------------------------------------------------------------
	// App Poll
	// ---------------------------------------------------------------------------------------

	/** Whether an App Poll recipe's poll run is still Queued, Running or Waiting. */
	public static Boolean pollPending(Id recipeId) {
		String key = recipeId + ConnectorAppPoll.POLL_KEY + '%';
		Set<String> pending = new Set<String>{ QUEUED, RUNNING, WAITING };
		return [
				SELECT COUNT()
				FROM Integration_Builder_Run__c
				WHERE Event_Key__c LIKE :key AND Status__c IN :pending
				WITH SYSTEM_MODE
			] > 0;
	}

	/** A poll's item runs, the recipes' moved Watermarks, and the spent poll runs deleted. */
	public static void pollSave(
		List<Integration_Builder_Run__c> found,
		List<Integration_Builder_Recipe__c> recipes,
		List<Integration_Builder_Run__c> spent
	) {
		insert as system found;
		update as system recipes;
		delete as system spent;
	}

	// ---------------------------------------------------------------------------------------
	// Erasing a person
	// ---------------------------------------------------------------------------------------

	/** Most runs an erasure's search may find; more refuses the erasure, so none is missed. */
	public static final Integer MOST_SEARCHED = 2000;
	/**
	 * The search cap in force: MOST_SEARCHED. Tests lower it, since a search returning 2,000 runs
	 * outlasts the search service's time limit when tests run in parallel ("Search unavailable").
	 */
	@TestVisible
	private static Integer searchCap = MOST_SEARCHED;
	/** Runs changed this recently are read as well: the search index may not hold them yet. */
	public static final Integer RECENT_MINUTES = 60;
	/** Runs read together while an erasure checks them. */
	private static final Integer READ_CHUNK = 20;
	private static final String SEARCH_RESERVED = '\\?&|!{}[]()^~*:"\'+-';
	private static final String LOCAL_PART = 'abcdefghijklmnopqrstuvwxyz0123456789._%+-\'';
	private static final String DOMAIN_PART = 'abcdefghijklmnopqrstuvwxyz0123456789-_';

	/**
	 * The runs whose Input, State or Step Log names a person: their record Id, in its 15
	 * or 18 character form, or one of their email addresses (lower case), as a whole address,
	 * ignoring capitals. Long text cannot be filtered in a query, so the search index names the
	 * runs to read, with every run changed in the last hour, and each is read and checked here, a
	 * few at a time. Null when the search found its most, or there are more to read than one
	 * transaction can, so some might be missed.
	 */
	public static List<Id> runsNaming(Id personId, List<String> emails) {
		String id15 = String.valueOf(personId).left(15);
		List<String> terms = new List<String>{ '"' + String.valueOf(personId) + '"', '"' + id15 + '"' };
		for (String email : emails) {
			terms.add('"' + searchEscaped(email) + '"');
		}
		// The object by its full name: fixed search results in a namespaced org's tests match on it.
		List<List<SObject>> hits = Search.query(
			'FIND {' +
				String.join(terms, ' OR ') +
				'} IN ALL FIELDS RETURNING ' +
				String.valueOf(Integration_Builder_Run__c.SObjectType) +
				'(Id) LIMIT ' +
				searchCap,
			AccessLevel.SYSTEM_MODE
		);
		if (hits[0].size() >= searchCap) {
			return null;
		}
		Set<Id> candidates = new Set<Id>();
		for (SObject hit : hits[0]) {
			candidates.add(hit.Id);
		}
		Datetime since = Datetime.now().addMinutes(-RECENT_MINUTES);
		for (Integration_Builder_Run__c recent : [
			SELECT Id
			FROM Integration_Builder_Run__c
			WHERE SystemModstamp >= :since
			WITH SYSTEM_MODE
			ORDER BY SystemModstamp DESC
			LIMIT :MOST_SEARCHED
		]) {
			candidates.add(recent.Id);
		}
		List<Id> found = new List<Id>();
		List<Id> left = new List<Id>(candidates);
		for (Integer start = 0; start < left.size(); start += READ_CHUNK) {
			// A run's three texts may hold 393,216 characters, so a few are read at a time, and the
			// erasure is refused, as for too many, before the transaction could run out.
			if (
				Limits.getHeapSize() > Limits.getLimitHeapSize() / 2 ||
				Limits.getQueries() >= Limits.getLimitQueries() - 10
			) {
				return null;
			}
			List<Id> chunk = new List<Id>();
			for (Integer i = start; i < Math.min(start + READ_CHUNK, left.size()); i++) {
				chunk.add(left[i]);
			}
			for (Integration_Builder_Run__c run : [
				SELECT Id, Input_JSON__c, State_JSON__c, Step_Log_JSON__c
				FROM Integration_Builder_Run__c
				WHERE Id IN :chunk
				WITH SYSTEM_MODE
			]) {
				if (
					names(run.Input_JSON__c, id15, emails) ||
					names(run.State_JSON__c, id15, emails) ||
					names(run.Step_Log_JSON__c, id15, emails)
				) {
					found.add(run.Id);
				}
			}
		}
		return found;
	}

	/** Deletes the runs an erasure found: module bookkeeping, past sharing. */
	public static void deleteRuns(List<Id> runIds) {
		List<Integration_Builder_Run__c> runs = new List<Integration_Builder_Run__c>();
		for (Id runId : runIds) {
			runs.add(new Integration_Builder_Run__c(Id = runId));
		}
		delete as system runs;
	}

	/**
	 * Whether text names the person: the 15 character Id (which the 18 starts with, capitals
	 * kept), or an address with no address character just before it and no more of its domain
	 * just after it, so `ann@example.org` is not found in `joann@example.org` or
	 * `ann@example.org.uk`.
	 */
	@TestVisible
	private static Boolean names(String text, String id15, List<String> emails) {
		if (String.isBlank(text)) {
			return false;
		}
		if (text.contains(id15)) {
			return true;
		}
		String lower = text.toLowerCase();
		for (String email : emails) {
			Integer at = lower.indexOf(email);
			while (at >= 0) {
				Integer after = at + email.length();
				Boolean starts = at == 0 || !LOCAL_PART.contains(lower.substring(at - 1, at));
				Boolean ends =
					after >= lower.length() ||
					!(DOMAIN_PART.contains(lower.substring(after, after + 1)) ||
					(lower.substring(after, after + 1) == '.' &&
					after + 1 < lower.length() &&
					DOMAIN_PART.contains(lower.substring(after + 1, after + 2))));
				if (starts && ends) {
					return true;
				}
				at = lower.indexOf(email, at + 1);
			}
		}
		return false;
	}

	/** A search term with every character the search reads as an operator escaped. */
	private static String searchEscaped(String term) {
		String result = '';
		for (Integer i = 0; i < term.length(); i++) {
			String character = term.substring(i, i + 1);
			result += SEARCH_RESERVED.contains(character) ? '\\' + character : character;
		}
		return result;
	}
}
