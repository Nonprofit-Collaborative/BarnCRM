import { createElement } from 'lwc';
import ModuleManager from 'c/moduleManager';
import BarnConfirmModal from 'c/barnConfirmModal';
import getState from '@salesforce/apex/ModuleManagerController.getState';
import turnOff from '@salesforce/apex/ModuleManagerController.turnOff';
import turnOn from '@salesforce/apex/ModuleManagerController.turnOn';
import grantAdminAccess from '@salesforce/apex/ModuleManagerController.grantAdminAccess';
import uninstallReport from '@salesforce/apex/ModuleManagerController.uninstallReport';
import saveShowNonprofitModules from '@salesforce/apex/ModuleManagerController.saveShowNonprofitModules';
import finishSetup from '@salesforce/apex/ModuleManagerController.finishSetup';
import { setHelpTextForTest } from 'c/barnHelpText';

setHelpTextForTest({
  Core_ModuleManager_NonprofitHidden: 'Installed nonprofit modules hidden: {0}',
  Core_ModuleManager_StaffTabs: 'Add to the app: {0}',
  Core_ModuleManager_AdminTabs: 'Add to BarnCRM Admin Console: {0}'
});

jest.mock('@salesforce/apex/ModuleManagerController.finishSetup', () => ({ default: jest.fn() }), {
  virtual: true
});

