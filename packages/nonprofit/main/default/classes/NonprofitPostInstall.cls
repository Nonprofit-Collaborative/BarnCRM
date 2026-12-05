/**
 * What BarnCRM Nonprofit does at install and at every upgrade: each of its areas' own install
 * steps, in catalog order (Fundraising, Volunteers, Programs, Logic Models, Grants, Scholarships
 * and Outbound Grants).
 *
 * Each area keeps its own post-install class, which Finish Setup still finds by the area's
 * catalog key (`ModuleSetups`) and which adds that key to Core's setup marker. One area failing
 * is written to the Error Log and never stops the others or the install.
 */
public with sharing class NonprofitPostInstall implements InstallHandler {
	private static final String LOG_CONTEXT = 'NonprofitPostInstall.onInstall';

	/**
	 * Called by the platform after the package is installed or upgraded.
	 *
	 * @param install what the platform knows about this install, handed to each area as is
	 */
	public void onInstall(InstallContext install) {
		run(new GivingPostInstall(), install);
		run(new VolunteersPostInstall(), install);
		run(new ProgramsPostInstall(), install);
		run(new LogicModelsPostInstall(), install);
		run(new FundersPostInstall(), install);
		run(new ScholarshipsPostInstall(), install);
	}

	/** One area's install steps; a failure is logged so the next area still runs. */
	private static void run(InstallHandler area, InstallContext install) {
		try {
			area.onInstall(install);
		} catch (Exception e) {
			ErrorLogger.log(e, LOG_CONTEXT);
		}
	}
}
