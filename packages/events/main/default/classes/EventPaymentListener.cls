/**
 * Events' listener on the payment seam. BarnCRM Payments
 * builds it by the name stored on each payment Events started and calls it when the
 * payment's status or refunded amount changes; the work is `EventPayments.apply`.
 *
 * `@NamespaceAccessible`, public, with a public no-argument constructor, because another package
 * builds it by name. Its name is permanent once released.
 */
@NamespaceAccessible
public with sharing class EventPaymentListener implements Callable {
	@NamespaceAccessible
	public EventPaymentListener() {
		// Built by name by BarnCRM Payments, so it needs a public constructor.
	}

	/**
	 * `paymentsChanged` with every changed payment of a run (answers true) or `paymentChanged`
	 * with one: each is applied to its registration, then the paid and refunded ones are told to
	 * Fundraising together (`EventIncomeGifts`).
	 */
	public Object call(String action, Map<String, Object> args) {
		List<Map<String, Object>> told = new List<Map<String, Object>>();
		if (action == 'paymentsChanged' && args?.get('payments') instanceof List<Object>) {
			for (Object one : (List<Object>) args.get('payments')) {
				if (one instanceof Map<String, Object>) {
					told.add((Map<String, Object>) one);
				}
			}
		} else if (action == 'paymentChanged' && args != null) {
			told.add(args);
		} else {
			return null;
		}
		for (Map<String, Object> payment : told) {
			EventPayments.apply(payment);
		}
		EventIncomeGifts.record(told);
		return action == 'paymentsChanged' ? true : null;
	}
}
