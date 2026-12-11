/**
 * The seam Rollup Builder uses to keep totals current when Core saves, merges or loads
 * records, in the shape of `HealthCheckExtension`.
 *
 * Core's saves, merges and loads look the engine up by name (`RollupEngineExtensions`) and,
 * where none can be built, skip the step: totals are never worth failing a save. The second and
 * third seams (Turn on, settings saved) are methods here.
 */
public interface RollupEngineExtension {
	/**
	 * Recalculates the totals on the survivors of a merge, read off the deleted records the
	 * `after delete` trigger has (their `MasterRecordId` names the survivor).
	 */
	void afterMerge(String targetObject, List<SObject> mergedRecords);

	/** Recalculates the totals on these merge survivors of the named object. */
	void forSurvivors(String targetObject, Set<Id> survivorIds);

	/** Starts the queued recalculation for anything still pending, as a background job ends. */
	void startQueuedRecalculation();

	/** Starts the processor when entries wait, as automation resumes after a pause. */
	void processPending();

	/** When the totals were last calculated across every active definition, or null. */
	Datetime lastCalculated();

	/** True when the totals have not completed inside the freshness window. */
	Boolean isStale();

	/**
	 * Every field a rollup writes, by the object it writes on, as the definitions name them
	 * (active or not). Never null.
	 */
	Map<String, Set<String>> targetFieldsByObject();

	/**
	 * Called by the Module Manager after a module is turned on again. The engine
	 * acts only for its own module: it puts every total right (the totals waiting in its queue,
	 * and a full recalculation, since saves made while it was off were not recorded).
	 */
	void afterModuleTurnedOn(String moduleName);

	/**
	 * Called by the settings service after a save changed settings, with the settings object's
	 * API name and the API names of the fields that changed, both without a namespace prefix.
	 * The engine acts only for its own settings.
	 */
	void afterSettingsSaved(String settingsObject, Set<String> changedKeys);
}
