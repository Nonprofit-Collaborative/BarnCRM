/**
 * The person half of the service delivery rules (`ProgramPersonRule`: never an organization or household account),
 * and the other service delivery rules for Service_Delivery__c, run by the Core trigger
 * dispatcher through the registry row `Service_Delivery_Rules`, which always runs: totals count
 * the Quantity and roster figures count by enrollment, so neither may be switched off.
 * Before a save, an absence's Quantity is set to 0, and a delivery with no enrollment
 * is linked to the person's enrollment in the service's program: the open one, or else the one
 * that started last.
 */
@NamespaceAccessible
public with sharing class ServiceDeliveryRulesHandler extends TriggerHandler {
	@NamespaceAccessible
	public ServiceDeliveryRulesHandler() {
		return;
	}

	public override String getName() {
		return 'ServiceDeliveryRulesHandler';
	}

	public override void beforeInsert() {
		ProgramPersonRule.refuseNonPersonAccounts(newRecords(), null);
		apply((List<Service_Delivery__c>) newRecords());
	}

	public override void beforeUpdate() {
		ProgramPersonRule.refuseNonPersonAccounts(newRecords(), oldRecordsById());
		apply((List<Service_Delivery__c>) newRecords());
	}

	@TestVisible
	private static void apply(List<Service_Delivery__c> deliveries) {
		List<Service_Delivery__c> unlinked = new List<Service_Delivery__c>();
		for (Service_Delivery__c delivery : deliveries) {
			if (ServiceDeliveryService.isAbsence(delivery.Attendance__c)) {
				delivery.Quantity__c = 0;
			}
			if (
				delivery.Enrollment__c == null &&
				delivery.Service__c != null &&
				(delivery.Contact__c != null ||
				delivery.Account__c != null)
			) {
				unlinked.add(delivery);
			}
		}
		if (!unlinked.isEmpty()) {
			ServiceDeliveryService.linkEnrollments(unlinked);
		}
	}
}
