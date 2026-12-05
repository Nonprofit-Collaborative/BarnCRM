import { LightningElement, api, wire } from 'lwc';
import { getRecord, notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import Toast from 'lightning/toast';
import FORM_FACTOR from '@salesforce/client/formFactor';

import CONTROL_TOTAL from '@salesforce/schema/Gift_Batch__c.Control_Total__c';
import STATUS from '@salesforce/schema/Gift_Batch__c.Status__c';
import FUND_OBJECT from '@salesforce/schema/Fund__c';
import APPEAL_OBJECT from '@salesforce/schema/Appeal__c';

import getBatch from '@salesforce/apex/GiftBatchController.getBatch';
import saveLines from '@salesforce/apex/GiftBatchController.saveLines';
import postBatch from '@salesforce/apex/GiftBatchController.postBatch';
import getPaymentChoices from '@salesforce/apex/GiftBatchController.getPaymentChoices';
import columnPays from '@salesforce/label/c.Giving_GiftBatch_ColumnPays';
import paysNone from '@salesforce/label/c.Giving_GiftEntryPays_None';
import paysNoLongerOpen from '@salesforce/label/c.Giving_GiftEntryPays_NoLongerOpen';

import title from '@salesforce/label/c.Giving_GiftBatch_Title';
import controlTotalLabel from '@salesforce/label/c.Giving_GiftBatch_ControlTotalLabel';
import enteredLabel from '@salesforce/label/c.Giving_GiftBatch_EnteredLabel';
import columnLine from '@salesforce/label/c.Giving_GiftBatch_ColumnLine';
import columnDonor from '@salesforce/label/c.Giving_GiftBatch_ColumnDonor';
import columnAmount from '@salesforce/label/c.Giving_AskPipeline_FieldAmount';
import columnReference from '@salesforce/label/c.Giving_GiftBatch_ColumnReference';
import columnDate from '@salesforce/label/c.Core_ImportNewField_TypeDate';
import columnMethod from '@salesforce/label/c.Giving_QuickGiftEntry_TypeLabel';
import columnFund from '@salesforce/label/c.Giving_GiftBatch_ColumnFund';
import columnAppeal from '@salesforce/label/c.Giving_QuickGiftEntry_AppealLabel';
import columnGift from '@salesforce/label/c.Giving_Section_Gift';
import fromBatch from '@salesforce/label/c.Giving_GiftBatch_FromBatch';
import person from '@salesforce/label/c.Core_Section_Person';
import organization from '@salesforce/label/c.Core_Settings_NavGroup_Organization';
import donorPlaceholder from '@salesforce/label/c.Core_HouseholdPanel_AddExistingPlaceholder';
import removeLine from '@salesforce/label/c.Giving_GiftBatch_RemoveLine';
import cellLabel from '@salesforce/label/c.Giving_GiftBatch_CellLabel';
import donorKind from '@salesforce/label/c.Giving_GiftBatch_DonorKind';
import addLine from '@salesforce/label/c.Giving_GiftBatch_AddLine';
import saveButton from '@salesforce/label/c.Core_Kit_Save';
import postButton from '@salesforce/label/c.Giving_GiftBatch_Post';
import working from '@salesforce/label/c.Core_EraseAction_Working';
import noLines from '@salesforce/label/c.Giving_GiftBatch_NoLines';
import unsaved from '@salesforce/label/c.Core_Shared_UnsavedChanges';
import newPerson from '@salesforce/label/c.Giving_QuickGiftEntry_NewPerson';
import HouseholdAddMemberModal from 'c/householdAddMemberModal';
import { iconFor } from 'c/barnIcons';
import { bodyMessage as messageOf } from 'c/findCsv';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

const FIELDS = [CONTROL_TOTAL, STATUS];
const PERSON = 'person';
const ORGANIZATION = 'organization';
/**
 * Secondary fields under each name in the donor pickers (people-giving-1): email and city for
 * a person, city for an organization, so two people with one name are told apart.
 */
const CONTACT_DISPLAY_INFO = { additionalFields: ['Email', 'MailingCity'] };
const PERSON_ACCOUNT_DISPLAY_INFO = { additionalFields: ['PersonEmail', 'BillingCity'] };
const ORGANIZATION_DISPLAY_INFO = { additionalFields: ['BillingCity'] };
/** How long typing has to pause before the payments of the lines changed are looked up. */
const PAYMENT_LOOKUP_DELAY_MS = 300;

let nextKey = 0;

/**
 * Gift batch entry: the grid of lines on a gift batch record page, the running total
 * against the deposit slip, and posting. The batch's own fields are edited on the page above;
 * this component reloads whenever they change, so the totals always compare against the
 * control total the page shows.
 */
export default class GiftBatchEntry extends LightningElement {
  helpReady = isHelpLoaded('Giving');

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Giving').then(() => {
        this.helpReady = true;
      });
    }
  }

  @api recordId;

  labels = {
    title,
    newPerson,
    controlTotalLabel,
    enteredLabel,
    get createdNote() {
      return helpText('Giving', 'Giving_GiftBatch_CreatedNote');
    },
    get noAccess() {
      return helpText('Giving', 'Giving_GiftBatch_ErrorNoAccess');
    },
    columnLine,
    columnDonor,
    columnAmount,
    columnReference,
    columnDate,
    columnMethod,
    columnFund,
    columnAppeal,
    columnPays,
    columnGift,
    get fromBatchHelp() {
      return helpText('Giving', 'Giving_GiftBatch_FromBatchHelp');
    },
    get paysErrorLoad() {
      return helpText('Giving', 'Giving_GiftEntryPays_ErrorLoad');
    },
    donorPlaceholder,
    addLine,
    saveButton,
    postButton,
    working,
    noLines,
    get noLinesHelp() {
      return helpText('Giving', 'Giving_GiftBatch_NoLinesHelp');
    },
    unsaved,
    get useComputer() {
      return helpText('Giving', 'Giving_GiftBatch_UseComputer');
    }
  };

  icons = { batch: iconFor('Gift_Batch__c') };
  fundObject = FUND_OBJECT.objectApiName;
  appealObject = APPEAL_OBJECT.objectApiName;

  batch;
  lines = [];
  removedIds = [];
  lineErrors = {};
  formError;
  dirty = false;
  busy = false;
  /** Each line's payment choices, by line key, as the controller last described them. */
  paymentsByKey = {};
  paymentLoadFailed = false;
  pendingPaymentKeys = new Set();
  paymentTimer;

  disconnectedCallback() {
    clearTimeout(this.paymentTimer);
  }

  @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
  wiredBatch({ data }) {
    if (data) {
      this.load();
    }
  }

  async load() {
    try {
      const view = await getBatch({ batchId: this.recordId });
      this.batch = view;
      if (!this.dirty) {
        this.lines = view.lines.map((line) => this.toLocal(line));
        this.removedIds = [];
        this.lookUpAllPayments();
      }
    } catch (error) {
      this.formError = messageOf(error, helpText('Giving', 'Giving_GiftBatch_ErrorLoadBatch'));
    }
  }

  /**
   * A saved line keeps the payment it was saved with, None included: nothing is chosen for it
   * in advance again, because the person may already have looked at it.
   */
  toLocal(line) {
    return {
      ...line,
      key: line.id || `new-${nextKey++}`,
      kind: line.donorAccountId && !line.donorContactId ? ORGANIZATION : PERSON,
      installmentId: line.installmentId || '',
      paymentPicked: Boolean(line.id)
    };
  }

  /** Every line with a donor, once the grid is open and may be typed into. */
  lookUpAllPayments() {
    if (!this.editable) {
      return;
    }
    this.lines.forEach((line) => this.pendingPaymentKeys.add(line.key));
    this.lookUpPayments();
  }

  /** Waits for typing to pause, then looks up the payments of every line changed meanwhile. */
  schedulePaymentLookup(line) {
    this.pendingPaymentKeys.add(line.key);
    clearTimeout(this.paymentTimer);
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    this.paymentTimer = setTimeout(() => {
      this.lookUpPayments();
    }, PAYMENT_LOOKUP_DELAY_MS);
  }

  async lookUpPayments() {
    const keys = [...this.pendingPaymentKeys];
    this.pendingPaymentKeys = new Set();
    const wanted = this.lines.filter(
      (line) => keys.includes(line.key) && (line.donorContactId || line.donorAccountId)
    );
    keys.forEach((key) => {
      if (!wanted.some((line) => line.key === key)) {
        delete this.paymentsByKey[key];
      }
    });
    this.paymentsByKey = { ...this.paymentsByKey };
    if (wanted.length === 0) {
      return;
    }
    try {
      const answers = await getPaymentChoices({
        batchId: this.recordId,
        linesJson: JSON.stringify(
          wanted.map((line) => ({
            key: line.key,
            donorContactId: line.donorContactId || null,
            donorAccountId: line.donorAccountId || null,
            amount: line.amount ?? null,
            giftDate: line.giftDate || null
          }))
        )
      });
      this.paymentLoadFailed = false;
      const byKey = { ...this.paymentsByKey };
      (answers || []).forEach((answer) => {
        byKey[answer.key] = answer;
        const line = this.lines.find((candidate) => candidate.key === answer.key);
        if (line) {
          this.applyPaymentChoices(line, answer);
        }
      });
      this.paymentsByKey = byKey;
      this.lines = [...this.lines];
    } catch {
      // The controller logged the cause; the lines can still post as gifts on their own.
      this.paymentLoadFailed = true;
    }
  }

  /**
   * Never applies a payment unseen: a line keeps what it was saved with or what the
   * person chose; otherwise a payment is chosen only when it is the only suggestion.
   */
  applyPaymentChoices(line, answer) {
    if (line.paymentPicked) {
      return;
    }
    line.installmentId = answer.suggestedId || '';
  }

  get loaded() {
    return Boolean(this.batch);
  }

  get posted() {
    return this.loaded && this.batch.posted;
  }

  /** Open, and this person may change it: someone who can only read it gets no buttons. */
  get editable() {
    return this.loaded && !this.batch.posted && this.batch.canEdit === true;
  }

  get locked() {
    return !this.editable;
  }

  get readOnly() {
    return this.loaded && !this.batch.posted && this.batch.canEdit !== true;
  }

  get hasLines() {
    return this.lines.length > 0;
  }

  get enteredTotal() {
    return this.lines.reduce((sum, line) => sum + (Number(line.amount) || 0), 0);
  }

  get controlTotal() {
    return this.batch?.controlTotal;
  }

  /** The balance, said in words, so it never depends on colour alone. */
  get balanceText() {
    if (this.controlTotal === null || this.controlTotal === undefined) {
      return helpText('Giving', 'Giving_GiftBatch_ErrorNoControlTotal');
    }
    const gap = Math.round((this.controlTotal - this.enteredTotal) * 100) / 100;
    if (gap === 0) {
      // An empty batch with a zero control total is not a success: there is nothing to create.
      return this.hasLines
        ? helpText('Giving', 'Giving_GiftBatch_Balanced')
        : helpText('Giving', 'Giving_GiftBatch_ErrorNoRows');
    }
    const amount = Math.abs(gap).toFixed(2);
    return gap > 0
      ? helpText('Giving', 'Giving_GiftBatch_ErrorShortOfControlTotal', amount)
      : helpText('Giving', 'Giving_GiftBatch_ErrorOverControlTotal', amount);
  }

  get isBalanced() {
    return this.balanceText === helpText('Giving', 'Giving_GiftBatch_Balanced');
  }

  /**
   * Balanced is done; an empty batch is neutral; anything else is something to check before
   * the gifts are created.
   */
  get balanceVariant() {
    if (this.isBalanced) {
      return 'success';
    }
    return this.balanceText === helpText('Giving', 'Giving_GiftBatch_ErrorNoRows')
      ? 'info'
      : 'warning';
  }

  get personDisplayInfo() {
    return this.batch?.hasPersonAccounts ? PERSON_ACCOUNT_DISPLAY_INFO : CONTACT_DISPLAY_INFO;
  }

  get organizationDisplayInfo() {
    return ORGANIZATION_DISPLAY_INFO;
  }

  get postDisabled() {
    return this.busy || !this.isBalanced || !this.hasLines;
  }

  get methodOptions() {
    const options = (this.batch?.paymentMethods || []).map((option) => ({ ...option }));
    return [{ label: fromBatch, value: '' }, ...options];
  }

  get kindOptions() {
    return [
      { label: person, value: PERSON },
      { label: organization, value: ORGANIZATION }
    ];
  }

  /** The grid is ten columns wide, so a phone gets a note that a computer is easier. */
  get isPhone() {
    return FORM_FACTOR === 'Small';
  }

  get showKind() {
    return this.loaded && !this.batch.hasPersonAccounts;
  }

  get offerNewPerson() {
    return this.showKind && !this.locked;
  }

  /** What each row of the grid draws. */
  get rows() {
    return this.lines.map((line, index) => ({
      ...line,
      number: index + 1,
      isPerson: line.kind === PERSON,
      donorObject: line.kind === PERSON && !this.batch?.hasPersonAccounts ? 'Contact' : 'Account',
      donorId:
        line.kind === PERSON && !this.batch?.hasPersonAccounts
          ? line.donorContactId
          : line.donorAccountId,
      methodValue: line.paymentMethod || '',
      giftUrl: line.giftId ? `/lightning/r/${line.giftId}/view` : null,
      errors: (this.lineErrors[line.id] || []).join(' '),
      hasErrors: Boolean(this.lineErrors[line.id]),
      cellLabels: this.cellLabelsFor(index + 1),
      ...this.paysFor(line)
    }));
  }

  /**
   * The Pays cell of one line: None first, the donor's payments, and a payment the line names
   * that is no longer offered, kept and said so, because quietly dropping it would turn a
   * pledge payment into a gift on its own. Posting refuses that line until it is chosen again.
   */
  paysFor(line) {
    const answer = this.paymentsByKey[line.key];
    const choices = answer ? answer.choices || [] : [];
    const options = [
      { label: paysNone, value: '' },
      ...choices.map((choice) => ({ label: choice.label, value: choice.value }))
    ];
    if (line.installmentId && !choices.some((choice) => choice.value === line.installmentId)) {
      options.push({ label: paysNoLongerOpen, value: line.installmentId });
    }
    let paysNote = '';
    if (
      !line.paymentPicked &&
      answer &&
      answer.suggestedId &&
      line.installmentId === answer.suggestedId
    ) {
      paysNote = helpText('Giving', 'Giving_GiftEntryPays_OneSuggested');
    } else if (!line.paymentPicked && answer && answer.suggestedCount > 1) {
      paysNote = helpText('Giving', 'Giving_GiftEntryPays_SeveralSuggested').replace(
        '{0}',
        answer.suggestedCount
      );
    }
    return {
      showPays: options.length > 1 && !line.giftId,
      payOptions: options,
      payValue: line.installmentId || '',
      paysNote
    };
  }

  /**
   * Every row repeats the same inputs, so each hidden label carries the line number: a
   * screen reader then says "Amount, line 3" rather than "Amount" nine times over.
   */
  cellLabelsFor(number) {
    const label = (column) => cellLabel.replace('{0}', column).replace('{1}', number);
    return {
      kind: label(donorKind),
      donor: label(columnDonor),
      amount: label(columnAmount),
      reference: label(columnReference),
      date: label(columnDate),
      method: label(columnMethod),
      fund: label(columnFund),
      appeal: label(columnAppeal),
      pays: label(columnPays),
      remove: removeLine.replace('{0}', number)
    };
  }

  lineFor(event) {
    const key = event.target.dataset.key;
    return this.lines.find((line) => line.key === key);
  }

  change(event, apply) {
    const line = this.lineFor(event);
    if (!line) {
      return;
    }
    apply(line, event.detail);
    this.lines = [...this.lines];
    this.dirty = true;
  }

  handleKind(event) {
    this.change(event, (line, detail) => {
      line.kind = detail.value;
      line.donorContactId = null;
      line.donorAccountId = null;
      this.forgetPayment(line);
    });
  }

  handleDonor(event) {
    this.change(event, (line, detail) => {
      const id = detail.recordId || null;
      if (line.kind === PERSON && !this.batch.hasPersonAccounts) {
        line.donorContactId = id;
        line.donorAccountId = null;
      } else {
        line.donorAccountId = id;
        line.donorContactId = null;
      }
      this.forgetPayment(line);
    });
  }

  /**
   * New Person on a line (people-giving-13): a window creates the person and puts them on the
   * line, so a first-time donor's check does not mean leaving the batch. Offered only where
   * people are contacts, because the window creates a contact.
   */
  async handleNewPerson(event) {
    const key = event.currentTarget.dataset.key;
    const created = await HouseholdAddMemberModal.open({
      label: newPerson,
      size: 'small',
      mode: 'person'
    });
    const line = this.lines.find((candidate) => candidate.key === key);
    if (!created || !created.id || !line) {
      return;
    }
    line.donorContactId = created.id;
    line.donorAccountId = null;
    this.forgetPayment(line);
    this.lines = [...this.lines];
    this.dirty = true;
  }

  handleField(event) {
    const field = event.target.dataset.field;
    this.change(event, (line, detail) => {
      let value = detail.recordId !== undefined ? detail.recordId : detail.value;
      if (field === 'amount') {
        value = value === '' || value === null ? null : Number(value);
      }
      line[field] = value === '' ? null : value;
      if (field === 'amount' || field === 'giftDate') {
        this.schedulePaymentLookup(line);
      }
    });
  }

  handlePays(event) {
    this.change(event, (line, detail) => {
      line.installmentId = detail.value || '';
      line.paymentPicked = true;
    });
  }

  /** A new donor owes different payments: what the line named for the last one goes. */
  forgetPayment(line) {
    line.installmentId = '';
    line.paymentPicked = false;
    this.schedulePaymentLookup(line);
  }

  handleAdd() {
    this.lines = [...this.lines, this.toLocal({ id: null })];
    this.dirty = true;
  }

  handleRemove(event) {
    const line = this.lineFor(event);
    if (line?.id) {
      this.removedIds = [...this.removedIds, line.id];
    }
    this.lines = this.lines.filter((candidate) => candidate !== line);
    this.dirty = true;
  }

  async handleSave() {
    if (await this.save()) {
      this.toast(helpText('Giving', 'Giving_GiftBatch_Saved'), 'success');
    }
  }

  async save() {
    this.busy = true;
    this.formError = null;
    try {
      const view = await saveLines({
        batchId: this.recordId,
        // JSON text, read on the server with JSON.deserialize: a typed list of lines reached
        // the server empty in a namespaced org.
        linesJson: JSON.stringify(
          this.lines.map((line) => ({
            id: line.id || null,
            donorContactId: line.donorContactId || null,
            donorAccountId: line.donorAccountId || null,
            amount: line.amount ?? null,
            giftDate: line.giftDate || null,
            paymentMethod: line.paymentMethod || null,
            paymentReference: line.paymentReference || null,
            fundId: line.fundId || null,
            appealId: line.appealId || null,
            installmentId: line.installmentId || null
          }))
        ),
        removedLineIds: this.removedIds
      });
      this.batch = view;
      this.lines = view.lines.map((line) => this.toLocal(line));
      this.removedIds = [];
      this.dirty = false;
      this.paymentsByKey = {};
      this.lookUpAllPayments();
      return true;
    } catch (error) {
      this.formError = messageOf(error, helpText('Giving', 'Giving_GiftBatch_ErrorSaveRows'));
      return false;
    } finally {
      this.busy = false;
    }
  }

  async handlePost() {
    if (this.dirty && !(await this.save())) {
      return;
    }
    this.busy = true;
    this.lineErrors = {};
    try {
      const result = await postBatch({ batchId: this.recordId });
      if (!result.success) {
        this.formError = result.formError;
        const byLine = {};
        (result.lineErrors || []).forEach((error) => {
          byLine[error.lineId] = [...(byLine[error.lineId] || []), error.message];
        });
        this.lineErrors = byLine;
        return;
      }
      this.formError = null;
      this.toast(helpText('Giving', 'Giving_GiftBatch_CreatedToast', result.giftCount), 'success');
      await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
      await this.load();
    } catch (error) {
      this.formError = messageOf(error, helpText('Giving', 'Giving_GiftBatch_ErrorCreateFailed'));
    } finally {
      this.busy = false;
    }
  }

  toast(message, variant) {
    Toast.show({ label: message, variant }, this);
  }
}
