import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import LOCALE from '@salesforce/i18n/locale';
import CURRENCY from '@salesforce/i18n/currency';
import getSchedule from '@salesforce/apex/CommitmentController.getSchedule';
import generateNow from '@salesforce/apex/CommitmentController.generateNow';
import changeStatus from '@salesforce/apex/CommitmentController.changeStatus';
import fitEndDate from '@salesforce/apex/CommitmentController.fitEndDate';

import TITLE from '@salesforce/label/c.Giving_SchedulePreview_Title';
import GENERATE_NOW from '@salesforce/label/c.Giving_SchedulePreview_GenerateNow';
import COLUMN_SEQUENCE from '@salesforce/label/c.Giving_Receipt_ColumnNumber';
import COLUMN_DUE_DATE from '@salesforce/label/c.Giving_SchedulePreview_ColumnDueDate';
import COLUMN_AMOUNT from '@salesforce/label/c.Giving_SchedulePreview_ColumnAmount';
import COLUMN_PAID from '@salesforce/label/c.Giving_SchedulePreview_ColumnPaid';
import COLUMN_STATUS from '@salesforce/label/c.Core_ImportRow_StatusLabel';
import TOTAL from '@salesforce/label/c.Giving_SchedulePreview_Total';
import ACTION_PAUSE from '@salesforce/label/c.Giving_Commitment_ActionPause';
import ACTION_RESUME from '@salesforce/label/c.Giving_Commitment_ActionResume';
import ACTION_CANCEL from '@salesforce/label/c.Giving_Commitment_ActionCancel';
import ACTION_COMPLETE from '@salesforce/label/c.Giving_Commitment_ActionComplete';
import CANCEL_TITLE from '@salesforce/label/c.Giving_Commitment_CancelConfirmTitle';
import KEEP_IT from '@salesforce/label/c.Core_Find_DeleteConfirmCancel';
import EMPTY_HEADING from '@salesforce/label/c.Giving_SchedulePreview_EmptyHeading';
import BarnConfirmModal from 'c/barnConfirmModal';
import { bodyMessage } from 'c/findCsv';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

/** Each payment status in the suite's status vocabulary (c/barnStatus). */
const TONE_BY_STATUS = {
  Paid: 'success',
  'Partially paid': 'warning',
  Overdue: 'overdue',
  Skipped: 'skipped'
};
const SETTLED_STATUSES = ['Paid', 'Partially paid', 'Skipped'];

/**
 * The payment schedule of a commitment, shown on the commitment record page: what is due,
 * when, what has been paid, and where each payment stands. When a commitment has no
 * schedule yet, it offers to generate one. When a pledge's End Date leaves planned payments
 * out, the last payment on or before it carries the rest of the total; a warning says how
 * much and offers Move End Date or Edit Pledge.
 */
export default class CommitmentSchedulePreview extends NavigationMixin(LightningElement) {
  helpReady = isHelpLoaded('Giving');

  @api recordId;

  installments = [];
  expectedTotal;
  commitmentStatus;
  canChange = false;
  canGenerate = false;
  endDateShortfall = 0;
  plannedEndDate;
  loading = true;
  errorMessage;
  noticeMessage;

