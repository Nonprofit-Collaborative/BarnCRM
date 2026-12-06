import { LightningElement, api, wire } from 'lwc';
import { RefreshEvent } from 'lightning/refresh';
import { MessageContext } from 'lightning/messageService';
import LOCALE from '@salesforce/i18n/locale';
import getLog from '@salesforce/apex/ServiceDeliveryLogController.getLog';
import save from '@salesforce/apex/ServiceDeliveryLogController.save';
import addCount from '@salesforce/apex/ServiceDeliveryLogController.addCount';
import COUNTED from '@salesforce/label/c.Programs_Log_Counted';
import COUNT_INPUT from '@salesforce/label/c.Programs_Log_CountInput';
import ADD_COUNT from '@salesforce/label/c.Programs_Log_AddCount';
import getSessionLog from '@salesforce/apex/ServiceDeliveryLogController.getSessionLog';
import saveSession from '@salesforce/apex/ServiceDeliveryLogController.saveSession';
import SESSION_OF from '@salesforce/label/c.Programs_Log_SessionOf';
import SESSION_COHORT from '@salesforce/label/c.Programs_Log_SessionCohort';
import SESSION_EVERYONE from '@salesforce/label/c.Programs_Log_SessionEveryone';

import TITLE from '@salesforce/label/c.Programs_Log_Title';
import SERVICE from '@salesforce/label/c.Programs_Log_Service';
import DATE from '@salesforce/label/c.Core_ImportNewField_TypeDate';
import ATTENDANCE from '@salesforce/label/c.Core_Shared_Attendance';
import QUANTITY from '@salesforce/label/c.Programs_Log_Quantity';
import NOT_RECORDED from '@salesforce/label/c.Programs_Log_NotRecorded';
import MARK_ALL_PRESENT from '@salesforce/label/c.Programs_Log_MarkAllPresent';
import SAVE from '@salesforce/label/c.Core_Kit_Save';
import ATTENDANCE_FOR from '@salesforce/label/c.Programs_Log_AttendanceFor';
import QUANTITY_FOR from '@salesforce/label/c.Programs_Log_QuantityFor';
import LOADING from '@salesforce/label/c.Core_AccessExplorer_Loading';
import UNSAVED_TITLE from '@salesforce/label/c.Programs_Log_UnsavedTitle';
import UNSAVED_CHANGES from '@salesforce/label/c.Core_Shared_UnsavedChanges';
import UNSAVED_ONE from '@salesforce/label/c.Core_Kit_UnsavedOne';
import UNSAVED_MANY from '@salesforce/label/c.Core_Kit_UnsavedMany';
import DISCARD from '@salesforce/label/c.Core_Kit_Discard';
import CONTINUE from '@salesforce/label/c.Core_DataManager_DeleteContinue';
import CANCEL from '@salesforce/label/c.Core_CmdtManager_CancelButton';

import {
  entriesToSave,
  format,
  formatIsoDate,
  isSessionObject,
  logRows,
  markAllPresent,
  sessionSummary,
  withAttendance,
  withQuantity
} from './logRows';
import { bodyMessage } from 'c/findCsv';
import BarnConfirmModal from 'c/barnConfirmModal';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';
import { stopRecordChanged, subscribeRecordChanged } from 'c/barnRecordChanged';

const SAVE_FIRST = 'save';
const DISCARD_CHANGES = 'discard';
/** This panel's name on the BarnCRM Record Changed channel. */
const SOURCE = 'serviceDeliveryLog';

/**
 * The Service Delivery Log panel on a program (P-02): for one active service and one day, the
 * attendance and quantity of everyone with an open enrollment, saved in one go. One person per
 * row on a desktop, one per card on a phone. Saves go through the delivery rules.
 * On a session page (P-11) the service and day are the session's, the cohort is listed,
 * and a Cancelled session shows what was recorded without the controls.
 */
export default class ServiceDeliveryLog extends LightningElement {
  helpReady = isHelpLoaded('Programs');

  @api recordId;
  @api objectApiName;

  @wire(MessageContext) messageContext;
  subscription;

  labels = {
    title: TITLE,
    service: SERVICE,
    date: DATE,
    attendance: ATTENDANCE,
    markAllPresent: MARK_ALL_PRESENT,
    save: SAVE,
    get noServices() {
      return helpText('Programs', 'Programs_Log_NoServices');
    },
    get empty() {
      return helpText('Programs', 'Programs_Log_Empty');
    },
    get moreThanShown() {
      return helpText('Programs', 'Programs_Log_MoreThanShown');
    },
    countInput: COUNT_INPUT,
    addCount: ADD_COUNT,
    get sessionCancelled() {
      return helpText('Programs', 'Programs_Log_SessionCancelled');
    },
    loading: LOADING
  };

