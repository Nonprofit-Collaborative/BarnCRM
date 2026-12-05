/**
 * The class Core finds by name (in the module catalog's `Extensions__c`) to learn which
 * of Giving's objects no import may write, a one-object load included. Giving names them so Core stays neutral.
 *
 * Receipts and their number sequences are an audit trail, and the
 * acknowledgment ledger records what was sent. They change only through Giving's own
 * pages and jobs. Their runs are Run Log rows, which Core protects as its own bookkeeping.
 *
 * `@NamespaceAccessible`, public and with a public no-argument constructor, because Core
 * resolves it with `Type.forName`.
 */
@NamespaceAccessible
public with sharing class GivingDataProtectionExtension implements DataProtectionExtension {
	@NamespaceAccessible
	public GivingDataProtectionExtension() {
		return;
	}

	public Set<Schema.SObjectType> protectedObjects() {
		return new Set<Schema.SObjectType>{
			Receipt__c.SObjectType,
			Receipt_Number_Sequence__c.SObjectType,
			Acknowledgment__c.SObjectType
		};
	}
}
