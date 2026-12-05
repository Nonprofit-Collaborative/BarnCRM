import { createElement } from 'lwc';
import CommitmentSchedulePreview from 'c/commitmentSchedulePreview';
import getSchedule from '@salesforce/apex/CommitmentController.getSchedule';
import generateNow from '@salesforce/apex/CommitmentController.generateNow';
import changeStatus from '@salesforce/apex/CommitmentController.changeStatus';
import fitEndDate from '@salesforce/apex/CommitmentController.fitEndDate';
import BarnConfirmModal from 'c/barnConfirmModal';
import { clearHelpTextForTest, setHelpTextForTest } from 'c/barnHelpText';

const mockNavigate = jest.fn();
jest.mock('lightning/navigation', () => {
  const actual = jest.requireActual('lightning/navigation');
  const Navigate = Symbol('Navigate');
  const NavigationMixin = (Base) =>
    class extends Base {
      [Navigate](...args) {
        mockNavigate(...args);
      }
    };
  NavigationMixin.Navigate = Navigate;
  return { ...actual, NavigationMixin, __esModule: true };
});
jest.mock('@salesforce/apex/CommitmentController.getSchedule', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/CommitmentController.fitEndDate', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/CommitmentController.generateNow', () => ({ default: jest.fn() }), {
  virtual: true
});
jest.mock('@salesforce/apex/CommitmentController.changeStatus', () => ({ default: jest.fn() }), {
  virtual: true
});

const SCHEDULE = {
  saved: true,
  count: 2,
  expectedTotal: 200,
  commitmentStatus: 'Active',
  canChange: true,
  canGenerate: true,
  installments: [
    {
      recordId: 'a01000000000001',
      sequence: 1,
      dueDate: '2026-10-01',
      expectedAmount: 100,
      paidAmount: 100,
      status: 'Paid'
    },
    {
      recordId: 'a01000000000002',
      sequence: 2,
      dueDate: '2026-11-01',
      expectedAmount: 100,
      paidAmount: 0,
      status: 'Overdue'
    }
  ]
};

function build() {
  const element = createElement('c-commitment-schedule-preview', {
    is: CommitmentSchedulePreview
  });
  element.recordId = 'a00000000000001';
  document.body.appendChild(element);
  return element;
}

