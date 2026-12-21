import { LightningElement, api } from 'lwc';
import getState from '@salesforce/apex/ModuleManagerController.getState';
import saveShowNonprofitModules from '@salesforce/apex/ModuleManagerController.saveShowNonprofitModules';
import turnOff from '@salesforce/apex/ModuleManagerController.turnOff';
import turnOn from '@salesforce/apex/ModuleManagerController.turnOn';
import grantAdminAccess from '@salesforce/apex/ModuleManagerController.grantAdminAccess';
import uninstallReport from '@salesforce/apex/ModuleManagerController.uninstallReport';
import finishSetup from '@salesforce/apex/ModuleManagerController.finishSetup';
import FINISH_SETUP from '@salesforce/label/c.Core_ModuleSetup_FinishButton';

import BETA from '@salesforce/label/c.Core_ModuleManager_Beta';
import STATUS_ON from '@salesforce/label/c.Core_ModuleManager_StatusOn';
import STATUS_OFF from '@salesforce/label/c.Core_ModuleManager_StatusOff';
import STATUS_NOT_INSTALLED from '@salesforce/label/c.Core_Integrations_NotInstalled';
import LEARN_MORE from '@salesforce/label/c.Core_SetupAssistant_ModuleLearnMore';
import NEW_TAB from '@salesforce/label/c.Core_Kit_NewTab';
import INSTALL from '@salesforce/label/c.Core_SuiteChoice_ModuleInstallLink';
import TURN_OFF from '@salesforce/label/c.Core_ModuleManager_TurnOffButton';
import TURN_ON from '@salesforce/label/c.Core_ModuleManager_TurnOnButton';
import REPORT from '@salesforce/label/c.Core_ModuleManager_ReportButton';
import INSTALLED_PACKAGES from '@salesforce/label/c.Core_ModuleManager_InstalledPackagesLink';
import APP_MANAGER from '@salesforce/label/c.Core_ModuleManager_AppManagerLink';
import VERSIONS from '@salesforce/label/c.Core_ModuleManager_VersionsLink';
import CHECK_AGAIN from '@salesforce/label/c.Core_SuiteChoice_CheckAgain';
import OPEN_APP from '@salesforce/label/c.Core_ModuleManager_OpenApp';
import NONPROFIT_TITLE from '@salesforce/label/c.Core_ModuleManager_NonprofitTitle';
import SHOW_NONPROFIT from '@salesforce/label/c.Core_ModuleManager_ShowNonprofit';
import OTHER_ROLLUP_TOOLS from '@salesforce/label/c.Core_OtherRollupTools_Title';
import CANCEL from '@salesforce/label/c.Core_CmdtManager_CancelButton';
import BarnConfirmModal from 'c/barnConfirmModal';
import { setupPath } from 'c/setupLinks';
import { bodyMessage } from 'c/findCsv';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';
import { iconFor } from 'c/barnIcons';

const STATUS_TEXT = { On: STATUS_ON, Off: STATUS_OFF, NotInstalled: STATUS_NOT_INSTALLED };
const INSTALLED_PACKAGES_URL = setupPath('installedPackages');
const APP_MANAGER_URL = setupPath('appManager');
/** Where the published versions of every package are listed, for a module with no install link. */
const VERSIONS_URL =
  'https://github.com/Nonprofit-Collaborative/BarnCRM/blob/main/docs/versions.md';

// A module's logo is a content asset its own package ships, named on its catalog row (Logo), so
// it shows only once the module is installed. Without one, or before it loads, the avatar shows
// the icon of the tab the row names (Icon Tab), else the apps icon.
const DEFAULT_ICON = 'standard:apps';

function logoUrl(module) {
  return module.logo && module.status !== 'NotInstalled' ? `/file-asset/${module.logo}` : undefined;
}

function fallbackIcon(module) {
  return module.iconTab ? iconFor(module.iconTab, DEFAULT_ICON) : DEFAULT_ICON;
}

/**
 * The Module Manager, the BarnCRM Settings Modules section: every module this
 * org is offered by its "BarnCRM X" name, whether it is installed and on, a link to an installed
 * module's own app, and the one thing to do next with it. Installing and uninstalling are Salesforce's own
 * screens, opened from here; nothing is installed or removed by BarnCRM.
 *
 *
 * The modules only the Nonprofit Edition offers (`nonprofitOnly`, from the catalog's editions)
 * are listed last, in their own section with a Show Nonprofit Modules checkbox (also asked in
 * Getting Started). Clearing it stops the ones not installed being offered, and a line counts
 * the installed ones it hides so none disappears without a cue.
 */
