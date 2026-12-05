import { createElement } from 'lwc';
import FindPage from 'c/findPage';
import { expectAccessible } from 'barn/a11y';

// Find is a stub, so this test sees only that the page shows it.
jest.mock('c/findRecords', () => require('../../../../../test/jest-mocks/findPage/findRecords'));

describe('c-find-page', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it('shows Find', async () => {
    const element = createElement('c-find-page', { is: FindPage });
    document.body.appendChild(element);
    await Promise.resolve();
    expect(element.shadowRoot.querySelector('[data-id="find"]')).not.toBeNull();
    await expectAccessible(element);
  });
});