describe('c-commitment-schedule-preview', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('lists the payments of a commitment', async () => {
    getSchedule.mockResolvedValue(SCHEDULE);
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    const rows = element.shadowRoot.querySelectorAll('tbody tr');
    expect(getSchedule).toHaveBeenCalledWith({ commitmentId: 'a00000000000001' });
    expect(rows.length).toBe(2);
  });

  it('gives each status its own badge', async () => {
    getSchedule.mockResolvedValue(SCHEDULE);
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    const badges = element.shadowRoot.querySelectorAll('c-barn-status-badge');
    expect(badges[0].status).toBe('success');
    expect(badges[0].label).toBe('Paid');
    expect(badges[1].status).toBe('overdue');
  });

  it('shows a skipped payment as a neutral badge', async () => {
    getSchedule.mockResolvedValue({
      ...SCHEDULE,
      installments: [{ ...SCHEDULE.installments[1], status: 'Skipped' }]
    });
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    expect(element.shadowRoot.querySelector('c-barn-status-badge').status).toBe('skipped');
  });

  it('asks before cancelling and cancels only when confirmed', async () => {
    getSchedule.mockResolvedValue(SCHEDULE);
    changeStatus.mockResolvedValue({ ...SCHEDULE, commitmentStatus: 'Cancelled' });
    BarnConfirmModal.open.mockResolvedValueOnce(false).mockResolvedValueOnce(true);
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    const cancel = element.shadowRoot.querySelector('[data-id="cancel"]');
    expect(cancel.variant).toBe('destructive-text');
    cancel.click();
    await Promise.resolve();
    await Promise.resolve();

    const dialog = BarnConfirmModal.open.mock.calls[0][0];
    expect(dialog.label).toBe('c.Giving_Commitment_CancelConfirmTitle');
    expect(dialog.confirmLabel).toBe('c.Giving_Commitment_ActionCancel');
    expect(dialog.cancelLabel).toBe('c.Core_Find_DeleteConfirmCancel');
    expect(dialog.confirmVariant).toBe('destructive-text');
    expect(dialog.message).toContain('Giving_SchedulePreview_CancelMessage');
    expect(changeStatus).not.toHaveBeenCalled();

    element.shadowRoot.querySelector('[data-id="cancel"]').click();
    await Promise.resolve();
    await Promise.resolve();
    await Promise.resolve();

    expect(changeStatus).toHaveBeenCalledWith({
      commitmentId: 'a00000000000001',
      action: 'cancel'
    });
  });

  it('counts only the unpaid payments in the cancel question', async () => {
    setHelpTextForTest({ Giving_SchedulePreview_CancelMessage: 'The {0} unpaid payments.' });
    getSchedule.mockResolvedValue(SCHEDULE);
    BarnConfirmModal.open.mockResolvedValue(false);
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    element.shadowRoot.querySelector('[data-id="cancel"]').click();
    await Promise.resolve();

    expect(BarnConfirmModal.open.mock.calls[0][0].message).toBe('The 1 unpaid payments.');
    clearHelpTextForTest();
  });

  it('offers to generate a schedule when there is none', async () => {
    getSchedule.mockResolvedValue({
      saved: true,
      count: 0,
      installments: [],
      canChange: true,
      canGenerate: true
    });
    generateNow.mockResolvedValue(SCHEDULE);
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    const button = element.shadowRoot.querySelector('[data-id="generate"]');
    expect(button).not.toBeNull();

    button.click();
    await Promise.resolve();
    await Promise.resolve();

    expect(generateNow).toHaveBeenCalledWith({ commitmentId: 'a00000000000001' });
    expect(element.shadowRoot.querySelectorAll('tbody tr').length).toBe(2);
  });

  it('offers pause but not resume on an active commitment', async () => {
    getSchedule.mockResolvedValue(SCHEDULE);
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    expect(element.shadowRoot.querySelector('[data-id="pause"]')).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="resume"]')).toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="cancel"]')).not.toBeNull();
  });

  it('offers resume but not pause on a paused commitment', async () => {
    getSchedule.mockResolvedValue({ ...SCHEDULE, commitmentStatus: 'Paused' });
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    expect(element.shadowRoot.querySelector('[data-id="resume"]')).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="pause"]')).toBeNull();
  });

  it('offers a reader no status change and no schedule to generate', async () => {
    getSchedule.mockResolvedValue({ ...SCHEDULE, canChange: false, canGenerate: false });
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    expect(element.shadowRoot.querySelector('[data-id="actions"]')).toBeNull();
    expect(element.shadowRoot.querySelectorAll('tbody tr').length).toBe(2);
  });

  it('does not offer a reader to generate a missing schedule', async () => {
    getSchedule.mockResolvedValue({
      saved: true,
      count: 0,
      installments: [],
      canChange: false,
      canGenerate: false
    });
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    expect(element.shadowRoot.querySelector('[data-id="empty"]')).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="generate"]')).toBeNull();
  });

  it('offers no status change on a cancelled commitment', async () => {
    getSchedule.mockResolvedValue({ ...SCHEDULE, commitmentStatus: 'Cancelled' });
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    expect(element.shadowRoot.querySelector('[data-id="actions"]')).toBeNull();
  });

  it('pauses a commitment and shows the status it comes back with', async () => {
    getSchedule.mockResolvedValue(SCHEDULE);
    changeStatus.mockResolvedValue({ ...SCHEDULE, commitmentStatus: 'Paused' });
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    element.shadowRoot.querySelector('[data-id="pause"]').click();
    await Promise.resolve();
    await Promise.resolve();

    expect(changeStatus).toHaveBeenCalledWith({
      commitmentId: 'a00000000000001',
      action: 'pause'
    });
    expect(element.shadowRoot.querySelector('[data-id="resume"]')).not.toBeNull();
  });

  it('says so when a status change is refused', async () => {
    getSchedule.mockResolvedValue(SCHEDULE);
    changeStatus.mockRejectedValue({ body: { message: 'That change is not allowed.' } });
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    element.shadowRoot.querySelector('[data-id="complete"]').click();
    await Promise.resolve();
    await Promise.resolve();

    const error = element.shadowRoot.querySelector('[data-id="error"]');
    expect(error.variant).toBe('error');
    expect(error.message).toBe('That change is not allowed.');
  });

  it('shows the total expected in a tile above the schedule', async () => {
    getSchedule.mockResolvedValue(SCHEDULE);
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    const tile = element.shadowRoot.querySelector('[data-id="total"] c-barn-stat-tile');
    expect(tile.value).toBe(200);
    expect(tile.formatStyle).toBe('currency');
    expect(tile.label).toBe('c.Giving_SchedulePreview_Total');
  });

  describe('an End Date that leaves planned payments out', () => {
    const SHORT = { ...SCHEDULE, endDateShortfall: 600, plannedEndDate: '2027-12-01' };

    beforeEach(() => {
      setHelpTextForTest({
        Giving_SchedulePreview_EndDateShort: 'Extra {0}; move to {1}.',
        Giving_SchedulePreview_EndDateMoved: 'Moved.'
      });
    });

    afterEach(() => {
      clearHelpTextForTest();
    });

    it('warns with the amount the last payment carries and the date that fits', async () => {
      getSchedule.mockResolvedValue(SHORT);
      const element = build();
      await Promise.resolve();
      await Promise.resolve();

      const warning = element.shadowRoot.querySelector('[data-id="end-date-short"] c-barn-notice');
      expect(warning.variant).toBe('warning');
      expect(warning.message).toContain('600');
      expect(warning.message).toContain('2027');
      expect(element.shadowRoot.querySelector('[data-id="fit-end-date"]')).not.toBeNull();
      expect(element.shadowRoot.querySelector('[data-id="edit-pledge"]')).not.toBeNull();
    });

    it('moves the End Date and drops the warning', async () => {
      getSchedule.mockResolvedValue(SHORT);
      fitEndDate.mockResolvedValue({ ...SCHEDULE, endDateShortfall: 0 });
      const element = build();
      await Promise.resolve();
      await Promise.resolve();

      element.shadowRoot.querySelector('[data-id="fit-end-date"]').click();
      await Promise.resolve();
      await Promise.resolve();

      expect(fitEndDate).toHaveBeenCalledWith({ commitmentId: 'a00000000000001' });
      expect(element.shadowRoot.querySelector('[data-id="end-date-short"]')).toBeNull();
      expect(element.shadowRoot.querySelector('[data-id="notice"]').message).toBe('Moved.');
    });

    it('opens the edit form to change the payments instead', async () => {
      getSchedule.mockResolvedValue(SHORT);
      const element = build();
      await Promise.resolve();
      await Promise.resolve();

      element.shadowRoot.querySelector('[data-id="edit-pledge"]').click();

      expect(mockNavigate).toHaveBeenCalledWith({
        type: 'standard__recordPage',
        attributes: { recordId: 'a00000000000001', actionName: 'edit' }
      });
    });

    it('warns a reader without offering changes, and says nothing when the payments fit', async () => {
      getSchedule.mockResolvedValue({ ...SHORT, canChange: false });
      const element = build();
      await Promise.resolve();
      await Promise.resolve();
      expect(element.shadowRoot.querySelector('[data-id="end-date-short"]')).not.toBeNull();
      expect(element.shadowRoot.querySelector('[data-id="fit-end-date"]')).toBeNull();

      getSchedule.mockResolvedValue(SCHEDULE);
      const fits = build();
      await Promise.resolve();
      await Promise.resolve();
      expect(fits.shadowRoot.querySelector('[data-id="end-date-short"]')).toBeNull();
    });
  });

  it('says so when the schedule cannot be read', async () => {
    getSchedule.mockRejectedValue({ body: { message: 'No access to this commitment.' } });
    const element = build();
    await Promise.resolve();
    await Promise.resolve();

    const error = element.shadowRoot.querySelector('[data-id="error"]');
    expect(error.message).toBe('No access to this commitment.');
  });
});
