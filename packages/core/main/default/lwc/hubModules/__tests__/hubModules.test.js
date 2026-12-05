import { createElement } from 'lwc';
import HubModules from 'c/hubModules';
import getState from '@salesforce/apex/ModuleManagerController.getState';

jest.mock('@salesforce/apex/ModuleManagerController.getState', () => ({ default: jest.fn() }), {
  virtual: true
});

// A namespaced org answers with qualified names; the component writes none of its own.
jest.mock(
  '@salesforce/apex/SettingsController.getSettingsLink',
  () => ({
    default: jest.fn(() =>
      Promise.resolve({ tabApiName: 'ns__BarnCRM_Settings', sectionKey: 'ns__section' })
    )
  }),
  { virtual: true }
);

const mockNavigate = jest.fn();
jest.mock(
  'lightning/navigation',
  () => {
    const Navigate = Symbol('Navigate');
    const NavigationMixin = (Base) =>
      class extends Base {
        [Navigate](...args) {
          mockNavigate(...args);
        }
      };
    NavigationMixin.Navigate = Navigate;
    return { NavigationMixin, CurrentPageReference: null, __esModule: true };
  },
  { virtual: true }
);

async function build() {
  const element = createElement('c-hub-modules', { is: HubModules });
  document.body.appendChild(element);
  // eslint-disable-next-line @lwc/lwc/no-async-operation
  await new Promise((resolve) => setTimeout(resolve, 0));
  return element;
}

function byId(element, id) {
  return element.shadowRoot.querySelector(`[data-id="${id}"]`);
}

function all(element, id) {
  return Array.from(element.shadowRoot.querySelectorAll(`[data-id="${id}"]`));
}

describe('c-hub-modules', () => {
  afterEach(() => {
    jest.clearAllMocks();
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it('lists Core alone when no module is installed', async () => {
    getState.mockResolvedValue({
      canEdit: true,
      modules: [
        { name: 'Core', status: 'On', canSwitch: false },
        { name: 'Giving', status: 'NotInstalled', canSwitch: false }
      ]
    });
    const element = await build();

    expect(all(element, 'module-name').map((n) => n.textContent)).toEqual(['Core']);
  });

  it('lists each installed module with its on or off state, and skips the rest', async () => {
    getState.mockResolvedValue({
      canEdit: true,
      modules: [
        { name: 'Core', status: 'On', canSwitch: false },
        { name: 'Giving', status: 'Off', canSwitch: true },
        { name: 'Programs', status: 'On', canSwitch: true },
        { name: 'Volunteers', status: 'NotInstalled', canSwitch: false }
      ]
    });
    const element = await build();

    expect(all(element, 'module-name').map((n) => n.textContent)).toEqual([
      'Core',
      'Giving',
      'Programs'
    ]);
    expect(all(element, 'module-status').map((n) => n.label)).toEqual([
      'c.Core_Feature_On',
      'c.Core_Feature_Off',
      'c.Core_Feature_On'
    ]);
    // On is success, Off is neutral: one status vocabulary (vis-core-1).
    expect(all(element, 'module-status').map((n) => n.status)).toEqual(['on', 'off', 'on']);
  });

  it('says the list could not load rather than showing an empty list', async () => {
    getState.mockRejectedValue(new Error('nope'));
    const element = await build();

    expect(byId(element, 'load-error')).not.toBeNull();
    expect(all(element, 'module-row')).toHaveLength(0);
  });

  it('shows a Beta badge beside a beta module only', async () => {
    getState.mockResolvedValue({
      canEdit: true,
      modules: [
        { name: 'Core', status: 'On', canSwitch: false },
        { name: 'Giving', status: 'On', canSwitch: true, beta: true }
      ]
    });
    const element = await build();

    const badges = all(element, 'beta');
    expect(badges).toHaveLength(1);
    expect(badges[0].label).toBe('c.Core_ModuleManager_Beta');
    expect(all(element, 'module-row')[0].querySelector('[data-id="beta"]')).toBeNull();
  });

  it('names a module by its BarnCRM label when it has one', async () => {
    getState.mockResolvedValue({
      canEdit: true,
      modules: [
        { name: 'Core', status: 'On', canSwitch: false },
        { name: 'Giving', label: 'BarnCRM Giving', status: 'On', canSwitch: true }
      ]
    });
    const element = await build();

    expect(all(element, 'module-name').map((n) => n.textContent)).toEqual([
      'Core',
      'BarnCRM Giving'
    ]);
  });

  it('links a module that has its own app to that app', async () => {
    getState.mockResolvedValue({
      canEdit: true,
      modules: [
        { name: 'Core', status: 'On', canSwitch: false },
        {
          name: 'Giving',
          status: 'On',
          canSwitch: true,
          appUrl: '/lightning/app/06m000000000001',
          logo: 'BarnCRM_Patch_Fundraising_Logo'
        },
        { name: 'Rollups', status: 'On', canSwitch: true }
      ]
    });
    const element = await build();

    const links = all(element, 'open-app');
    expect(links).toHaveLength(1);
    expect(links[0].getAttribute('href')).toBe('/lightning/app/06m000000000001');
    expect(links[0].textContent).toContain('c.Core_ModuleManager_OpenApp');
    const logos = all(element, 'module-logo');
    expect(logos[1].src).toBe('/file-asset/BarnCRM_Patch_Fundraising_Logo');
    expect(logos[2].src).toBeUndefined();
    expect(logos[2].fallbackIconName).toBe('standard:apps');
  });

  it('shows Portal Builder with its logo, and its tab icon behind it', async () => {
    getState.mockResolvedValue({
      canEdit: true,
      modules: [
        {
          name: 'Portal',
          status: 'On',
          canSwitch: true,
          logo: 'BarnCRM_Patch_Portal_Logo',
          iconTab: 'Portal__c'
        }
      ]
    });
    const element = await build();

    const logos = all(element, 'module-logo');
    expect(logos[0].src).toBe('/file-asset/BarnCRM_Patch_Portal_Logo');
    expect(logos[0].fallbackIconName).toBe('custom:custom47');
  });

  it('shows the logo each module catalog row names', async () => {
    const logoOf = {
      Memberships: 'BarnCRM_Patch_Memberships_Logo',
      Scholarships: 'BarnCRM_Patch_Scholarships_Logo',
      Connector: 'BarnCRM_Connector_Patch_Logo',
      Projects: 'BarnCRM_Patch_Projects_Logo'
    };
    getState.mockResolvedValue({
      canEdit: true,
      modules: Object.keys(logoOf).map((name) => ({
        name,
        status: 'On',
        canSwitch: true,
        logo: logoOf[name]
      }))
    });
    const element = await build();

    const sources = all(element, 'module-logo').map((logo) => logo.src);
    expect(sources).toEqual(Object.values(logoOf).map((asset) => `/file-asset/${asset}`));
  });

  it('opens the Modules section of BarnCRM Settings by page reference', async () => {
    getState.mockResolvedValue({ canEdit: true, modules: [] });
    const element = await build();

    byId(element, 'open-manager').click();
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    await new Promise((resolve) => setTimeout(resolve, 0));
    expect(mockNavigate).toHaveBeenCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'ns__BarnCRM_Settings' },
      state: { ns__section: 'Modules' }
    });
  });
});
