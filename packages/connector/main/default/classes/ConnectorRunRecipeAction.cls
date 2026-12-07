/**
 * The Flow action Run a BarnCRM Integration Builder Recipe (design Section
 * 3.2, "Manually or from a Flow"). Queues one run of an Active recipe for each request, with the
 * record Ids and optional JSON the flow gives, and returns at once: the run itself executes as
 * the recipe's identity through the start event, never as the person whose flow asked,
 * so the flow needs no access to the recipe and the recipe gains none from the flow.
 *
 * Who may ask is checked here, since a flow or agent action checks no Apex class access: a recipe
 * that runs as System is queued only for a person who holds Manage BarnCRM Integration Builder,
 * and for any other identity the record Ids the person running the flow cannot read are left
 * out, so the flow cannot point the recipe at records its user may not see.
 */
global with sharing class ConnectorRunRecipeAction {
	/** The most record Ids one UserRecordAccess query may name. */
	private static final Integer ACCESS_CHUNK = 200;

	/** One run to queue. */
	global class Request {
		@InvocableVariable(
			label='Recipe Name'
			description='The name of an Active BarnCRM Integration Builder recipe, as shown on Integration Builder.'
			required=true
		)
		global String recipeName;

		@InvocableVariable(
			label='Record Id'
			description='Optional. A record the recipe works on; its steps read it as trigger.recordId.'
		)
		global Id recordId;

		@InvocableVariable(
			label='Record Ids'
			description='Optional. Several records; the steps read them as trigger.recordIds.'
		)
		global List<Id> recordIds;

		@InvocableVariable(
			label='Data (JSON)'
			description='Optional. A JSON object or list the steps read as trigger.data.'
		)
		global String dataJson;
	}

	/** What happened to the request in the same position. */
	global class Result {
		@InvocableVariable(label='Queued' description='True when a run was queued.')
		global Boolean queued;

		@InvocableVariable(label='Run Id' description='The queued run, shown in Run History.')
		global Id runId;

		@InvocableVariable(
			label='Message'
			description='Why no run was queued, or how many records were left out, in plain words.'
		)
		global String message;
	}

	@InvocableMethod(
		label='Run a BarnCRM Integration Builder Recipe'
		description='Queues a run of an Active BarnCRM Integration Builder recipe with the records or data you give. The recipe runs moments later as its own identity, never as the person running the flow; see Run History on Integration Builder. A recipe that runs as System needs the Manage BarnCRM Integration Builder permission, and records the person running the flow cannot see are left out.'
		category='BarnCRM'
	)
	global static List<Result> run(List<Request> requests) {
		List<Result> results = new List<Result>();
		List<Request> accepted = new List<Request>();
		List<Integration_Builder_Recipe__c> acceptedRecipes = new List<Integration_Builder_Recipe__c>();
		List<Map<String, Object>> acceptedData = new List<Map<String, Object>>();
		List<Result> acceptedResults = new List<Result>();
		Map<String, Integration_Builder_Recipe__c> recipes = new Map<String, Integration_Builder_Recipe__c>();
		Boolean canManage = FeatureManagement.checkPermission(ConnectorConnections.MANAGE_PERMISSION);
		Set<Id> toCheck = new Set<Id>();
		for (Request request : requests == null ? new List<Request>() : requests) {
			Result result = new Result();
			result.queued = false;
			results.add(result);
			String name = request.recipeName == null ? '' : request.recipeName.trim();
			if (!recipes.containsKey(name.toLowerCase())) {
				recipes.put(name.toLowerCase(), String.isBlank(name) ? null : ConnectorRunStore.activeByName(name));
			}
			Integration_Builder_Recipe__c recipe = recipes.get(name.toLowerCase());
			if (recipe == null || recipe.Trigger_Kind__c != ConnectorRecipes.MANUAL) {
				result.message = BarnHelp.text('Connector', 'Connector_Flow_NoRecipe', new List<Object>{ name });
				continue;
			}
			Boolean asSystem = recipe.Run_As__c == ConnectorRecipes.RUN_AS_SYSTEM;
			if (asSystem && !canManage) {
				result.message = BarnHelp.text(
					'Connector',
					'Connector_Flow_SystemNeedsManage',
					new List<Object>{ name }
				);
				continue;
			}
			Map<String, Object> data = new Map<String, Object>();
			if (String.isNotBlank(request.dataJson)) {
				try {
					data.put('data', JSON.deserializeUntyped(request.dataJson));
				} catch (Exception unreadable) {
					result.message = BarnHelp.text('Connector', 'Connector_Run_ErrorInput');
					continue;
				}
			}
			if (!asSystem) {
				toCheck.addAll(idsOf(request));
			}
			accepted.add(request);
			acceptedRecipes.add(recipe);
			acceptedData.add(data);
			acceptedResults.add(result);
		}
		Set<Id> readable = readableOf(toCheck);
		List<Integration_Builder_Run__c> runs = new List<Integration_Builder_Run__c>();
		List<Result> queuedResults = new List<Result>();
		for (Integer i = 0; i < accepted.size(); i++) {
			Integration_Builder_Recipe__c recipe = acceptedRecipes[i];
			Result result = acceptedResults[i];
			Boolean asSystem = recipe.Run_As__c == ConnectorRecipes.RUN_AS_SYSTEM;
			Id recordId = accepted[i].recordId;
			List<Id> recordIds = accepted[i].recordIds == null ? new List<Id>() : accepted[i].recordIds;
			Integer left = 0;
			if (!asSystem) {
				if (recordId != null && !readable.contains(recordId)) {
					recordId = null;
					left++;
				}
				List<Id> kept = new List<Id>();
				for (Id given : recordIds) {
					if (given == null) {
						continue;
					}
					if (readable.contains(given)) {
						kept.add(given);
					} else {
						left++;
					}
				}
				recordIds = kept;
			}
			Map<String, Object> input = new Map<String, Object>{ 'recordId' => recordId, 'recordIds' => recordIds };
			input.putAll(acceptedData[i]);
			String inputJson = JSON.serialize(input);
			if (inputJson.length() > ConnectorRunStore.MAX_TEXT) {
				// Only this request is refused; the others are queued.
				result.message = BarnHelp.text('Connector', 'Connector_Run_ErrorTooLarge');
				continue;
			}
			if (left > 0) {
				result.message = BarnHelp.text('Connector', 'Connector_Flow_RecordsLeftOut', new List<Object>{ left });
			}
			runs.add(
				new Integration_Builder_Run__c(
					Recipe__c = recipe.Id,
					Started_By__c = 'Flow',
					Ran_As__c = recipe.Run_As__c,
					Recipe_Version__c = recipe.Version__c,
					Input_JSON__c = inputJson
				)
			);
			queuedResults.add(result);
		}
		if (!runs.isEmpty()) {
			ConnectorRunStore.queue(runs);
			for (Integer i = 0; i < runs.size(); i++) {
				queuedResults[i].queued = true;
				queuedResults[i].runId = runs[i].Id;
			}
		}
		return results;
	}

	/** The record Ids a request names. */
	private static Set<Id> idsOf(Request request) {
		Set<Id> ids = new Set<Id>();
		if (request.recordId != null) {
			ids.add(request.recordId);
		}
		if (request.recordIds != null) {
			ids.addAll(request.recordIds);
		}
		ids.remove(null);
		return ids;
	}

	/**
	 * Of the records given, the ones the running user can read, from the platform's own record
	 * access view: one query for each 200 Ids. A set the platform cannot answer for is treated as
	 * unreadable, and logged.
	 */
	private static Set<Id> readableOf(Set<Id> recordIds) {
		Set<Id> readable = new Set<Id>();
		Id userId = UserInfo.getUserId();
		List<Id> pending = new List<Id>(recordIds);
		for (Integer start = 0; start < pending.size(); start += ACCESS_CHUNK) {
			List<Id> chunk = new List<Id>();
			for (Integer i = start; i < Math.min(start + ACCESS_CHUNK, pending.size()); i++) {
				chunk.add(pending[i]);
			}
			try {
				for (UserRecordAccess access : [
					SELECT RecordId
					FROM UserRecordAccess
					WHERE UserId = :userId AND RecordId IN :chunk AND HasReadAccess = TRUE
					WITH USER_MODE
					LIMIT 200
				]) {
					readable.add(access.RecordId);
				}
			} catch (Exception unanswered) {
				ErrorLogger.log(unanswered, 'ConnectorRunRecipeAction.readableOf');
			}
		}
		return readable;
	}
}
