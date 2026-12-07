/**
 * Starts the Integration User lane of BarnCRM Integration Builder. Its running
 * user is the chosen integration user, set through the `PlatformEventSubscriberConfig` BarnCRM
 * writes when an admin chooses one; the runner and heartbeat it starts keep that identity.
 * Running as anyone else (the config was never written, or not yet applied), it does nothing and
 * the runs wait, which Org Checkup reports.
 *
 * Not routed through `TriggerDispatcher`: there is no record to act on.
 */
trigger ConnectorStartUserTrigger on Integration_Builder_Start_User__e(after insert) {
	ConnectorClock.onStart(ConnectorClock.LANE_USER);
}
