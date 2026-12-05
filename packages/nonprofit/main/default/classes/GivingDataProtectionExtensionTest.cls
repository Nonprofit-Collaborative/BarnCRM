/**
 * Giving's receipts are refused by a one-object load through Core's extension seam, thank-yous
 * and pledge reminders by Core as message log rows, and its everyday records are not.
 */
// runs-as: deploying user (pure logic: resolves the extension seam and reads describe, no DML or SOQL)
@IsTest(testFor='ApexClass:GivingDataProtectionExtension')
private class GivingDataProtectionExtensionTest {
	@IsTest
	static void receiptsAndTheMessageLogAreProtected() {
		Set<Schema.SObjectType> objects = new GivingDataProtectionExtension().protectedObjects();
		Assert.isTrue(objects.contains(Receipt__c.SObjectType), 'Receipts.');
		Assert.isTrue(objects.contains(Receipt_Number_Sequence__c.SObjectType), 'Receipt number sequences.');
		Assert.isNotNull(
			DataProtectedFields.objectRefusal(Merge_Journal__c.SObjectType),
			'Their runs are Run Log rows, which Core protects.'
		);
		Assert.isNotNull(
			DataProtectedFields.objectRefusal(Message_Log__c.SObjectType),
			'Thank-yous and reminders are message log rows, which Core protects.'
		);
	}

	@IsTest
	static void coreFindsItAndRefusesThoseObjects() {
		Assert.isTrue(
			DataProtectionExtensions.protectedObjects().contains(Receipt__c.SObjectType),
			'Core resolves Giving by name.'
		);
		Assert.isNotNull(DataProtectedFields.objectRefusal(Receipt__c.SObjectType), 'A receipt is never loaded.');
		Assert.isNull(DataProtectedFields.objectRefusal(Fund__c.SObjectType), 'A fund is an everyday record.');
	}
}
