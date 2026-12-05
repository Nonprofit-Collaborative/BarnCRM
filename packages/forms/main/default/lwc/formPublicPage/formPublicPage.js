import { LightningElement, api } from 'lwc';
import LOCALE from '@salesforce/i18n/locale';
import getPage from '@salesforce/apex/FormPublicController.getPage';
import listPages from '@salesforce/apex/FormPublicController.listPages';
import { listView, nameTab, pageView, sitePageUrl } from 'c/formPublicPageModel';
import { HELP, LABELS, PAGE_TEXT, publicResultText } from 'c/formText';
import { isHelpLoaded, loadHelp } from 'c/barnHelpText';

/**
 * A module's public page for one of its records, such as an event, or its public list, on a
 * Salesforce Site (6 and 7), loaded by the
 * `FormsPublic` page through Lightning Out. The module decides what is published; this page
 * draws it, and, while registration is open, the record's form through `c-form-public` with the
 * record as the form's context, so the answers take the public intake and its spam checks.
 */
export default class FormPublicPage extends LightningElement {
  /** The record whose page is shown (the page's `record` parameter). */
  @api recordId;
  /** The kind of list shown when no record is named, such as `events` (the `list` parameter). */
  @api listKind;
  /** `done` or `cancelled` when the processor sends the person back from checkout. */
  @api payment;

  helpReady = isHelpLoaded(HELP);
  labels = LABELS;
  loading = true;
  page;
  list;
  missing = false;
  linkExpired = false;

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp(HELP).then(() => {
        this.helpReady = true;
      });
    }
    this.open();
  }

  async open() {
    this.loading = true;
    try {
      if (this.recordId) {
        const json = await getPage({ recordId: this.recordId });
        const page = json ? JSON.parse(json) : null;
        // A person's own link past its days: no page, and a kind note that it expired.
        this.linkExpired = Boolean(page && page.linkExpired);
        this.page = this.linkExpired ? null : page;
      } else if (this.listKind) {
        const json = await listPages({ kind: this.listKind });
        this.list = json ? JSON.parse(json) : null;
      }
    } catch {
      this.page = null;
      this.list = null;
    }
    this.missing = !this.page && !this.list;
    nameTab((this.page && this.page.title) || (this.list && this.list.title));
    this.loading = false;
  }

  joiner = (start, end) => PAGE_TEXT.timeRange(start, end);

  get view() {
    return this.page ? pageView(this.page, LOCALE, this.joiner) : null;
  }

  get listing() {
    return this.list ? listView(this.list, LOCALE, this.joiner, sitePageUrl) : null;
  }

  get listEmpty() {
    return Boolean(this.listing) && this.listing.items.length === 0;
  }

  get missingText() {
    return this.linkExpired ? publicResultText('LinkExpired') : PAGE_TEXT.missing;
  }

  get registerText() {
    return (this.page && this.page.formTitle) || PAGE_TEXT.register;
  }

  /** The notice shown on return from a processor's checkout, or null. */
  get paymentNotice() {
    if (this.payment === 'done') {
      return { variant: 'success', message: PAGE_TEXT.paymentDone };
    }
    if (this.payment === 'cancelled') {
      return { variant: 'info', message: PAGE_TEXT.paymentCancelled };
    }
    return null;
  }
}
