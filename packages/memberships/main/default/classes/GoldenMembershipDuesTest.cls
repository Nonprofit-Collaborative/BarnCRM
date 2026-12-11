/**
 * Golden money scenario: membership dues, with every figure worked out by hand. The same
 * scenario is written out in docs/testing-guide/golden-money-scenarios.md.
 *
 * Three levels share one fund: Individual at 50, Family at 120 and Patron at 500. A gift to the
 * fund buys the highest level whose dues it meets, and the term records both what was paid and
 * the level's dues. Five people each give once.
 */
@IsTest(testFor='ApexClass:MembershipRenewals, ApexClass:MembershipService')
private class GoldenMembershipDuesTest {
	private static final String ADMIN = 'Memberships_Admin';
	private static final String FUND = 'a0F000000000001';
	private static final Date TODAY = Date.newInstance(2027, 3, 1);

	@TestSetup
	static void createTestUser() {
		TestUsers.adminWith(ADMIN);
	}

	private static Map<String, Membership_Level__c> levels() {
		Map<String, Membership_Level__c> byName = new Map<String, Membership_Level__c>{
			'Individual' => new Membership_Level__c(
				Name = 'Individual',
				Dues__c = 50,
				Term_Months__c = 12,
				Fund_Id__c = FUND
			),
			'Family' => new Membership_Level__c(Name = 'Family', Dues__c = 120, Term_Months__c = 12, Fund_Id__c = FUND),
			'Patron' => new Membership_Level__c(Name = 'Patron', Dues__c = 500, Term_Months__c = 12, Fund_Id__c = FUND)
		};
		insert as user byName.values();
		return byName;
	}

	private static List<Contact> people(List<String> lastNames) {
		List<Contact> people = new List<Contact>();
		for (String lastName : lastNames) {
			people.add(TestDataFactory.person(new Contact(LastName = lastName)));
		}
		insert as user people;
		return people;
	}

	private static MembershipRenewals.GiftRow gift(Integer n, Id contactId, Decimal amount) {
		MembershipRenewals.GiftRow row = new MembershipRenewals.GiftRow();
		row.giftId = FakeIds.of(Membership_Level__c.SObjectType, n);
		row.contactId = contactId;
		row.amount = amount;
		row.fundId = FUND + 'AAA';
		row.giftDate = TODAY.addDays(-3);
		return row;
	}

	@IsTest
	static void eachGiftBuysTheHighestLevelItsAmountMeets() {
		System.runAs(TestUsers.adminWith(ADMIN)) {
			MembershipService.todayOverride = TODAY;
			levels();
			List<Contact> givers = people(
				new List<String>{ 'Zzgold Amaya', 'Zzgold Brooks', 'Zzgold Chen', 'Zzgold Diaz', 'Zzgold Evans' }
			);
			MembershipRenewals.giftsOverride = new List<MembershipRenewals.GiftRow>{
				gift(1, givers[0].Id, 75),
				gift(2, givers[1].Id, 120),
				gift(3, givers[2].Id, 499.99),
				gift(4, givers[3].Id, 500),
				gift(5, givers[4].Id, 49.99)
			};

			Test.startTest();
			Integer paid = MembershipRenewals.renewFromGifts();
			Test.stopTest();

			// Five gifts, but 49.99 is under the lowest dues of 50: 5 - 1 = 4 memberships.
			Assert.areEqual(4, paid, 'Four people joined.');
			Map<Id, Membership_Term__c> termByPerson = new Map<Id, Membership_Term__c>();
			Decimal amountPaid = 0;
			Decimal dues = 0;
			for (Membership_Term__c term : [
				SELECT Contact__c, Level__r.Name, Amount_Paid__c, Dues__c
				FROM Membership_Term__c
				WITH USER_MODE
			]) {
				termByPerson.put(term.Contact__c, term);
				amountPaid += term.Amount_Paid__c;
				dues += term.Dues__c;
			}
			Assert.areEqual(4, termByPerson.size(), 'One term for each of the four.');
			// 75: at least 50 and under 120, so Individual.
			Assert.areEqual('Individual', termByPerson.get(givers[0].Id).Level__r.Name, '75 buys Individual.');
			// 120: exactly the Family dues, which it meets, so Family.
			Assert.areEqual('Family', termByPerson.get(givers[1].Id).Level__r.Name, '120 buys Family.');
			// 499.99: one cent short of 500, so still Family.
			Assert.areEqual('Family', termByPerson.get(givers[2].Id).Level__r.Name, '499.99 buys Family.');
			// 500: exactly the Patron dues, so Patron.
			Assert.areEqual('Patron', termByPerson.get(givers[3].Id).Level__r.Name, '500 buys Patron.');
			// 49.99: under 50, so no membership.
			Assert.isFalse(termByPerson.containsKey(givers[4].Id), '49.99 buys nothing.');

			// Paid: 75 + 120 + 499.99 + 500 = 1,194.99.
			Assert.areEqual(1194.99, amountPaid, 'What the four paid.');
			// Dues: 50 (Individual) + 120 (Family) + 120 (Family) + 500 (Patron) = 790.
			Assert.areEqual(790, dues, 'The dues of the levels they bought.');
			// Paid above dues: 1,194.99 - 790 = 404.99 (25 + 0 + 379.99 + 0).
			Assert.areEqual(404.99, amountPaid - dues, 'Paid above the dues.');
		}
	}
}
