/**
 * Queues the records of a full rollup recalculation chunk the platform stopped.
 *
 * Not routed through `TriggerDispatcher`, like `ErrorLogEventTrigger`: `RollupRecalcErrorHandler`
 * explains why.
 */
trigger RollupRecalcErrorTrigger on BatchApexErrorEvent(after insert) {
	RollupRecalcErrorHandler.handle(Trigger.new);
}
