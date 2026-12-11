/**
 * Shares every payment with the Payments Viewers group, after `PaymentsSharing.repair` makes the
 * group again. Its own top-level class: the platform refuses a batch declared as an inner
 * class here.
 */
public without sharing class PaymentsShareAllBatch implements Database.Batchable<SObject> {
	public Database.QueryLocator start(Database.BatchableContext context) {
		return Database.getQueryLocator([SELECT Id FROM Payment__c WITH SYSTEM_MODE]);
	}

	public void execute(Database.BatchableContext context, List<Payment__c> payments) {
		PaymentsSharing.share(payments);
	}

	public void finish(Database.BatchableContext context) {
		return;
	}
}
