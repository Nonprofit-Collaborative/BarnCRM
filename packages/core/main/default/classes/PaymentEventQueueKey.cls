/**
 * Sets each payment event's Queue Key from its Status: Received while it
 * waits to be processed, else empty, however the status was changed, so the processor reads
 * waiting events through an index holding only them. Run before insert and before update by the
 * Core trigger dispatcher through the registry row `Payment_Event_Queue_Key`, which always runs.
 */
@NamespaceAccessible
public with sharing class PaymentEventQueueKey extends TriggerHandler {
	@NamespaceAccessible
	public PaymentEventQueueKey() {
		return;
	}

	public override void beforeInsert() {
		beforeUpdate();
	}

	public override void beforeUpdate() {
		for (Payment_Event__c event : (List<Payment_Event__c>) newRecords()) {
			event.Queue_Key__c = event.Status__c == PaymentEventProcessor.RECEIVED
				? PaymentEventProcessor.RECEIVED
				: null;
		}
	}
}
