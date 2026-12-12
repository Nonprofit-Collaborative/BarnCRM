import { createElement } from 'lwc';
import ToolOffPanel, { toolIsOn } from 'c/toolOffPanel';
import isOn from '@salesforce/apex/FeatureController.isOn';
import getSettingsLink from '@salesforce/apex/SettingsController.getSettingsLink';
import { setHelpTextForTest, clearHelpTextForTest } from 'c/barnHelpText';
import { expectAccessible } from 'barn/a11y';

jest.mock('@salesforce/apex/FeatureController.isOn', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/SettingsController.getSettingsLink', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/customPermission/Manage_BarnCRM_Settings', () => ({ default: true }), {
  virtual: true
});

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

function build(props) {
  const element = createElement('c-tool-off-panel', { is: ToolOffPanel });
  Object.assign(element, props);
  document.body.appendChild(element);
  return element;
}

describe('c-tool-off-panel', () => {
  afterEach(() => {
    document.body.replaceChildren();
    clearHelpTextForTest();
    jest.clearAllMocks();
  });

  it('names the tool and says it is off', async () => {
    const element = build({ toolName: 'Data Manager' });
    await Promise.resolve();
    const shell = element.shadowRoot.querySelector('[data-id="shell"]');
    expect(shell.title).toBe('Data Manager');
    const notice = element.shadowRoot.querySelector('[data-id="tool-off"]');
    expect(notice).not.toBeNull();
    expect(notice.message).toBe('c.Core_Feature_ToolOff');
    expect(element.shadowRoot.querySelector('[data-id="open-settings"]')).toBeNull();
    await expectAccessible(element);
  });

  it('names the switch and its section for a known tool', async () => {
    setHelpTextForTest({
      Core_Feature_ToolOffSwitch: '{0} is off. Use {1}, in BarnCRM Settings, {2}.'
    });
    const element = build({ toolName: 'Record Finder', toolKey: 'DataManager' });
    await Promise.resolve();
    const notice = element.shadowRoot.querySelector('[data-id="tool-off"]');
    expect(notice.message).toBe(
      'Record Finder is off. Use Turn on Data Manager, in BarnCRM Settings, Data Manager.'
    );
    await expectAccessible(element);
  });

  it('opens the switch section from the button', async () => {
    getSettingsLink.mockResolvedValue({ tabApiName: 'BarnCRM_Settings', sectionKey: 'c__section' });
    const element = build({ toolName: 'Duplicate Manager', toolKey: 'DuplicateReview' });
    await Promise.resolve();
    const button = element.shadowRoot.querySelector('[data-id="open-settings"]');
    expect(button.label).toBe('c.Core_Feature_ToolOffOpenSettings');
    button.click();
    await Promise.resolve();
    await Promise.resolve();
    await Promise.resolve();
    expect(mockNavigate).toHaveBeenCalledWith({
      type: 'standard__navItemPage',
      attributes: { apiName: 'BarnCRM_Settings' },
      state: { c__section: 'Duplicate Manager' }
    });
  });

  it('reads a tool as on unless the answer is off', async () => {
    isOn.mockResolvedValueOnce(false);
    await expect(toolIsOn('DataManager')).resolves.toBe(false);
    isOn.mockResolvedValueOnce(true);
    await expect(toolIsOn('DataManager')).resolves.toBe(true);
    isOn.mockRejectedValueOnce(new Error('offline'));
    await expect(toolIsOn('DuplicateReview')).resolves.toBe(true);
    expect(isOn).toHaveBeenLastCalledWith({ key: 'DuplicateReview' });
  });
});
