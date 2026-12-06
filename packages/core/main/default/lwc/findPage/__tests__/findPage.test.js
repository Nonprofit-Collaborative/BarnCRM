import { createElement } from 'lwc';
import FindPage from 'c/findPage';
import isOn from '@salesforce/apex/FeatureController.isOn';
import { expectAccessible } from 'barn/a11y';

// Find is a stub, so this test sees only that the page shows it.
jest.mock('c/findRecords', () => require('../../../../../test/jest-mocks/findPage/findRecords'));
jest.mock('@salesforce/apex/FeatureController.isOn', () => ({ default: jest.fn() }), {
  virtual: true
});

// eslint-disable-next-line @lwc/lwc/no-async-operation
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

describe('c-find-page', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('shows Find', async () => {
    isOn.mockResolvedValue(true);
    const element = createElement('c-find-page', { is: FindPage });
    document.body.appendChild(element);
    await flush();
    expect(element.shadowRoot.querySelector('[data-id="find"]')).not.toBeNull();
    expect(isOn).toHaveBeenCalledWith({ key: 'DataManager' });
    await expectAccessible(element);
  });

  it('shows the tool off panel in place of Find while Data Manager is off', async () => {
    isOn.mockResolvedValue(false);
    const element = createElement('c-find-page', { is: FindPage });
    document.body.appendChild(element);
    await flush();
    expect(element.shadowRoot.querySelector('[data-id="find"]')).toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="tool-off"]')).not.toBeNull();
  });

  it('shows Find when the check fails', async () => {
    isOn.mockRejectedValue(new Error('offline'));
    const element = createElement('c-find-page', { is: FindPage });
    document.body.appendChild(element);
    await flush();
    expect(element.shadowRoot.querySelector('[data-id="find"]')).not.toBeNull();
  });
});
