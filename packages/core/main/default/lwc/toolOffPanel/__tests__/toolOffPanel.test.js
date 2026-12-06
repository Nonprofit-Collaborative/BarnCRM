import { createElement } from 'lwc';
import ToolOffPanel, { toolIsOn } from 'c/toolOffPanel';
import isOn from '@salesforce/apex/FeatureController.isOn';
import { expectAccessible } from 'barn/a11y';

jest.mock('@salesforce/apex/FeatureController.isOn', () => ({ default: jest.fn() }), {
  virtual: true
});

describe('c-tool-off-panel', () => {
  afterEach(() => {
    document.body.replaceChildren();
    jest.clearAllMocks();
  });

  it('names the tool and says it is off', async () => {
    const element = createElement('c-tool-off-panel', { is: ToolOffPanel });
    element.toolName = 'Data Manager';
    document.body.appendChild(element);
    await Promise.resolve();
    const shell = element.shadowRoot.querySelector('[data-id="shell"]');
    expect(shell.title).toBe('Data Manager');
    const notice = element.shadowRoot.querySelector('[data-id="tool-off"]');
    expect(notice).not.toBeNull();
    expect(notice.message).toBe('c.Core_Feature_ToolOff');
    await expectAccessible(element);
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
