/**
 * The amounts on a merged receipt agree with the gift records they come from. Each test installs
 * the shipped letters into the document template store, issues the document through the same
 * path a person or the year end run uses, and compares the figures in the merged document and on
 * the receipt record with figures read back from the gift records.
 */
@IsTest(testFor='ApexClass:ReceiptContentBuilder, ApexClass:ReceiptService, ApexClass:ReceiptTemplateService')
private class ReceiptMergedAmountsTest {
	private static final Integer YEAR = 2026;

	static {
		ReceiptTestDataFactory.useReceiptSettings();
	}

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith('Fundraising_Admin');
	}

	/** Receipting with the shipped letters, not a test letter, so the merge under test is the real one. */
	private static ReceiptTestDataFactory.RecordingRenderer useShippedLetters() {
		GivingTestDataFactory.ensureDefaultFund();
		ReceiptService.issuePermission = true;
		ReceiptTemplateService.managePermission = true;
		ReceiptTemplateService.installDefaultsDuringInstall(null);
		ReceiptTestDataFactory.RecordingRenderer renderer = new ReceiptTestDataFactory.RecordingRenderer();
		ReceiptRendererFactory.overrideRenderer = renderer;
		return renderer;
	}

	private static List<Gift__c> sourceGifts(Set<Id> giftIds) {
		return [
			SELECT
				Id,
				Amount__c,
				Gift_Date__c,
				Type__c,
				Status__c,
				In_Kind_Description__c,
				Fair_Market_Value__c,
				Benefit_Description__c,
				Benefit_Value__c,
				Intangible_Religious_Benefits__c
			FROM Gift__c
			WHERE Id IN :giftIds
			WITH SYSTEM_MODE
			ORDER BY Gift_Date__c
		];
	}

	private static Decimal totalOnReceipt(Id receiptId) {
		return [SELECT Total_Amount__c FROM Receipt__c WHERE Id = :receiptId WITH SYSTEM_MODE].Total_Amount__c;
	}

	@IsTest
	static void aSingleGiftReceiptStatesTheGiftsAmount() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			System.runAs(ReceiptTestDataFactory.issuer()) {
				ReceiptTestDataFactory.RecordingRenderer renderer = useShippedLetters();
				Contact donor = GivingTestDataFactory.insertHouseholdContact('The Okafor Family', 'Ada', 'Okafor');
				Gift__c gift = ReceiptTestDataFactory.plainCashGift(donor.Id, 1234.5, Date.newInstance(YEAR, 3, 9));
				insert gift;

				Test.startTest();
				Receipt__c receipt = ReceiptService.issueForGift(gift.Id);
				Test.stopTest();

				Gift__c source = sourceGifts(new Set<Id>{ gift.Id })[0];
				String html = renderer.lastHtml();
				Assert.isTrue(
					html.contains('Thank you for your gift of ' + ReceiptContentBuilder.money(source.Amount__c) + ','),
					'The shipped letter states the amount on the gift record: ' + html
				);
				Assert.areEqual(
					source.Amount__c,
					totalOnReceipt(receipt.Id),
					'The receipt record states the same amount.'
				);
				Assert.isTrue(
					html.contains(ReceiptContentBuilder.SENTENCE_NO_GOODS.escapeHtml4()),
					'Nothing in return.'
				);
			}
		}
	}

	@IsTest
	static void aGiftWithABenefitStatesTheBenefitAndTheDeductibleAmount() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			System.runAs(ReceiptTestDataFactory.issuer()) {
				ReceiptTestDataFactory.RecordingRenderer renderer = useShippedLetters();
				Contact donor = GivingTestDataFactory.insertHouseholdContact('The Novak Family', 'Eva', 'Novak');
				Gift__c gift = ReceiptTestDataFactory.quidProQuoGift(
					donor.Id,
					300,
					80,
					'A dinner for two',
					Date.newInstance(YEAR, 6, 20)
				);
				insert gift;

				Test.startTest();
				Receipt__c receipt = ReceiptService.issueForGift(gift.Id);
				Test.stopTest();

				Gift__c source = sourceGifts(new Set<Id>{ gift.Id })[0];
				Decimal deductible = source.Amount__c - source.Benefit_Value__c;
				String expected = String.format(
					BarnHelp.text('Giving', 'Giving_Receipt_QuidProQuo'),
					new List<String>{
						source.Benefit_Description__c,
						ReceiptContentBuilder.money(source.Benefit_Value__c),
						ReceiptContentBuilder.money(deductible)
					}
				);
				String html = renderer.lastHtml();
				Assert.areEqual(220, deductible, 'The payment less the benefit.');
				Assert.isTrue(html.contains(expected.escapeHtml4()), 'Benefit and deductible amount: ' + html);
				Assert.isTrue(
					html.contains('Thank you for your gift of ' + ReceiptContentBuilder.money(source.Amount__c) + ','),
					'The letter states the whole payment.'
				);
				Assert.areEqual(source.Amount__c, totalOnReceipt(receipt.Id), 'The receipt record states the payment.');
			}
		}
	}

	@IsTest
	static void aYearEndStatementTotalsTheGiftsOfTheYear() {
		System.runAs(TestUsers.adminWith('Fundraising_Admin')) {
			System.runAs(ReceiptTestDataFactory.issuer()) {
				ReceiptTestDataFactory.RecordingRenderer renderer = useShippedLetters();
				Contact donor = GivingTestDataFactory.insertHouseholdContact('The Haddad Family', 'Omar', 'Haddad');
				List<Gift__c> gifts = new List<Gift__c>{
					ReceiptTestDataFactory.plainCashGift(donor.Id, 100, Date.newInstance(YEAR, 1, 15)),
					ReceiptTestDataFactory.plainCashGift(donor.Id, 250.5, Date.newInstance(YEAR, 5, 2)),
					ReceiptTestDataFactory.plainCashGift(donor.Id, 1200, Date.newInstance(YEAR, 11, 30))
				};
				insert gifts;
				Account household = [SELECT Id, Name FROM Account WHERE Id = :donor.AccountId WITH SYSTEM_MODE];
				List<Gift__c> source = sourceGifts(new Map<Id, Gift__c>(gifts).keySet());

				Test.startTest();
				Receipt__c receipt = ReceiptService.issueStatement(
					household,
					source,
					YEAR,
					'HFH-S-2026-000001',
					null,
					ReceiptTemplateService.activeBodyFor(ReceiptNumberSequence.TYPE_STATEMENT),
					renderer
				);
				Test.stopTest();

				Decimal expected = 0;
				for (Gift__c gift : source) {
					expected += gift.Amount__c;
				}
				String html = renderer.lastHtml();
				Assert.areEqual(1550.5, expected, 'Three gifts in the year.');
				Assert.isTrue(
					html.contains('total ' + ReceiptContentBuilder.money(expected) + '.'),
					'The shipped statement states the total of the gift records: ' + html
				);
				for (Gift__c gift : source) {
					Assert.isTrue(
						html.contains(ReceiptContentBuilder.money(gift.Amount__c)),
						'Every gift is a line with its own amount.'
					);
				}
				Assert.areEqual(expected, totalOnReceipt(receipt.Id), 'The receipt record states the same total.');
			}
		}
	}
}