  labels = {
    title: TITLE,
    emptyHeading: EMPTY_HEADING,
    get empty() {
      return helpText('Giving', 'Giving_SchedulePreview_Empty');
    },
    generateNow: GENERATE_NOW,
    sequence: COLUMN_SEQUENCE,
    dueDate: COLUMN_DUE_DATE,
    amount: COLUMN_AMOUNT,
    paid: COLUMN_PAID,
    status: COLUMN_STATUS,
    total: TOTAL,
    pause: ACTION_PAUSE,
    resume: ACTION_RESUME,
    cancel: ACTION_CANCEL,
    complete: ACTION_COMPLETE,
    get fitEndDate() {
      return helpText('Giving', 'Giving_SchedulePreview_FitEndDate');
    },
    get editPledge() {
      return helpText('Giving', 'Giving_SchedulePreview_EditPledge');
    }
  };

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Giving').then(() => {
        this.helpReady = true;
      });
    }
    this.load();
  }

  get hasInstallments() {
    return this.installments.length > 0;
  }

  get isEmpty() {
    return !this.loading && !this.errorMessage && this.installments.length === 0;
  }

  /** Pause is offered on an active commitment, resume on a paused one, never both. */
  get canPause() {
    return this.commitmentStatus === 'Active';
  }

  get canResume() {
    return this.commitmentStatus === 'Paused';
  }

  /** Cancelling and completing both end a commitment, so neither is offered on an ended one. */
  get canEnd() {
    return this.commitmentStatus === 'Active' || this.commitmentStatus === 'Paused';
  }

  /** A person who may only read the commitment is offered no change at all. */
  get hasActions() {
    return this.canChange && (this.canPause || this.canResume || this.canEnd);
  }

  /** The warning when the End Date leaves planned payments out, else undefined. */
  get endDateMessage() {
    if (!(Number(this.endDateShortfall) > 0) || !this.plannedEndDate) {
      return undefined;
    }
    const [year, month, day] = String(this.plannedEndDate).split('-').map(Number);
    const date = new Intl.DateTimeFormat(LOCALE, {
      year: 'numeric',
      month: 'short',
      day: 'numeric',
      timeZone: 'UTC'
    }).format(new Date(Date.UTC(year, month - 1, day)));
    const money = new Intl.NumberFormat(LOCALE, { style: 'currency', currency: CURRENCY }).format(
      Number(this.endDateShortfall)
    );
    return helpText('Giving', 'Giving_SchedulePreview_EndDateShort', money, date);
  }

  /** Moves the End Date to the last planned payment, so the payments are spread as planned. */
  async handleFitEndDate() {
    this.loading = true;
    this.errorMessage = undefined;
    this.noticeMessage = undefined;
    try {
      this.absorb(await fitEndDate({ commitmentId: this.recordId }));
      this.noticeMessage = helpText('Giving', 'Giving_SchedulePreview_EndDateMoved');
      notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
    } catch (error) {
      this.errorMessage = bodyMessage(
        error,
        helpText('Giving', 'Giving_SchedulePreview_LoadError')
      );
    } finally {
      this.loading = false;
    }
  }

  /** Opens the pledge's edit form, to change the number of payments, the amount or the dates. */
  handleEditPledge() {
    this[NavigationMixin.Navigate]({
      type: 'standard__recordPage',
      attributes: { recordId: this.recordId, actionName: 'edit' }
    });
  }

  async load() {
    this.loading = true;
    this.errorMessage = undefined;
    try {
      this.absorb(await getSchedule({ commitmentId: this.recordId }));
    } catch (error) {
      this.installments = [];
      this.errorMessage = bodyMessage(
        error,
        helpText('Giving', 'Giving_SchedulePreview_LoadError')
      );
    } finally {
      this.loading = false;
    }
  }

  async handleGenerate() {
    this.loading = true;
    this.errorMessage = undefined;
    this.noticeMessage = undefined;
    try {
      this.absorb(await generateNow({ commitmentId: this.recordId }));
      this.noticeMessage = helpText('Giving', 'Giving_SchedulePreview_Generated');
    } catch (error) {
      this.errorMessage = bodyMessage(
        error,
        helpText('Giving', 'Giving_SchedulePreview_GenerateError')
      );
    } finally {
      this.loading = false;
    }
  }

  /** Pause, resume or complete, named by the button that was pressed. */
  handleStatusChange(event) {
    return this.changeStatus(event.target.dataset.action);
  }

  /** The payments a cancel marks Skipped: nothing paid on them yet. */
  get unpaidCount() {
    return this.installments.filter(
      (row) => !SETTLED_STATUSES.includes(row.status) && !(Number(row.paidAmount) > 0)
    ).length;
  }

  /** Cancelling skips every unpaid payment, so it is asked about first (people-giving-2). */
  async handleCancel() {
    const confirmed = await BarnConfirmModal.open({
      size: 'small',
      label: CANCEL_TITLE,
      message: helpText('Giving', 'Giving_SchedulePreview_CancelMessage', String(this.unpaidCount)),
      cancelLabel: KEEP_IT,
      confirmLabel: ACTION_CANCEL,
      confirmVariant: 'destructive-text'
    });
    if (confirmed === true) {
      await this.changeStatus('cancel');
    }
  }

  async changeStatus(action) {
    this.loading = true;
    this.errorMessage = undefined;
    this.noticeMessage = undefined;
    try {
      this.absorb(await changeStatus({ commitmentId: this.recordId, action }));
      this.noticeMessage = helpText('Giving', 'Giving_Commitment_StatusChanged');
    } catch (error) {
      this.errorMessage = bodyMessage(
        error,
        helpText('Giving', 'Giving_SchedulePreview_LoadError')
      );
    } finally {
      this.loading = false;
    }
  }

  absorb(schedule) {
    this.installments = this.decorate(schedule);
    this.expectedTotal = schedule ? schedule.expectedTotal : undefined;
    this.commitmentStatus = schedule ? schedule.commitmentStatus : undefined;
    this.canChange = Boolean(schedule && schedule.canChange);
    this.canGenerate = Boolean(schedule && schedule.canGenerate);
    this.endDateShortfall = schedule ? schedule.endDateShortfall : 0;
    this.plannedEndDate = schedule ? schedule.plannedEndDate : undefined;
  }

  /** Adds the tone each status wears, so the template stays free of logic. */
  decorate(schedule) {
    const rows = schedule && schedule.installments ? schedule.installments : [];
    return rows.map((row) => ({
      ...row,
      key: row.recordId || `preview-${row.sequence}`,
      tone: TONE_BY_STATUS[row.status] || 'neutral'
    }));
  }
}