export default class ModuleManager extends LightningElement {
  helpReady = isHelpLoaded('Core');

  state;
  showNonprofit = true;
  reports = {};
  errorMessage;
  installedPackagesUrl = INSTALLED_PACKAGES_URL;
  appManagerUrl = APP_MANAGER_URL;
  versionsUrl = VERSIONS_URL;

  labels = {
    beta: BETA,
    learnMore: LEARN_MORE,
    newTab: NEW_TAB,
    install: INSTALL,
    get noInstallLink() {
      return helpText('Core', 'Core_ModuleManager_NoInstallLink');
    },
    turnOff: TURN_OFF,
    turnOn: TURN_ON,
    report: REPORT,
    get reportIntro() {
      return helpText('Core', 'Core_ModuleManager_ReportIntro');
    },
    get reportEmpty() {
      return helpText('Core', 'Core_ModuleManager_ReportEmpty');
    },
    installedPackages: INSTALLED_PACKAGES,
    appManager: APP_MANAGER,
    versions: VERSIONS,
    get tabsNotice() {
      return helpText('Core', 'Core_ModuleManager_TabsNotice');
    },
    get tabsHow() {
      return helpText('Core', 'Core_ModuleManager_TabsHow');
    },
    checkAgain: CHECK_AGAIN,
    get readOnly() {
      return helpText('Core', 'Core_ModuleManager_ReadOnlyNotice');
    },
    openApp: OPEN_APP,
    nonprofitTitle: NONPROFIT_TITLE,
    showNonprofit: SHOW_NONPROFIT,
    finishSetup: FINISH_SETUP,
    get setupNotRun() {
      return helpText('Core', 'Core_ModuleSetup_NotRunNotice');
    },
    otherRollupTools: OTHER_ROLLUP_TOOLS
  };

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
    this.load();
  }

  load() {
    return this.run(getState, {});
  }

  /** The console calls this after a save, because this row stays mounted. */
  @api
  refresh() {
    return this.load();
  }

  get canEdit() {
    return Boolean(this.state && this.state.canEdit);
  }

  get isReadOnly() {
    return Boolean(this.state) && !this.state.canEdit;
  }

  /** DLRS or Rollup Helper, named while Rollup Builder is on or Giving is installed. */
  get otherRollupTools() {
    return (this.state && this.state.otherRollupTools) || [];
  }

  get hasOtherRollupTools() {
    return this.otherRollupTools.length > 0;
  }

  get rows() {
    const modules = (this.state && this.state.modules) || [];
    return modules.map((module) => {
      const report = this.reports[module.name];
      return {
        ...module,
        displayName: module.label || module.name,
        logoUrl: logoUrl(module),
        fallbackIcon: fallbackIcon(module),
        statusText: STATUS_TEXT[module.status] || module.status,
        badgeStatus: module.status === 'On' ? 'on' : 'off',
        isOn: module.canSwitch && module.status === 'On',
        isOff: module.canSwitch && module.status === 'Off',
        setupPending: module.status !== 'NotInstalled' && module.setupPending === true,
        showFinishSetup:
          module.status !== 'NotInstalled' &&
          module.setupPending === true &&
          Boolean(this.state && (this.state.canEdit || this.state.canFinishSetup)),
        showInstall: module.status === 'NotInstalled' && Boolean(module.installUrl),
        noInstallLink: module.status === 'NotInstalled' && !module.installUrl,
        installFirstText:
          module.status === 'NotInstalled' && module.installFirst
            ? helpText('Core', 'Core_ModuleManager_InstallFirst').replace(
                '{0}',
                module.installFirst
              )
            : null,
        staffTabsText:
          module.status !== 'NotInstalled' && module.staffTabs
            ? helpText('Core', 'Core_ModuleManager_StaffTabs').replace('{0}', module.staffTabs)
            : null,
        adminTabsText:
          module.status !== 'NotInstalled' && module.adminTabs
            ? helpText('Core', 'Core_ModuleManager_AdminTabs').replace('{0}', module.adminTabs)
            : null,
        showAppManager:
          module.status !== 'NotInstalled' && Boolean(module.staffTabs || module.adminTabs),
        hasReport: Boolean(report),
        reportEmpty: Boolean(report) && report.length === 0,
        report: (report || []).map((line) => ({
          ...line,
          countText: `${Number(line.count).toLocaleString()}${line.capped ? '+' : ''}`
        }))
      };
    });
  }

  /** True when an installed module names tabs to add, so the page says how to add them. */
  get hasTabsToAdd() {
    return this.rows.some((row) => row.staffTabsText || row.adminTabsText);
  }

  /**
   * The rows in two groups: the modules both editions offer, then the nonprofit-only ones in a
   * section of their own. The section shows while the list holds a nonprofit module, and
   * always while Show Nonprofit Modules is cleared, so its checkbox can be ticked again.
   */
  get groups() {
    const rows = this.rows;
    const groups = [
      {
        key: 'general',
        isNonprofit: false,
        showRows: true,
        rows: rows.filter((r) => !r.nonprofitOnly)
      }
    ];
    const nonprofit = rows.filter((r) => r.nonprofitOnly);
    if (nonprofit.length || !this.showNonprofit) {
      const hidden = this.showNonprofit
        ? 0
        : nonprofit.filter((r) => r.status !== 'NotInstalled').length;
      groups.push({
        key: 'nonprofit',
        isNonprofit: true,
        showRows: this.showNonprofit,
        rows: nonprofit,
        hiddenText: hidden
          ? helpText('Core', 'Core_ModuleManager_NonprofitHidden').replace('{0}', String(hidden))
          : null
      });
    }
    return groups;
  }

  async handleShowNonprofitChange(event) {
    const checked = event.target.checked;
    this.showNonprofit = checked;
    const saved = await this.run(saveShowNonprofitModules, { show: checked });
    if (!saved) {
      this.showNonprofit = !checked;
    }
  }

  handleCheckAgain() {
    this.reports = {};
    this.load();
  }

  /** Finish Setup (FS1): runs the module's install steps, for source copied in by hand. */
  handleFinishSetup(event) {
    this.run(finishSetup, { moduleName: event.target.dataset.name });
  }

  /** Turning a module off asks first: what stops, what stays, and the tabs. */
  async handleTurnOff(event) {
    const moduleName = event.target.dataset.name;
    const row = this.rows.find((candidate) => candidate.name === moduleName);
    const confirmed = await BarnConfirmModal.open({
      size: 'small',
      label: helpText(
        'Core',
        'Core_ModuleManager_TurnOffTitle',
        row ? row.displayName : moduleName
      ),
      message: helpText('Core', 'Core_ModuleManager_TurnOffMessage'),
      confirmLabel: TURN_OFF,
      cancelLabel: CANCEL
    });
    if (!confirmed) {
      return;
    }
    await this.run(turnOff, { moduleName });
  }

  // Turning on and giving the admin set are two calls: a permission set assignment cannot
  // share a transaction with the settings write.
  async handleTurnOn(event) {
    const moduleName = event.target.dataset.name;
    if (await this.run(turnOn, { moduleName })) {
      try {
        await grantAdminAccess({ moduleName });
      } catch (error) {
        this.errorMessage = bodyMessage(
          error,
          helpText('Core', 'Core_ModuleManager_LoadErrorMessage')
        );
      }
    }
  }

  async handleReport(event) {
    const moduleName = event.target.dataset.name;
    try {
      const lines = await uninstallReport({ moduleName });
      this.reports = { ...this.reports, [moduleName]: lines || [] };
      this.errorMessage = undefined;
    } catch (error) {
      this.errorMessage = bodyMessage(
        error,
        helpText('Core', 'Core_ModuleManager_LoadErrorMessage')
      );
    }
  }

  async run(action, parameters) {
    try {
      this.state = await action(parameters);
      // A blank value counts as on, which is how the setting ships.
      this.showNonprofit = this.state.showNonprofitModules !== false;
      this.errorMessage = undefined;
      return true;
    } catch (error) {
      this.errorMessage = bodyMessage(
        error,
        helpText('Core', 'Core_ModuleManager_LoadErrorMessage')
      );
      return false;
    }
  }
}
