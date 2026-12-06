/**
 * Dana installs BarnCRM Integration Builder and can open Integration Builder straight away: she holds BarnCRM
 * Connector Admin, it is never given twice, and no connection or key is created for her.
 */
@IsTest(testFor='ApexClass:ConnectorPostInstall')
private class ConnectorPostInstallTest {
	private static Integer adminSetsHeldBy(Id userId) {
		return [
			SELECT COUNT()
			FROM PermissionSetAssignment
			WHERE AssigneeId = :userId AND PermissionSet.Name = :ConnectorConnections.ADMIN_SET
			WITH SYSTEM_MODE
		];
	}

	@IsTest
	static void theInstallerGetsTheAdminSetOnceAndNothingElseIsCreated() {
		System.runAs(TestUsers.admin()) {
			Id installer = TestDataFactory.createUser('Installer', new List<String>()).Id;
			// An org already holding a connection has the set; setup must neither create nor change it.
			PermissionSet before = ConnectorConnections.accessSet();

			Test.startTest();
			Test.testInstall(new ConnectorPostInstall(), null);
			new ConnectorPostInstall().runSetup(installer);
			Test.stopTest();

			Assert.areEqual(1, adminSetsHeldBy(installer), 'The installer holds BarnCRM Integration Builder Admin');
			PermissionSet after = ConnectorConnections.accessSet();
			Assert.areEqual(before?.Id, after?.Id, 'Setup creates no Connections set');
			Assert.areEqual(
				0,
				[
					SELECT COUNT()
					FROM PermissionSetAssignment
					WHERE AssigneeId = :installer AND PermissionSet.Name = :ConnectorConnections.ACCESS_SET
					WITH SYSTEM_MODE
				],
				'The installer is not given it'
			);
		}
	}
}
