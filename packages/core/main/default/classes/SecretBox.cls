/**
 * Seals the secrets BarnCRM keeps in text fields (an authenticator secret, a form's signing key)
 * so that an administrator, a report, an export or the API sees only ciphertext.
 *
 * AES-256 with a managed IV, under one key per org held in the protected custom setting
 * `BarnCRM_Secret_Key__c`, which only this class reads. A sealed value is `v1:` and base64; a
 * value without the prefix is a clear value stored before sealing, which `open` returns as it is
 * so a caller can re-seal it.
 *
 * The key is made by Core's install and, failing that, on the first seal. Two transactions making
 * it at once cannot both win: an org default is unique to the org, so the second insert is
 * refused and that transaction reads the first one's key, and no value is sealed with a key that
 * was not kept.
 */
@NamespaceAccessible
public with sharing class SecretBox {
	private static final String PREFIX = 'v1:';
	private static Blob orgKey;

	/** Thrown by `seal` when the org has no key and none could be made. */
	public class KeyException extends Exception {
	}

	/** The value sealed, or null for null. Makes the org's key if it has none. */
	@NamespaceAccessible
	public static String seal(String clear) {
		if (clear == null) {
			return null;
		}
		Blob sealed = Crypto.encryptWithManagedIV('AES256', key(true), Blob.valueOf(clear));
		return PREFIX + EncodingUtil.base64Encode(sealed);
	}

	/**
	 * The clear value: a sealed value opened, a value without the prefix as it is, and null when a
	 * sealed value cannot be opened (no key, or damaged).
	 */
	@NamespaceAccessible
	public static String open(String stored) {
		if (stored == null || !stored.startsWith(PREFIX)) {
			return stored;
		}
		try {
			Blob sealed = EncodingUtil.base64Decode(stored.substring(PREFIX.length()));
			return Crypto.decryptWithManagedIV('AES256', key(false), sealed).toString();
		} catch (Exception e) {
			// No key (a null key is refused), damaged, or sealed with another key.
			return null;
		}
	}

	/** Makes the org's key if it has none: Core's install step. */
	public static void ensureKey() {
		key(true);
	}

	private static Blob key(Boolean create) {
		if (orgKey == null) {
			String stored = BarnCRM_Secret_Key__c.getOrgDefaults().Key__c;
			if (String.isBlank(stored) && create) {
				stored = createKey();
			}
			orgKey = String.isBlank(stored) ? null : EncodingUtil.base64Decode(stored);
		}
		return orgKey;
	}

	@TestVisible
	private static void forgetKey() {
		orgKey = null;
	}

	private static String createKey() {
		Id org = UserInfo.getOrganizationId();
		BarnCRM_Secret_Key__c fresh = new BarnCRM_Secret_Key__c(
			SetupOwnerId = org,
			Key__c = EncodingUtil.base64Encode(Crypto.generateAesKey(256))
		);
		if (Database.insert(fresh, false, AccessLevel.SYSTEM_MODE).isSuccess()) {
			return fresh.Key__c;
		}
		List<BarnCRM_Secret_Key__c> rows = [
			SELECT Id, Key__c
			FROM BarnCRM_Secret_Key__c
			WHERE SetupOwnerId = :org
			WITH SYSTEM_MODE
			LIMIT 1
		];
		if (rows.isEmpty()) {
			throw new KeyException('No secret key could be made');
		}
		if (String.isBlank(rows[0].Key__c)) {
			rows[0].Key__c = fresh.Key__c;
			Database.update(rows[0], AccessLevel.SYSTEM_MODE);
		}
		return rows[0].Key__c;
	}
}