jest.mock('@salesforce/apex/ModuleManagerController.getState', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/ModuleManagerController.saveShowNonprofitModules',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
// The hidden-count line carries a placeholder, so this label needs its text to assert the count.
jest.mock('@salesforce/apex/ModuleManagerController.turnOff', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/ModuleManagerController.turnOn', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/ModuleManagerController.grantAdminAccess',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/ModuleManagerController.uninstallReport',
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const INSTALLER = '/packaging/installPackage.apexp?p0=04t000000000001AAA';

function state(givingStatus = 'On', canEdit = true) {
  return {
    canEdit,
    modules: [
      { name: 'Core', status: 'On', canSwitch: false, docsUrl: 'https://example.invalid/core' },
      {
        name: 'Giving',
        label: 'BarnCRM Giving',
        appUrl: givingStatus === 'NotInstalled' ? undefined : '/lightning/app/Fundraising',
        status: givingStatus,
        canSwitch: givingStatus !== 'NotInstalled',
        docsUrl: 'https://example.invalid/giving'
      },
      {
        name: 'Volunteers',
        status: 'NotInstalled',
        canSwitch: false,
        docsUrl: 'https://example.invalid/volunteers',
        installUrl: INSTALLER
      },
      {
        name: 'Programs',
        status: 'NotInstalled',
        canSwitch: false,
        docsUrl: 'https://example.invalid/programs'
      }
    ]
  };
}

// The same list with the catalog's nonprofit-only modules flagged: Giving installed, Volunteers
// and Programs not.
function nonprofitState(show = true, canEdit = true) {
  const base = state('On', canEdit);
  return {
    ...base,
    showNonprofitModules: show,
    modules: base.modules.map((module) => ({
      ...module,
      nonprofitOnly: module.name !== 'Core'
    }))
  };
}

function settle() {
  // eslint-disable-next-line @lwc/lwc/no-async-operation
  return new Promise((resolve) => setTimeout(resolve, 0));
}

async function build() {
  const element = createElement('c-module-manager', { is: ModuleManager });
  document.body.appendChild(element);
  await settle();
  return element;
}

function row(element, name) {
  return element.shadowRoot.querySelector(`li[data-module="${name}"]`);
}

function status(element, name) {
  return row(element, name).querySelector('[data-id="status"]').label;
}

describe('c-module-manager', () => {
  beforeEach(() => {
    BarnConfirmModal.open.mockResolvedValue(true);
    getState.mockResolvedValue(state());
    turnOff.mockResolvedValue(state('Off'));
    turnOn.mockResolvedValue(state('On'));
    grantAdminAccess.mockResolvedValue(true);
    uninstallReport.mockResolvedValue([
      { objectLabel: 'Gifts', count: 1204, capped: false },
      { objectLabel: 'Receipts', count: 50000, capped: true }
    ]);
  });

  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('says nothing about other rollup tools when the org has none', async () => {
    const element = await build();

    expect(element.shadowRoot.querySelector('[data-id="other-rollup-tools"]')).toBeNull();
  });

  it('names DLRS as a separate rollup tool when the page is told it is here', async () => {
    getState.mockResolvedValue({ ...state(), otherRollupTools: ['This org also runs DLRS.'] });
    const element = await build();

    const notice = element.shadowRoot.querySelector('[data-id="other-rollup-tools"]');
    expect(notice.title).toContain('Core_OtherRollupTools_Title');
    expect(notice.textContent).toContain('This org also runs DLRS.');
  });

  it('says what each module is doing', async () => {
    const element = await build();

    expect(status(element, 'Core')).toContain('Core_ModuleManager_StatusOn');
    expect(status(element, 'Volunteers')).toContain('Core_Integrations_NotInstalled');
    expect(row(element, 'Core').querySelector('[data-id="turn-off"]')).toBeNull();
  });

  it('names a module by its BarnCRM label and links an installed one to its app', async () => {
    const element = await build();

    const giving = row(element, 'Giving');
    expect(giving.querySelector('[data-id="name"]').textContent).toBe('BarnCRM Giving');
    expect(giving.querySelector('[data-id="open-app"]').getAttribute('href')).toBe(
      '/lightning/app/Fundraising'
    );
    expect(row(element, 'Core').querySelector('[data-id="name"]').textContent).toBe('Core');
    expect(row(element, 'Volunteers').querySelector('[data-id="open-app"]')).toBeNull();
  });

  it('shows a Beta badge beside a module the catalog marks as beta, never beside Core', async () => {
    const base = state('On');
    getState.mockResolvedValue({
      ...base,
      modules: base.modules.map((module) => ({ ...module, beta: module.name !== 'Core' }))
    });
    const element = await build();

    const badge = row(element, 'Giving').querySelector('[data-id="beta"]');
    expect(badge).not.toBeNull();
    expect(badge.label).toBe('c.Core_ModuleManager_Beta');
    expect(row(element, 'Core').querySelector('[data-id="beta"]')).toBeNull();
  });

  it('shows no Beta badge once the catalog row stops marking the module', async () => {
    const element = await build();

    expect(row(element, 'Giving').querySelector('[data-id="beta"]')).toBeNull();
  });

  it('shows an installed module logo, and its tab icon or the apps icon without one', async () => {
    const logos = {
      Giving: 'BarnCRM_Patch_Fundraising_Logo',
      Volunteers: 'BarnCRM_Patch_Volunteers_Logo'
    };
    const base = state('On');
    getState.mockResolvedValue({
      ...base,
      modules: base.modules.map((module) => ({ ...module, logo: logos[module.name] }))
    });
    const element = await build();

    const logoOf = (name) => row(element, name).querySelector('[data-id="module-logo"]');
    expect(logoOf('Giving').src).toBe('/file-asset/BarnCRM_Patch_Fundraising_Logo');
    expect(logoOf('Volunteers').src).toBeUndefined();
    expect(logoOf('Core').fallbackIconName).toBe('standard:apps');
  });

  it('shows no app link for a module that is not installed', async () => {
    getState.mockResolvedValue(state('NotInstalled'));
    const element = await build();

    expect(row(element, 'Giving').querySelector('[data-id="open-app"]')).toBeNull();
  });

  it('links a published module to its installer in a new tab, and says when none is', async () => {
    const element = await build();

    const install = row(element, 'Volunteers').querySelector('[data-id="install"]');
    expect(install.getAttribute('href')).toBe(INSTALLER);
    expect(install.target).toBe('_blank');
    expect(row(element, 'Programs').querySelector('[data-id="no-install-link"]')).not.toBeNull();
  });

  it('points a module with no install link to the Versions page', async () => {
    const element = await build();

    const link = row(element, 'Programs').querySelector('[data-id="versions-link"]');
    expect(link.getAttribute('href')).toBe(
      'https://github.com/Nonprofit-Collaborative/BarnCRM/blob/main/docs/versions.md'
    );
    expect(link.target).toBe('_blank');
    expect(row(element, 'Volunteers').querySelector('[data-id="versions-link"]')).toBeNull();
  });

  it('says which modules to install first for one that needs them', async () => {
    const needing = state('NotInstalled');
    needing.modules[1].installFirst = 'BarnCRM Rollup Builder';
    getState.mockResolvedValue(needing);
    const element = await build();

    expect(row(element, 'Giving').querySelector('[data-id="install-first"]')).not.toBeNull();
    expect(row(element, 'Volunteers').querySelector('[data-id="install-first"]')).toBeNull();
  });

  it('turns a module off through Apex', async () => {
    const element = await build();

    row(element, 'Giving').querySelector('[data-id="turn-off"]').click();
    await settle();

    expect(turnOff).toHaveBeenCalledWith({ moduleName: 'Giving' });
    expect(status(element, 'Giving')).toContain('Core_ModuleManager_StatusOff');
    expect(row(element, 'Giving').querySelector('[data-id="turn-on"]')).not.toBeNull();
  });

  it('asks before turning a module off, and leaves it on when Maria cancels', async () => {
    BarnConfirmModal.open.mockResolvedValue(false);
    const element = await build();

    row(element, 'Giving').querySelector('[data-id="turn-off"]').click();
    await settle();

    expect(BarnConfirmModal.open).toHaveBeenCalledWith(
      expect.objectContaining({
        message: 'c.Core_ModuleManager_TurnOffMessage',
        confirmLabel: 'c.Core_ModuleManager_TurnOffButton'
      })
    );
    expect(BarnConfirmModal.open.mock.calls[0][0].label).toContain(
      'Core_ModuleManager_TurnOffTitle'
    );
    expect(turnOff).not.toHaveBeenCalled();
  });

  it('turns a module on, then gives its admin access in a second call', async () => {
    getState.mockResolvedValue(state('Off'));
    const element = await build();

    row(element, 'Giving').querySelector('[data-id="turn-on"]').click();
    await settle();

    expect(turnOn).toHaveBeenCalledWith({ moduleName: 'Giving' });
    expect(grantAdminAccess).toHaveBeenCalledWith({ moduleName: 'Giving' });
    expect(status(element, 'Giving')).toContain('Core_ModuleManager_StatusOn');
  });

  it('says so when the module is on but its access could not be given', async () => {
    getState.mockResolvedValue(state('Off'));
    grantAdminAccess.mockRejectedValue({ body: { message: 'Access could not be given.' } });
    const element = await build();

    row(element, 'Giving').querySelector('[data-id="turn-on"]').click();
    await settle();

    expect(element.shadowRoot.querySelector('[data-id="error"]').message).toContain(
      'Access could not be given.'
    );
  });

  it('shows what an uninstall would delete before linking to Salesforce', async () => {
    const element = await build();

    row(element, 'Giving').querySelector('[data-id="report"]').click();
    await settle();

    expect(uninstallReport).toHaveBeenCalledWith({ moduleName: 'Giving' });
    const panel = row(element, 'Giving').querySelector('[data-id="report-panel"]');
    expect(panel.textContent).toContain('Gifts: 1,204');
    expect(panel.textContent).toContain('Receipts: 50,000+');
    expect(panel.querySelector('[data-id="installed-packages"]').getAttribute('href')).toBe(
      '/lightning/setup/ImportedPackage/home'
    );
  });

  it('checks again for what is installed', async () => {
    const element = await build();

    element.shadowRoot.querySelector('[data-id="check-again"]').click();
    await settle();

    expect(getState).toHaveBeenCalledTimes(2);
  });

  it('lets David read the list without any action', async () => {
    getState.mockResolvedValue(state('On', false));
    const element = await build();

    expect(element.shadowRoot.querySelector('[data-id="read-only"]')).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="turn-off"]')).toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="install"]')).toBeNull();
  });

  describe('nonprofit modules section', () => {
    function names(group) {
      return Array.from(group.querySelectorAll('li[data-module]')).map((li) => li.dataset.module);
    }

    it('lists the other modules first and the nonprofit ones in a section at the bottom', async () => {
      getState.mockResolvedValue(nonprofitState());
      const element = await build();

      const groups = Array.from(element.shadowRoot.querySelectorAll('[data-group]'));
      expect(groups.map((group) => group.dataset.group)).toEqual(['general', 'nonprofit']);
      expect(names(groups[0])).toEqual(['Core']);
      expect(names(groups[1])).toEqual(['Giving', 'Volunteers', 'Programs']);
      expect(groups[1].querySelector('[data-id="nonprofit-title"]').textContent).toContain(
        'Core_ModuleManager_NonprofitTitle'
      );
    });

    it('has Show Nonprofit Modules checked by default', async () => {
      getState.mockResolvedValue(nonprofitState());
      const element = await build();

      const box = element.shadowRoot.querySelector('[data-id="show-nonprofit"]');
      expect(box.label).toContain('Core_ModuleManager_ShowNonprofit');
      expect(box.checked).toBe(true);
      expect(element.shadowRoot.querySelector('[data-id="nonprofit-hidden"]')).toBeNull();
    });

    it('treats a missing saved value as checked', async () => {
      const missing = nonprofitState();
      delete missing.showNonprofitModules;
      getState.mockResolvedValue(missing);
      const element = await build();

      expect(element.shadowRoot.querySelector('[data-id="show-nonprofit"]').checked).toBe(true);
      expect(row(element, 'Giving')).not.toBeNull();
    });

    it('saves the choice through Apex and hides the nonprofit modules when cleared', async () => {
      getState.mockResolvedValue(nonprofitState());
      saveShowNonprofitModules.mockResolvedValue(nonprofitState(false));
      const element = await build();

      const box = element.shadowRoot.querySelector('[data-id="show-nonprofit"]');
      box.checked = false;
      box.dispatchEvent(new CustomEvent('change'));
      await settle();

      expect(saveShowNonprofitModules).toHaveBeenCalledWith({ show: false });
      expect(row(element, 'Core')).not.toBeNull();
      expect(row(element, 'Giving')).toBeNull();
      expect(row(element, 'Volunteers')).toBeNull();
      // The checkbox stays so the choice can be undone.
      expect(element.shadowRoot.querySelector('[data-id="show-nonprofit"]').checked).toBe(false);
    });

    it('says how many installed nonprofit modules are hidden', async () => {
      getState.mockResolvedValue(nonprofitState(false));
      const element = await build();

      // Giving is installed; Volunteers and Programs are not.
      expect(
        element.shadowRoot.querySelector('[data-id="nonprofit-hidden"]').textContent
      ).toContain('Installed nonprofit modules hidden: 1');
    });

    it('gives no hidden cue when none of the hidden modules is installed', async () => {
      const none = nonprofitState(false);
      none.modules[1].status = 'NotInstalled';
      getState.mockResolvedValue(none);
      const element = await build();

      expect(element.shadowRoot.querySelector('[data-id="nonprofit-hidden"]')).toBeNull();
      expect(element.shadowRoot.querySelector('[data-id="show-nonprofit"]')).not.toBeNull();
    });

    it('shows the rows again when ticked', async () => {
      getState.mockResolvedValue(nonprofitState(false));
      saveShowNonprofitModules.mockResolvedValue(nonprofitState(true));
      const element = await build();

      const box = element.shadowRoot.querySelector('[data-id="show-nonprofit"]');
      box.checked = true;
      box.dispatchEvent(new CustomEvent('change'));
      await settle();

      expect(saveShowNonprofitModules).toHaveBeenCalledWith({ show: true });
      expect(row(element, 'Giving')).not.toBeNull();
    });

    it('puts the checkbox back and shows the error when the save fails', async () => {
      getState.mockResolvedValue(nonprofitState());
      saveShowNonprofitModules.mockRejectedValue({ body: { message: 'Not allowed.' } });
      const element = await build();

      const box = element.shadowRoot.querySelector('[data-id="show-nonprofit"]');
      box.checked = false;
      box.dispatchEvent(new CustomEvent('change'));
      await settle();

      expect(element.shadowRoot.querySelector('[data-id="error"]').message).toContain(
        'Not allowed.'
      );
      expect(element.shadowRoot.querySelector('[data-id="show-nonprofit"]').checked).toBe(true);
      expect(row(element, 'Giving')).not.toBeNull();
    });

    it('disables the checkbox for someone who can only read', async () => {
      getState.mockResolvedValue(nonprofitState(true, false));
      const element = await build();

      expect(element.shadowRoot.querySelector('[data-id="show-nonprofit"]').disabled).toBe(true);
    });

    it('shows no section when no module is nonprofit-only', async () => {
      const element = await build();

      expect(element.shadowRoot.querySelector('[data-id="show-nonprofit"]')).toBeNull();
      expect(element.shadowRoot.querySelector('[data-group="nonprofit"]')).toBeNull();
    });
  });

  it('shows a message Maria can act on when a switch fails', async () => {
    turnOff.mockRejectedValue({ body: { message: 'The module could not be switched.' } });
    const element = await build();

    row(element, 'Giving').querySelector('[data-id="turn-off"]').click();
    await settle();

    expect(element.shadowRoot.querySelector('[data-id="error"]').message).toContain(
      'The module could not be switched.'
    );
  });

  describe('Finish Setup (FS1)', () => {
    function setupNotRun(canEdit = true) {
      const base = state('On', canEdit);
      return {
        ...base,
        modules: base.modules.map((module) => ({
          ...module,
          setupPending: module.name === 'Giving'
        }))
      };
    }

    it('flags a module whose setup never ran and offers Finish Setup', async () => {
      getState.mockResolvedValue(setupNotRun());
      const element = await build();

      const giving = row(element, 'Giving');
      expect(giving.querySelector('[data-id="setup-not-run"]').message).toContain(
        'Core_ModuleSetup_NotRunNotice'
      );
      const button = giving.querySelector('[data-id="finish-setup"]');
      expect(button.label).toBe('c.Core_ModuleSetup_FinishButton');
      expect(row(element, 'Core').querySelector('[data-id="setup-not-run"]')).toBeNull();
      expect(row(element, 'Core').querySelector('[data-id="finish-setup"]')).toBeNull();
    });

    it('runs the setup steps through Apex and clears the notice', async () => {
      getState.mockResolvedValue(setupNotRun());
      finishSetup.mockResolvedValue(state('On'));
      const element = await build();

      row(element, 'Giving').querySelector('[data-id="finish-setup"]').click();
      await settle();

      expect(finishSetup).toHaveBeenCalledWith({ moduleName: 'Giving' });
      expect(row(element, 'Giving').querySelector('[data-id="setup-not-run"]')).toBeNull();
      expect(row(element, 'Giving').querySelector('[data-id="finish-setup"]')).toBeNull();
    });

    it('shows the notice without the button to someone who cannot change settings', async () => {
      getState.mockResolvedValue(setupNotRun(false));
      const element = await build();

      expect(row(element, 'Giving').querySelector('[data-id="setup-not-run"]')).not.toBeNull();
      expect(row(element, 'Giving').querySelector('[data-id="finish-setup"]')).toBeNull();
    });

    it('offers Finish Setup alone while nobody may manage settings yet (bootstrap)', async () => {
      getState.mockResolvedValue({ ...setupNotRun(false), canFinishSetup: true });
      const element = await build();

      expect(row(element, 'Giving').querySelector('[data-id="finish-setup"]')).not.toBeNull();
      expect(row(element, 'Giving').querySelector('[data-id="turn-off"]')).toBeNull();
    });

    it('shows the message when Finish Setup fails', async () => {
      getState.mockResolvedValue(setupNotRun());
      finishSetup.mockRejectedValue({ body: { message: 'The module could not be set up.' } });
      const element = await build();

      row(element, 'Giving').querySelector('[data-id="finish-setup"]').click();
      await settle();

      expect(element.shadowRoot.querySelector('[data-id="error"]').message).toContain(
        'The module could not be set up.'
      );
    });
  });

  it('lists the tabs an installed module adds, and how to add them', async () => {
    const withTabs = state();
    withTabs.modules = withTabs.modules.map((module) => {
      const hasTabs = module.name === 'Giving' || module.name === 'Volunteers';
      return hasTabs
        ? { ...module, staffTabs: 'Gifts, Commitments', adminTabs: 'Donor Levels' }
        : module;
    });
    getState.mockResolvedValue(withTabs);
    const element = await build();

    expect(row(element, 'Giving').querySelector('[data-id="staff-tabs"]').textContent).toContain(
      'Add to the app: Gifts, Commitments'
    );
    expect(row(element, 'Giving').querySelector('[data-id="admin-tabs"]').textContent).toContain(
      'Add to BarnCRM Admin Console: Donor Levels'
    );
    expect(row(element, 'Volunteers').querySelector('[data-id="staff-tabs"]')).toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="tabs-how"]')).not.toBeNull();
    const appManager = row(element, 'Giving').querySelector('[data-id="app-manager"]');
    expect(appManager.getAttribute('href')).toBe('/lightning/setup/NavigationMenus/home');
    expect(appManager.target).toBe('_blank');
    expect(row(element, 'Volunteers').querySelector('[data-id="app-manager"]')).toBeNull();
  });

  it('says nothing about tabs when no installed module names any', async () => {
    const element = await build();

    expect(element.shadowRoot.querySelector('[data-id="tabs-how"]')).toBeNull();
  });
});