  countDraft = '';
  log;
  drafts = {};
  busy = false;
  loading = true;
  errorMessage;
  resultMessage;

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Programs').then(() => {
        this.helpReady = true;
      });
    }
    this.load();
    // The Roster panel on the same program says when it enrolls someone or changes a stage,
    // so the list of people matches it without a page reload.
    this.subscription = subscribeRecordChanged(
      this.messageContext,
      () => this.recordId,
      SOURCE,
      () => this.reloadUnlessUnsaved()
    );
  }

  disconnectedCallback() {
    stopRecordChanged(this.subscription);
    this.subscription = null;
  }

  /**
   * Reads the same service and day again, keeping the chosen service and date. Skipped while
   * attendance is marked but not saved, so a reload never throws away work; the save reads the
   * fresh list anyway.
   */
  reloadUnlessUnsaved() {
    if (!this.log || this.unsavedCount > 0) {
      return undefined;
    }
    return this.load(this.log.serviceId, this.log.deliveryDate);
  }

  get isSession() {
    return isSessionObject(this.objectApiName);
  }

  load(serviceId, deliveryDate) {
    this.loading = true;
    const read = this.isSession
      ? getSessionLog({ sessionId: this.recordId })
      : getLog({ programId: this.recordId, serviceId, deliveryDate });
    return read
      .then((log) => {
        this.log = log;
        this.drafts = {};
      })
      .catch((error) => {
        this.errorMessage = bodyMessage(error, helpText('Programs', 'Programs_Fail_Log'));
      })
      .finally(() => {
        this.loading = false;
      });
  }

  get showSpinner() {
    return this.loading || this.busy;
  }

  get loaded() {
    return !!this.log;
  }

  get hasServices() {
    return this.loaded && this.log.services && this.log.services.length > 0;
  }

  get noServices() {
    return this.loaded && !this.hasServices;
  }

  get serviceOptions() {
    return (this.log && this.log.services ? this.log.services : []).map(({ label, value }) => ({
      label,
      value
    }));
  }

  get quantityLabel() {
    const service = (this.log.services || []).find((option) => option.value === this.log.serviceId);
    return format(QUANTITY, service && service.unit ? service.unit : '');
  }

  get rows() {
    return logRows(this.log, this.drafts, {
      notRecorded: NOT_RECORDED,
      attendanceFor: ATTENDANCE_FOR,
      quantityFor: QUANTITY_FOR
    });
  }

  get isEmpty() {
    return this.hasServices && this.rows.length === 0;
  }

  get canEdit() {
    return !!(this.log && this.log.canEdit);
  }

  get showHeader() {
    return this.canEdit && this.rows.length > 0;
  }

  get controlsDisabled() {
    return this.busy || this.loading;
  }

  get showCounts() {
    return !!(this.log && this.log.canSeeCounts);
  }

  get canCount() {
    return !!(this.log && this.log.canCount);
  }

  get countedText() {
    return format(COUNTED, this.log ? this.log.peopleCounted || 0 : 0);
  }

  get addCountDisabled() {
    return this.controlsDisabled || this.countDraft === '' || Number(this.countDraft) < 0;
  }

  handleCountChange(event) {
    this.resultMessage = undefined;
    this.countDraft = event.target.value;
  }

  handleAddCount() {
    const people = Math.floor(Number(this.countDraft));
    this.errorMessage = undefined;
    this.busy = true;
    return addCount({
      programId: this.recordId,
      serviceId: this.log.serviceId,
      deliveryDate: this.log.deliveryDate,
      people
    })
      .then((log) => {
        this.log = log;
        this.countDraft = '';
        this.resultMessage = format(helpText('Programs', 'Programs_Log_CountAdded'), people);
      })
      .catch((error) => {
        this.errorMessage = bodyMessage(error, helpText('Programs', 'Programs_Fail_Log'));
      })
      .finally(() => {
        this.busy = false;
      });
  }

  get moreThanShown() {
    return !!(this.log && this.log.moreThanShown);
  }

  /** On a program, the service and date to choose; on a session they are the session's. */
  get showPickers() {
    return this.hasServices && !this.isSession;
  }

  get session() {
    return sessionSummary(
      this.log,
      { sessionOf: SESSION_OF, cohort: SESSION_COHORT, everyone: SESSION_EVERYONE },
      LOCALE
    );
  }

  // ------------------------------------------------------------------------- choosing

  /** How many people have attendance marked but not saved. */
  get unsavedCount() {
    return entriesToSave(this.log, this.drafts).length;
  }

  /** "1 unsaved change" or "N unsaved changes" by the Save button, empty when all is saved. */
  get unsavedText() {
    const count = this.unsavedCount;
    if (count === 0) {
      return '';
    }
    return count === 1 ? UNSAVED_ONE : format(UNSAVED_MANY, count);
  }

  /**
   * Changing the service or date reloads the list, so unsaved attendance would be lost: ask
   * first (Save, Discard, or Cancel to stay). Resolves true when the change may go ahead.
   */
  async readyToReload() {
    if (this.unsavedCount === 0) {
      return true;
    }
    const service = (this.log.services || []).find((option) => option.value === this.log.serviceId);
    const answer = await BarnConfirmModal.open({
      size: 'small',
      label: UNSAVED_TITLE,
      message: format(
        helpText('Programs', 'Programs_Log_UnsavedAsk'),
        service ? service.label : '',
        formatIsoDate(this.log.deliveryDate, LOCALE)
      ),
      choices: [
        { label: SAVE, value: SAVE_FIRST },
        { label: DISCARD, value: DISCARD_CHANGES }
      ],
      choicesLabel: UNSAVED_CHANGES,
      choice: SAVE_FIRST,
      confirmLabel: CONTINUE,
      cancelLabel: CANCEL
    });
    if (!answer) {
      return false;
    }
    if (answer.choice === SAVE_FIRST) {
      await this.handleSave();
      return !this.errorMessage;
    }
    return true;
  }

  async handleServiceChange(event) {
    const picker = event.target;
    const serviceId = event.detail.value;
    this.resultMessage = undefined;
    if (!(await this.readyToReload())) {
      // Stay on the service whose attendance is still unsaved.
      picker.value = this.log.serviceId;
      return undefined;
    }
    this.errorMessage = undefined;
    return this.load(serviceId, this.log.deliveryDate);
  }

  async handleDateChange(event) {
    const picker = event.target;
    const value = picker.value;
    if (!value) {
      return undefined;
    }
    this.resultMessage = undefined;
    if (!(await this.readyToReload())) {
      picker.value = this.log.deliveryDate;
      return undefined;
    }
    this.errorMessage = undefined;
    return this.load(this.log.serviceId, value);
  }

  // ------------------------------------------------------------------------- recording

  handleAttendanceChange(event) {
    this.resultMessage = undefined;
    this.drafts = withAttendance(
      this.log,
      this.drafts,
      event.target.dataset.key,
      event.detail.value
    );
  }

  handleQuantityChange(event) {
    this.resultMessage = undefined;
    this.drafts = withQuantity(this.log, this.drafts, event.target.dataset.key, event.target.value);
  }

  handleMarkAllPresent() {
    this.resultMessage = undefined;
    this.drafts = markAllPresent(this.log, this.drafts);
  }

  handleSave() {
    const entries = entriesToSave(this.log, this.drafts);
    this.errorMessage = undefined;
    if (entries.length === 0) {
      this.resultMessage = helpText('Programs', 'Programs_Log_NothingToSave');
      return Promise.resolve();
    }
    this.busy = true;
    // JSON text: a namespaced org fills an Apex-class parameter with empty values.
    const entriesJson = JSON.stringify(entries);
    const write = this.isSession
      ? saveSession({ sessionId: this.recordId, entriesJson })
      : save({
          programId: this.recordId,
          serviceId: this.log.serviceId,
          deliveryDate: this.log.deliveryDate,
          entriesJson
        });
    return write
      .then((log) => {
        this.log = log;
        this.drafts = {};
        this.resultMessage =
          log.saved === 1
            ? helpText('Programs', 'Programs_Log_SavedOne')
            : format(helpText('Programs', 'Programs_Log_Saved'), log.saved);
        if (this.isSession) {
          // The session is now Held: the page's details show it.
          this.dispatchEvent(new RefreshEvent());
        }
      })
      .catch((error) => {
        this.errorMessage = bodyMessage(error, helpText('Programs', 'Programs_Fail_Log'));
      })
      .finally(() => {
        this.busy = false;
      });
  }
}
