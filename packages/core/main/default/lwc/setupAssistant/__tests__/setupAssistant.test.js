import { createElement } from 'lwc';
import SetupAssistant from 'c/setupAssistant';
import BarnConfirmModal from 'c/barnConfirmModal';
import getState from '@salesforce/apex/SetupAssistantController.getState';
import completeStep from '@salesforce/apex/SetupAssistantController.completeStep';
import skipStep from '@salesforce/apex/SetupAssistantController.skipStep';
import { registerRefreshHandler } from 'lightning/refresh';
import startBarnCRM from '@salesforce/apex/SetupAssistantController.startBarnCRM';
import checkSettingsSave from '@salesforce/apex/SetupAssistantController.checkSettingsSave';
import saveStepValues from '@salesforce/apex/SetupAssistantController.saveStepValues';
import assignAccess from '@salesforce/apex/SetupAssistantController.assignAccess';
import resetSetup from '@salesforce/apex/SetupAssistantController.reset';

jest.mock('@salesforce/apex/SetupAssistantController.getState', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/SetupAssistantController.completeStep',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock('@salesforce/apex/SetupAssistantController.skipStep', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/SetupAssistantController.reset', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/SetupAssistantController.startBarnCRM',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/SetupAssistantController.checkSettingsSave',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock('@salesforce/apex/SettingsController.getSaveOutcome', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock(
  '@salesforce/apex/SetupAssistantController.saveStepValues',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/SetupAssistantController.assignAccess',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/AccessController.getMissingStandardAccess',
  () => ({ default: jest.fn(() => Promise.resolve({ success: true, missingStandardAccess: [] })) }),
  { virtual: true }
);
jest.mock(
  '@salesforce/label/c.Core_SetupAssistant_ElapsedLabel',
  () => ({ default: 'Time taken: {0} minutes' }),
  { virtual: true }
);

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

// The open step's name: the one step whose toggle is expanded.
const OPEN_STEP = '[data-id="step-toggle"][aria-expanded="true"]';

const STEP_DEFINITIONS = [
  ['start', 'Turn On BarnCRM', 'Action'],
  ['households', 'Households', 'Setting'],
  ['moduledefaults', 'Choose a default contact', 'Setting'],
  ['access', 'Access', 'Action'],
  ['identity', 'Organization', 'Setting'],
  ['data', 'Bring In Data', 'Action']
];

const EVERY_STEP = STEP_DEFINITIONS.map(([key]) => key);

// The fields each step declares, as Apex sends them: Core's own and those a module adds.
const STEP_FIELDS = {
  moduledefaults: [
    {
      fieldType: 'Record',
      key: 'Default_Contact__c',
      label: 'Default contact',
      objectApiName: 'Contact'
    },
    {
      fieldType: 'Record',
      key: 'Default_Account__c',
      label: 'Default account',
      objectApiName: 'Account'
    }
  ],
  identity: [
    { fieldType: 'Text', key: 'Organization_Legal_Name__c', label: 'Legal name', value: null }
  ],
  data: [{ fieldType: 'Navigate', label: 'Open the module', navigationTarget: 'Module_Tab' }]
};

function steps(completedKeys = [], skippedKeys = []) {
  return STEP_DEFINITIONS.map(([key, label, rule], index) => ({
    key,
    position: index + 1,
    label,
    description: `What step ${index + 1} is for.`,
    targetType: 'Settings',
    target: 'General',
    setupPath: null,
    completionRule: rule,
    isAvailable: true,
    fields: STEP_FIELDS[key] || [],
    advanceOnSave: key === 'moduledefaults',
    skipped: skippedKeys.includes(key),
    completed: completedKeys.includes(key)
  }));
}

function state(overrides = {}) {
  const completed = overrides.completedKeys || [];
  return {
    canEdit: true,
    steps: steps(completed, overrides.skippedKeys || []),
    stepsCompleted: completed.length,
    stepsTotal: 6,
    isComplete: completed.length === 6,
    elapsedMinutes: 21,
    start: {
      showNonprofitModules: true,
      features: [
        {
          key: 'relationships',
          name: 'Relationships',
          description: 'Who knows whom.',
          isOn: false
        },
        {
          key: 'householdupkeep',
          name: 'Household Upkeep',
          description: 'Keeps households tidy.',
          isOn: false,
          blockedReason: 'NPSP households are in use.'
        }
      ]
    },
    households: {
      detectedShape: 'PersonAccounts',
      membershipMode: 'Contact',
      otherRollupTools: []
    },
    roles: [
      { developerName: 'BarnCRM_Admin', label: 'BarnCRM Admin' },
      { developerName: 'Team_Member', label: 'Team Member' }
    ],
    importAvailable: false,
    ...overrides
  };
}

function build(reopened = false) {
  const element = createElement('c-setup-assistant', { is: SetupAssistant });
  element.reopened = reopened;
  document.body.appendChild(element);
  return element;
}

function settle() {
  // eslint-disable-next-line @lwc/lwc/no-async-operation
  return new Promise((resolve) => setTimeout(resolve, 0));
}

function click(element, id) {
  element.shadowRoot.querySelector(`[data-id="${id}"]`).click();
}

function byId(element, id) {
  return element.shadowRoot.querySelector(`[data-id="${id}"]`);
}

describe('c-setup-assistant', () => {
  beforeEach(() => {
    getState.mockResolvedValue(state());
    checkSettingsSave.mockResolvedValue({ refused: false, deploymentId: null });
    completeStep.mockResolvedValue(state({ completedKeys: ['start', 'access'] }));
    skipStep.mockResolvedValue(state({ skippedKeys: ['start'] }));
    startBarnCRM.mockResolvedValue(state({ completedKeys: ['start'] }));
    saveStepValues.mockResolvedValue(
      state({ completedKeys: ['start', 'households', 'moduledefaults'] })
    );
    assignAccess.mockResolvedValue(state({ completedKeys: ['start', 'access'] }));
    resetSetup.mockResolvedValue(state());
  });

  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('opens one step at a time, on the first step Maria has not finished', async () => {
    getState.mockResolvedValue(state({ completedKeys: ['start', 'households'] }));
    const element = build();
    await settle();

    const label = element.shadowRoot.querySelector(OPEN_STEP);
    expect(label.textContent).toContain('Choose a default contact');
    expect(element.shadowRoot.querySelectorAll(OPEN_STEP)).toHaveLength(1);
  });

  it('adds no heading of its own under the titled Home card, and names its list instead', async () => {
    const element = build();
    await settle();

    const root = element.shadowRoot;
    expect(root.querySelectorAll('h2')).toHaveLength(0);
    expect(root.querySelector('[data-id="steps"]').getAttribute('aria-label')).toBe(
      'c.Core_SetupAssistant_Heading'
    );
  });

  it('lists every step with a ring and a badge, and opens only one', async () => {
    getState.mockResolvedValue(
      state({ completedKeys: ['start'], skippedKeys: ['moduledefaults'] })
    );
    const element = build();
    await settle();

    const root = element.shadowRoot;
    expect(root.querySelectorAll('[data-id="step"]')).toHaveLength(6);
    const rings = Array.from(root.querySelectorAll('[data-id="ring"]'));
    expect(rings.slice(0, 3).map((ring) => [ring.value, ring.variant])).toEqual([
      [100, 'base-autocomplete'],
      [0, 'base'],
      [0, 'warning']
    ]);
    const badges = Array.from(root.querySelectorAll('[data-id="badge"]')).map((b) => b.label);
    expect(badges.slice(0, 3)).toEqual([
      'c.Core_SetupAssistant_DoneBadge',
      'c.Core_SetupAssistant_ToDoBadge',
      'c.Core_SetupAssistant_SkippedBadge'
    ]);
    expect(root.querySelectorAll('[data-id="step-detail"]')).toHaveLength(1);
    expect(root.querySelector('[data-id="progress"]').textContent.trim()).toBe(
      'c.Core_SetupAssistant_ProgressFormat'
    );
    expect(root.querySelector('[data-id="back"]')).toBeNull();
  });

  it('walks forward through the steps, and opens any step by its name', async () => {
    getState.mockResolvedValue(state({ completedKeys: ['start'] }));
    const element = build();
    await settle();

    click(element, 'forward');
    await settle();
    expect(element.shadowRoot.querySelector(OPEN_STEP).textContent).toContain(
      'Choose a default contact'
    );

    element.shadowRoot.querySelectorAll('[data-id="step-toggle"]')[0].click();
    await settle();
    expect(element.shadowRoot.querySelector(OPEN_STEP).textContent).toContain('Turn On BarnCRM');
  });

  describe('Turn On BarnCRM', () => {
    it('asks the nonprofit question and lists every switch, ticked unless it waits', async () => {
      const element = build();
      await settle();

      expect(byId(element, 'show-nonprofit').checked).toBe(true);
      const switches = Array.from(element.shadowRoot.querySelectorAll('[data-id="feature"]'));
      expect(switches.map((input) => [input.label, input.checked, input.disabled])).toEqual([
        ['Relationships', true, false],
        ['Household Upkeep', false, true]
      ]);
      expect(byId(element, 'blocked').textContent).toBe('NPSP households are in use.');
    });

    it('saves the choice and the ticked switches, then moves on', async () => {
      const element = build();
      await settle();

      const showNonprofit = byId(element, 'show-nonprofit');
      showNonprofit.checked = false;
      showNonprofit.dispatchEvent(new CustomEvent('change'));
      await settle();
      click(element, 'start');
      await settle();

      expect(startBarnCRM).toHaveBeenCalledWith({
        showNonprofitModules: false,
        featureKeys: ['relationships']
      });
      expect(element.shadowRoot.querySelector(OPEN_STEP).textContent).toContain('Households');
    });

    it('leaves out a switch Maria unticked', async () => {
      const element = build();
      await settle();

      const relationships = element.shadowRoot.querySelector('[data-key="relationships"]');
      relationships.checked = false;
      relationships.dispatchEvent(new CustomEvent('change'));
      await settle();
      click(element, 'start');
      await settle();

      expect(startBarnCRM).toHaveBeenCalledWith({ showNonprofitModules: true, featureKeys: [] });
    });

    it('offers no Next until it is finished, so automation waits for it', async () => {
      const element = build();
      await settle();

      expect(byId(element, 'forward')).toBeNull();
      expect(byId(element, 'start')).not.toBeNull();
    });

    it('tries one settings save as soon as it opens', async () => {
      const element = build();
      await settle();

      expect(checkSettingsSave).toHaveBeenCalledTimes(1);
      expect(byId(element, 'save-check-refused')).toBeNull();
      expect(byId(element, 'start').disabled).toBe(false);
    });

    it('shows the one Setup step when Salesforce refuses the save, and checks again', async () => {
      checkSettingsSave.mockResolvedValue({ refused: true });
      const element = build();
      await settle();

      expect(byId(element, 'save-check-refused')).not.toBeNull();
      expect(byId(element, 'open-apex-settings').getAttribute('href')).toBe(
        '/lightning/setup/ApexSettings/home'
      );
      expect(byId(element, 'start').disabled).toBe(true);

      checkSettingsSave.mockResolvedValue({ refused: false, deploymentId: null });
      click(element, 'check-save-again');
      await settle();

      expect(checkSettingsSave).toHaveBeenCalledTimes(2);
      expect(byId(element, 'save-check-refused')).toBeNull();
      expect(byId(element, 'start').disabled).toBe(false);
    });

    it('counts a save check that fails to run as refused', async () => {
      checkSettingsSave.mockRejectedValue({ body: { message: 'No.' } });
      const element = build();
      await settle();

      expect(byId(element, 'save-check-refused')).not.toBeNull();
    });

    it('shows David the step without the form', async () => {
      getState.mockResolvedValue(state({ canEdit: false }));
      const element = build();
      await settle();

      expect(byId(element, 'start')).toBeNull();
      expect(checkSettingsSave).not.toHaveBeenCalled();
    });
  });

  it('says in one sentence what detection found on the Households step', async () => {
    getState.mockResolvedValue(
      state({
        completedKeys: ['start'],
        households: {
          detectedShape: 'Npsp',
          membershipMode: 'Contact',
          otherRollupTools: ['DLRS is installed.']
        }
      })
    );
    const element = build();
    await settle();

    expect(byId(element, 'detected').textContent).toBe('c.Core_SetupAssistant_ShapeNpsp');
    expect(byId(element, 'other-rollup-tool').message).toBe('DLRS is installed.');
    // c/householdNamingSettings is a static import, so the step renders it with no load wait.
    expect(byId(element, 'naming-panel')).not.toBeNull();
  });

  it('skips a step without marking it done', async () => {
    getState.mockResolvedValue(state({ completedKeys: ['start'] }));
    const element = build();
    await settle();

    click(element, 'skip');
    await settle();

    expect(skipStep).toHaveBeenCalledWith({ stepKey: 'households' });
    expect(completeStep).not.toHaveBeenCalled();
  });

  it('offers no Skip for Now on step one', async () => {
    const element = build();
    await settle();

    expect(element.shadowRoot.querySelector(OPEN_STEP).textContent).toContain('Turn On BarnCRM');
    expect(byId(element, 'skip')).toBeNull();
  });

  it('marks a step with no setting behind it done when Maria moves on', async () => {
    getState.mockResolvedValue(state({ completedKeys: ['start', 'households', 'moduledefaults'] }));
    const element = build();
    await settle();

    click(element, 'forward');
    await settle();

    expect(completeStep).toHaveBeenCalledWith({ stepKey: 'access' });
  });

  it('never marks Turn On BarnCRM done by moving past it', async () => {
    getState.mockResolvedValue(state({ completedKeys: EVERY_STEP }));
    const element = build(true);
    await settle();

    click(element, 'forward');
    await settle();

    expect(completeStep).not.toHaveBeenCalled();
  });

  it('shows the fields a step declares and saves them through one method', async () => {
    getState.mockResolvedValue(state({ completedKeys: ['start', 'households'] }));
    const element = build();
    await settle();

    const panel = element.shadowRoot.querySelector('c-setup-step-fields');
    expect(panel.fields.map((field) => field.key)).toEqual([
      'Default_Contact__c',
      'Default_Account__c'
    ]);
    panel.dispatchEvent(
      new CustomEvent('save', {
        detail: { values: { Default_Contact__c: '003000000000001', Default_Account__c: null } }
      })
    );
    await settle();

    expect(saveStepValues).toHaveBeenCalledWith({
      stepKey: 'moduledefaults',
      values: { Default_Contact__c: '003000000000001', Default_Account__c: null }
    });
    // The module step asks one question, so answering it moves on.
    expect(element.shadowRoot.querySelector(OPEN_STEP).textContent).toContain('Access');
  });

  it('shows no field panel on a step that declares no fields', async () => {
    getState.mockResolvedValue(state({ completedKeys: ['start'] }));
    const element = build();
    await settle();

    expect(element.shadowRoot.querySelector('c-setup-step-fields')).toBeNull();
  });

  it('gives a colleague a role from inside Getting Started', async () => {
    getState.mockResolvedValue(state({ completedKeys: ['start', 'households', 'moduledefaults'] }));
    const element = build();
    await settle();

    element.shadowRoot
      .querySelector('[data-id="user-picker"]')
      .dispatchEvent(new CustomEvent('change', { detail: { recordId: '005000000000001' } }));
    element.shadowRoot
      .querySelector('lightning-combobox')
      .dispatchEvent(new CustomEvent('change', { detail: { value: 'Team_Member' } }));
    click(element, 'give-access');
    await settle();

    expect(assignAccess).toHaveBeenCalledWith({
      userId: '005000000000001',
      roleDeveloperName: 'Team_Member'
    });
    expect(completeStep).toHaveBeenCalledWith({ stepKey: 'access' });
  });

  it('links the access step to the automatic access guide, in a new tab', async () => {
    getState.mockResolvedValue(state({ completedKeys: ['start', 'households', 'moduledefaults'] }));
    const element = build();
    await settle();

    const link = element.shadowRoot.querySelector('[data-id="automatic-access-link"]');
    expect(link.href).toContain('docs/admin-guide/automatic-access.md');
    expect(link.target).toBe('_blank');
    expect(link.textContent).toContain('c.Core_Access_AutomaticAccessLink');
    expect(link.textContent).toContain('c.Core_Kit_NewTab');
  });

  it('offers each role by its label, not its developer name', async () => {
    getState.mockResolvedValue(state({ completedKeys: ['start', 'households', 'moduledefaults'] }));
    const element = build();
    await settle();

    const options = element.shadowRoot.querySelector('lightning-combobox').options;
    expect(options).toEqual([
      { label: 'BarnCRM Admin', value: 'BarnCRM_Admin' },
      { label: 'Team Member', value: 'Team_Member' }
    ]);
  });

  it('collapses back to the completion screen when a reopened setup is finished again', async () => {
    getState.mockResolvedValue(state({ completedKeys: EVERY_STEP }));
    completeStep.mockResolvedValue(state({ completedKeys: EVERY_STEP }));
    const element = build(true);
    await settle();

    // The Hub asked for Getting Started, so it opens on step one rather than the summary.
    expect(byId(element, 'complete')).toBeNull();
    expect(element.shadowRoot.querySelector(OPEN_STEP).textContent).toContain('Turn On BarnCRM');
    await STEP_DEFINITIONS.reduce(
      (chain) =>
        chain.then(() => {
          click(element, 'forward');
          return settle();
        }),
      Promise.resolve()
    );

    expect(byId(element, 'complete')).not.toBeNull();
  });

  it('saves the organization step and stays on it for the remaining answers', async () => {
    getState.mockResolvedValue(
      state({ completedKeys: ['start', 'households', 'moduledefaults', 'access'] })
    );
    saveStepValues.mockResolvedValue(
      state({ completedKeys: ['start', 'households', 'moduledefaults', 'access', 'identity'] })
    );
    const element = build();
    await settle();

    element.shadowRoot.querySelector('c-setup-step-fields').dispatchEvent(
      new CustomEvent('save', {
        detail: { values: { Organization_Legal_Name__c: 'Riverside Community Aid' } }
      })
    );
    await settle();

    expect(saveStepValues).toHaveBeenCalledWith({
      stepKey: 'identity',
      values: { Organization_Legal_Name__c: 'Riverside Community Aid' }
    });
    expect(element.shadowRoot.querySelector(OPEN_STEP).textContent).toContain('Organization');
  });

  it('shows a save error on the step and stays there', async () => {
    getState.mockResolvedValue(state({ completedKeys: ['start', 'households'] }));
    saveStepValues.mockRejectedValue({ body: { message: 'That record is not a contact.' } });
    const element = build();
    await settle();

    element.shadowRoot
      .querySelector('c-setup-step-fields')
      .dispatchEvent(new CustomEvent('save', { detail: { values: { Default_Contact__c: 'x' } } }));
    await settle();

    expect(byId(element, 'error').message).toContain('That record is not a contact.');
    expect(element.shadowRoot.querySelector(OPEN_STEP).textContent).toContain(
      'Choose a default contact'
    );
  });

  it('opens the Sample Data tab from Bring In Data', async () => {
    getState.mockResolvedValue(
      state({ completedKeys: ['start', 'households', 'moduledefaults', 'access', 'identity'] })
    );
    const element = build();
    await settle();

    click(element, 'load-sample');
    await settle();

    expect(mockNavigate).toHaveBeenCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Sample_Data' }
    });
  });

  it('shows the button a module adds to Bring In Data', async () => {
    getState.mockResolvedValue(
      state({ completedKeys: ['start', 'households', 'moduledefaults', 'access', 'identity'] })
    );
    const element = build();
    await settle();

    const panel = element.shadowRoot.querySelector('c-setup-step-fields');
    expect(panel.fields[0].navigationTarget).toBe('Module_Tab');
  });

  it('opens on a step Maria skipped the next time she comes back', async () => {
    getState.mockResolvedValue(
      state({ completedKeys: ['start', 'households'], skippedKeys: ['moduledefaults'] })
    );
    const element = build();
    await settle();

    expect(element.shadowRoot.querySelector(OPEN_STEP).textContent).toContain(
      'Choose a default contact'
    );
  });

  it('opens on the first step when the Hub asked to reopen a finished setup', async () => {
    getState.mockResolvedValue(state({ completedKeys: EVERY_STEP }));
    const element = build(true);
    await settle();

    expect(byId(element, 'complete')).toBeNull();
    expect(element.shadowRoot.querySelector(OPEN_STEP).textContent).toContain('Turn On BarnCRM');
  });

  it('confirms that a colleague was given a role', async () => {
    getState.mockResolvedValue(state({ completedKeys: ['start', 'households', 'moduledefaults'] }));
    const element = build();
    await settle();

    element.shadowRoot
      .querySelector('[data-id="user-picker"]')
      .dispatchEvent(new CustomEvent('change', { detail: { recordId: '005000000000001' } }));
    element.shadowRoot
      .querySelector('lightning-combobox')
      .dispatchEvent(new CustomEvent('change', { detail: { value: 'Team_Member' } }));
    const picker = element.shadowRoot.querySelector('[data-id="user-picker"]');
    picker.clearSelection = jest.fn();
    click(element, 'give-access');
    await settle();

    expect(byId(element, 'access-granted')).not.toBeNull();
    expect(picker.clearSelection).toHaveBeenCalled();
    // And says what standard access that colleague still lacks, though the picker is empty.
    expect(byId(element, 'standard-access').userId).toBe('005000000000001');
  });

  it('checks no standard access when the role could not be given', async () => {
    getState.mockResolvedValue(state({ completedKeys: ['start', 'households', 'moduledefaults'] }));
    assignAccess.mockRejectedValue({ body: { message: 'Refused.' } });
    const element = build();
    await settle();

    element.shadowRoot
      .querySelector('[data-id="user-picker"]')
      .dispatchEvent(new CustomEvent('change', { detail: { recordId: '005000000000001' } }));
    click(element, 'give-access');
    await settle();

    expect(assignAccess).toHaveBeenCalled();
    expect(byId(element, 'standard-access')).toBeNull();
  });

  it('shows the summary and how long setup took once every step is done', async () => {
    getState.mockResolvedValue(state({ completedKeys: EVERY_STEP }));
    const element = build();
    await settle();

    const complete = byId(element, 'complete');
    expect(complete.heading).toBe('c.Core_SetupAssistant_CompleteHeading');
    expect(complete.illustration).toBe('all-clear');
    expect(complete.message).toBe('Time taken: 21 minutes');
    expect(element.shadowRoot.querySelectorAll('li')).toHaveLength(6);

    click(element, 'reopen');
    await settle();
    expect(element.shadowRoot.querySelector(OPEN_STEP)).not.toBeNull();
  });

  it('starts over when Maria asks, and forgets the progress it recorded', async () => {
    BarnConfirmModal.open.mockResolvedValue(true);
    getState.mockResolvedValue(state({ completedKeys: EVERY_STEP }));
    const element = build();
    await settle();

    // Reopen Getting Started is the completion screen's only button.
    expect(byId(element, 'start-again')).toBeNull();
    click(element, 'reopen');
    await settle();
    expect(byId(element, 'start-again').variant).toBe('base');

    click(element, 'start-again');
    await settle();

    expect(BarnConfirmModal.open).toHaveBeenCalledWith(
      expect.objectContaining({ message: 'c.Core_SetupAssistant_StartAgainConfirm' })
    );
    expect(resetSetup).toHaveBeenCalled();
    expect(element.shadowRoot.querySelector(OPEN_STEP).textContent).toContain('Turn On BarnCRM');
  });

  it('tells the page how far setup has got', async () => {
    const element = build();
    const changed = jest.fn();
    element.addEventListener('setupchanged', changed);
    await settle();

    expect(changed).toHaveBeenCalled();
    expect(changed.mock.calls[0][0].detail.stepsTotal).toBe(6);
  });

  it('tells David he may read the steps but not change them', async () => {
    getState.mockResolvedValue(state({ canEdit: false }));
    const element = build();
    await settle();

    expect(element.shadowRoot.textContent).toContain('Core_SetupAssistant_ReadOnlyNotice');
  });

  it('shows a message Maria can act on when Getting Started cannot be loaded', async () => {
    getState.mockRejectedValue({ body: { message: 'No luck today.' } });
    const element = build();
    await settle();

    expect(byId(element, 'error').message).toContain('No luck today.');
  });

  it('reloads when the page refreshes, so a step finished elsewhere shows as done', async () => {
    const element = build();
    await settle();
    expect(element.shadowRoot.querySelector('[data-id="badge"]').label).toBe(
      'c.Core_SetupAssistant_ToDoBadge'
    );

    getState.mockResolvedValue(state({ completedKeys: ['start'] }));
    const [context, handler] = registerRefreshHandler.mock.calls.at(-1);
    await expect(handler.call(context)).resolves.toBe(true);
    await settle();

    expect(getState).toHaveBeenCalledTimes(2);
    expect(element.shadowRoot.querySelector('[data-id="badge"]').label).toBe(
      'c.Core_SetupAssistant_DoneBadge'
    );
  });

  it('opens the settings section a step belongs to by page reference, not by URL', async () => {
    const element = build();
    await settle();

    click(element, 'section-link');
    await settle();

    expect(mockNavigate).toHaveBeenCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'ns__BarnCRM_Settings' },
      state: { ns__section: 'General' }
    });
  });

  it('opens the Import tab by page reference from Bring In Data', async () => {
    getState.mockResolvedValue(
      state({
        importAvailable: true,
        completedKeys: ['start', 'households', 'moduledefaults', 'access', 'identity']
      })
    );
    const element = build();
    await settle();

    click(element, 'import-link');
    await settle();

    expect(mockNavigate).toHaveBeenCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'Super_Importer' }
    });
  });
});
