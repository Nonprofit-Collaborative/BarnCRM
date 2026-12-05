import { createElement } from 'lwc';
import OrgCheckup from 'c/orgCheckup';
import getLastRun from '@salesforce/apex/HealthCheckController.getLastRun';
import getReport from '@salesforce/apex/HealthCheckController.getReport';
import { expectAccessible } from 'barn/a11y';

jest.mock('@salesforce/apex/HealthCheckController.getLastRun', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/HealthCheckController.getReport', () => ({ default: jest.fn() }), {
  virtual: true
});

// eslint-disable-next-line @lwc/lwc/no-async-operation
const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

function one(element, selector) {
  return element.shadowRoot.querySelector(selector);
}

async function render() {
  const element = createElement('c-org-checkup', { is: OrgCheckup });
  document.body.appendChild(element);
  await flush();
  await flush();
  return element;
}

describe('c-org-checkup', () => {
  beforeEach(() => {
    getReport.mockResolvedValue({ findings: [] });
  });

  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('sits in the page shell under its own title', async () => {
    getLastRun.mockResolvedValue({ ranAt: null });
    const element = await render();

    const shell = one(element, 'c-barn-page-shell');
    expect(shell.title).toBe('c.Core_HealthCheck_OrgCheckupTitle');
    expect(shell.purpose).toBe('c.Core_OrgOptimizer_HealthCheckIntro');
    await expectAccessible(element);
  });

  it('shows the stored run without running Health Check', async () => {
    getLastRun.mockResolvedValue({ ranAt: '2026-10-28T10:00:00Z', errors: 0, warnings: 2 });
    const element = await render();

    const panel = one(element, 'c-health-check-panel');
    expect(panel).not.toBeNull();
    expect(panel.lastResultFirst).toBe(true);
    expect(one(element, '[data-id="health-check-empty"]')).toBeNull();
  });

  it('says Not Run Yet, and runs Health Check only when asked', async () => {
    getLastRun.mockResolvedValue({ ranAt: null });
    const element = await render();

    expect(one(element, 'c-health-check-panel')).toBeNull();
    expect(one(element, '[data-id="health-check-empty"]')).not.toBeNull();
    expect(getReport).not.toHaveBeenCalled();

    one(element, 'lightning-button[data-id="run-health-check"]').click();
    await flush();

    const panel = one(element, 'c-health-check-panel');
    expect(panel).not.toBeNull();
    expect(panel.lastResultFirst).toBe(false);
  });

  it('offers Run Health Check when the stored run cannot be read', async () => {
    getLastRun.mockRejectedValue({ body: { message: 'No access' } });
    const element = await render();

    expect(one(element, '[data-id="health-check-empty"]')).not.toBeNull();
  });
});
