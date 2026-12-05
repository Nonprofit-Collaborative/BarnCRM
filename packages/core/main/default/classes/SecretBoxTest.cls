/**
 * A sealed secret is ciphertext with the prefix and opens to the clear value; the org's key is
 * made once and reused; a clear value stored before sealing reads as it is; and a value whose
 * key is gone reads as null rather than failing.
 */
@IsTest(testFor='ApexClass:SecretBox')
private class SecretBoxTest {
	private static final String CLEAR = 'JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP';

	@TestSetup
	static void createTestUser() {
		TestUsers.admin();
	}

	private static Integer keys() {
		return [SELECT COUNT() FROM BarnCRM_Secret_Key__c WITH SYSTEM_MODE];
	}

	@IsTest
	static void aSealedValueIsCiphertextThatOpens() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			String sealed = SecretBox.seal(CLEAR);
			String again = SecretBox.seal(CLEAR);
			Test.stopTest();

			Assert.isTrue(sealed.startsWith('v1:'), 'Marked as sealed');
			Assert.isFalse(sealed.contains(CLEAR), 'The clear value is not stored');
			Assert.areNotEqual(sealed, again, 'A fresh IV each time');
			Assert.areEqual(CLEAR, SecretBox.open(sealed), 'Opens to the clear value');
			Assert.isNull(SecretBox.seal(null), 'Nothing to seal');
			Assert.isNull(SecretBox.open(null), 'Nothing to open');
		}
	}

	@IsTest
	static void theKeyIsMadeOnceAndReused() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			SecretBox.ensureKey();
			String sealed = SecretBox.seal(CLEAR);
			SecretBox.forgetKey();
			SecretBox.ensureKey();
			String opened = SecretBox.open(sealed);
			Test.stopTest();

			Assert.areEqual(1, keys(), 'One key');
			Assert.areEqual(CLEAR, opened, 'The stored key is read back, not replaced');
		}
	}

	@IsTest
	static void aBlankKeyRowIsFilledNotDuplicated() {
		System.runAs(TestUsers.admin()) {
			insert as system new BarnCRM_Secret_Key__c(SetupOwnerId = UserInfo.getOrganizationId());

			Test.startTest();
			String sealed = SecretBox.seal(CLEAR);
			SecretBox.forgetKey();
			String opened = SecretBox.open(sealed);
			Test.stopTest();

			Assert.areEqual(1, keys(), 'The existing row took the key');
			Assert.areEqual(CLEAR, opened, 'And keeps it');
		}
	}

	@IsTest
	static void aClearValueReadsAsItIs() {
		System.runAs(TestUsers.admin()) {
			Test.startTest();
			String opened = SecretBox.open(CLEAR);
			Test.stopTest();

			Assert.areEqual(CLEAR, opened, 'A value stored before sealing still reads');
			Assert.areEqual(0, keys(), 'Reading makes no key');
		}
	}

	@IsTest
	static void aValueWhoseKeyIsGoneReadsAsNull() {
		System.runAs(TestUsers.admin()) {
			String sealed = SecretBox.seal(CLEAR);
			delete as system [SELECT Id FROM BarnCRM_Secret_Key__c WITH SYSTEM_MODE];
			SecretBox.forgetKey();

			Test.startTest();
			String withoutKey = SecretBox.open(sealed);
			SecretBox.ensureKey();
			String withOtherKey = SecretBox.open(sealed);
			String damaged = SecretBox.open('v1:not-base64-ciphertext');
			Test.stopTest();

			Assert.isNull(withoutKey, 'No key: unreadable, not an error');
			Assert.areNotEqual(CLEAR, withOtherKey, 'Another key does not open it');
			Assert.isNull(damaged, 'Damaged: unreadable');
		}
	}
}
