/**
 * Golden money scenario: the deductible amount a receipt states when the donor received something
 * of value, and the total a year end statement states, with every figure worked out by hand. The
 * same scenario is written out in docs/testing-guide/golden-money-scenarios.md.
 *
 * The deductible amount is the payment less the value of what the donor received, and never
 * less than zero. A gift of goods is described on a receipt and never valued, so it adds nothing
 * to a statement's total.
 */
@IsTest(testFor='ApexClass:ReceiptContentBuilder')
private class GoldenReceiptAmountsTest {
	private static Gift__c cash(Decimal amount) {
		return ReceiptTestDataFactory.plainCashGift(null, amount, Date.newInstance(2027, 3, 1));
	}

	private static Gift__c withBenefit(Decimal amount, Decimal benefitValue, String description) {
		return ReceiptTestDataFactory.quidProQuoGift(
			null,
			amount,
			benefitValue,
			description,
			Date.newInstance(2027, 3, 1)
		);
	}

	private static String taxSentence(Gift__c gift) {
		List<String> sentences = ReceiptContentBuilder.taxSentencesFor(gift);
		return sentences[sentences.size() - 1];
	}

	@IsTest
	static void theDeductibleAmountIsThePaymentLessTheBenefit() {
		// runs-as: deploying user (pure logic: renders sentences from unsaved gifts, no DML or SOQL)
		String dinner = taxSentence(withBenefit(350, 85, 'a dinner'));
		// Benefit: the dinner, valued at 85.
		Assert.isTrue(dinner.contains('is $85.00.'), 'The value of the dinner: ' + dinner);
		// Deductible: 350 paid - 85 benefit = 265.
		Assert.isTrue(dinner.endsWith('which is $265.00.'), 'The deductible amount: ' + dinner);

		String ticket = taxSentence(withBenefit(825, 245, 'four gala tickets'));
		// Deductible: 825 paid - 245 for the four tickets = 580 (the event ticket scenario).
		Assert.isTrue(ticket.endsWith('which is $580.00.'), 'The deductible amount: ' + ticket);

		String grouped = taxSentence(withBenefit(1500, 250.5, 'a weekend retreat'));
		// Deductible: 1,500 paid - 250.50 benefit = 1,249.50, written with its thousands comma.
		Assert.isTrue(grouped.endsWith('which is $1,249.50.'), 'The deductible amount: ' + grouped);
	}

	@IsTest
	static void aBenefitWorthMoreThanThePaymentLeavesNothingDeductible() {
		// runs-as: deploying user (pure logic: renders sentences from unsaved gifts, no DML or SOQL)
		String sentence = taxSentence(withBenefit(50, 60, 'a concert ticket'));
		// 50 paid - 60 benefit = -10, which is below zero, so the deductible amount is 0.
		Assert.isTrue(sentence.endsWith('which is $0.00.'), 'Nothing is deductible: ' + sentence);
	}

	@IsTest
	static void aStatementTotalsTheMoneyAndLeavesGoodsOut() {
		// runs-as: deploying user (pure logic: totals unsaved gifts, no DML or SOQL)
		List<Gift__c> year = new List<Gift__c>{
			cash(100),
			withBenefit(350, 85, 'a dinner'),
			ReceiptTestDataFactory.inKindGift(null, 'two laptops', 900, Date.newInstance(2027, 6, 1))
		};
		// 100 cash + 350 for the dinner + 0 for the laptops = 450. The statement states what was
		// paid, 350, not the 265 deductible: the receipt for that gift says what is deductible.
		// The laptops' 900 fair market value is never stated.
		Assert.areEqual(450, ReceiptContentBuilder.cashTotalOf(year), 'The statement total.');
	}
}
