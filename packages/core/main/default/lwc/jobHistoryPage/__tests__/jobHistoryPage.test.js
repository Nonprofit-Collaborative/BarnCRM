import { createElement } from 'lwc';
import JobHistoryPage from 'c/jobHistoryPage';
import { expectAccessible } from 'barn/a11y';

// The list is a stub, so this test sees only that the page puts the shell around it.
jest.mock('c/jobHistory', () =>
  require('../../../../../test/jest-mocks/jobHistoryPage/jobHistory')
);

describe('c-job-history-page', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  async function build() {
    const element = createElement('c-job-history-page', { is: JobHistoryPage });
    document.body.appendChild(element);
    await Promise.resolve();
    await Promise.resolve();
    return element;
  }

  it('shows the page header with the title and purpose line', async () => {
    const element = await build();
    const shell = element.shadowRoot.querySelector('[data-id="shell"]');
    expect(shell).not.toBeNull();
    expect(shell.title).toBe('c.Core_DataJobs_Heading');
    expect(shell.purpose).toBe('c.Core_JobHistory_Purpose');
  });

  it('puts the About This Tool help in the shell', async () => {
    const element = await build();
    const help = element.shadowRoot.querySelector('[slot="help"]');
    expect(help).not.toBeNull();
    expect(help.textContent).toContain('c.Core_JobHistory_Help');
  });

  it('shows the list inside the shell without its own card title', async () => {
    const element = await build();
    const history = element.shadowRoot.querySelector('[data-id="history"]');
    expect(history).not.toBeNull();
    expect(history.embedded).toBe(true);
  });

  it('is accessible', async () => {
    const element = await build();
    await expectAccessible(element);
  });
});
