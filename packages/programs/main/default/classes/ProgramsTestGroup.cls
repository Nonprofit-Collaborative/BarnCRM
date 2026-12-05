/**
 * A Participant Privacy group of the test's own, as the install makes it: All Internal Users in
 * it, the Shared default. The org's group is real data that a test never writes, and a package
 * build org has none, so a test that depends on the group calls `create` first.
 */
@IsTest
public class ProgramsTestGroup {
	/** Creates the group, points `ProgramsSharing` at it for this test, and returns its Id. */
	public static Id create() {
		Group own = new Group(
			Name = ProgramsSharing.GROUP_LABEL,
			DeveloperName = 'Barn_Test_Participants_' + Math.abs(Crypto.getRandomInteger()),
			Type = 'Regular'
		);
		// A group is a setup object, so it is written in a context of its own (no mixed DML).
		System.runAs(TestUsers.setupRunner()) {
			insert as system own;
			Id everyone = [SELECT Id FROM Group WHERE Type = 'Organization' WITH SYSTEM_MODE LIMIT 1].Id;
			insert as system new GroupMember(GroupId = own.Id, UserOrGroupId = everyone);
		}
		ProgramsSharing.groupName = own.DeveloperName;
		return own.Id;
	}
}
