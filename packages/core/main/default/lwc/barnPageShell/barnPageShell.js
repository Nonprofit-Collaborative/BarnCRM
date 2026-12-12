import { LightningElement, api } from 'lwc';
import ABOUT_THIS_TOOL from '@salesforce/label/c.Core_Kit_AboutThisTool';
import pageTemplate from './barnPageShell.html';
import embeddedTemplate from './barnPageShellEmbedded.html';

const STORAGE_PREFIX = 'barnPageShell.help.';

/**
 * The standard page for an admin tool: one header (icon, title-style title, a purpose line of 15
 * words or fewer, the primary action on the right), a collapsible "About This Tool" help region,
 * the body, and a footer for Back, Cancel and the primary action. One card level, so a tool
 * never puts a card inside a card.
 *
 * Slots: default (body), "actions" (header buttons), "help" (the long explanation), "footer",
 * and "figure" (an image beside the title in place of the icon, as Patch on the Home welcome).
 * The figure, the help region, the body and the footer show only when their slot has content; an
 * empty body is hidden and the header drops its joined style so it keeps its own rounded corners.
 *
 * On a Lightning App Page the platform already prints the page name above the component, so
 * pass `title-hidden`: the h1 stays for screen readers, the icon is left out (the platform header
 * has the page's own), and the header leads with the purpose.
 *
 * The help region opens on a person's first visit and is closed after that; with
 * `help-storage-key` set, their own open or closed choice is remembered in this browser. That is
 * a convenience, not a setting, so it uses browser storage and fails quietly without it.
 *
 * `status-message` is read out by screen readers (one polite live region per page).
 *
 * With `embedded`, a tool placed inside another tool's page draws as a section of that page (an
 * h2 title, the purpose, the actions, help, body and footer) with no card and no icon, so the
 * page keeps one card level.
 */
export default class BarnPageShell extends LightningElement {
  @api iconName;
  @api title;
  @api purpose;
  @api titleHidden = false;
  @api embedded = false;
  /** Defaults to "About This Tool". */
  @api helpLabel;
  /** Names this tool's remembered help state, for example "dataManager". */
  @api helpStorageKey;
  @api statusMessage;

  hasHelp = false;
  hasFooter = false;
  hasFigure = false;
  hasBody = false;
  helpOpen = true;

  connectedCallback() {
    const stored = this.readStored();
    if (stored === 'open' || stored === 'closed') {
      this.helpOpen = stored === 'open';
    } else {
      // First visit: open now, closed next time unless the person opens it again.
      this.helpOpen = true;
      this.writeStored('closed');
    }
  }

  render() {
    return this.embedded ? embeddedTemplate : pageTemplate;
  }

  get showIcon() {
    return Boolean(this.iconName) && !this.titleHidden;
  }

  get titleClass() {
    return this.titleHidden ? 'slds-assistive-text' : 'slds-page-header__title slds-truncate';
  }

  get helpHeading() {
    return this.helpLabel || ABOUT_THIS_TOOL;
  }

  get helpSectionClass() {
    const state = this.helpOpen ? ' slds-is-open' : '';
    const hidden = this.hasHelp ? '' : ' slds-hide';
    return `slds-section slds-var-m-horizontal_medium${state}${hidden}`;
  }

  get helpExpanded() {
    return this.helpOpen ? 'true' : 'false';
  }

  get helpCollapsed() {
    return !this.helpOpen;
  }

  get helpIcon() {
    return this.helpOpen ? 'utility:chevrondown' : 'utility:chevronright';
  }

  get figureClass() {
    return this.hasFigure ? 'slds-media__figure' : 'slds-hide';
  }

  get headerClass() {
    // Joined to the body below only when the body shows; alone, the header keeps its own corners.
    return this.hasBody ? 'slds-page-header slds-page-header_joined' : 'slds-page-header';
  }

  get bodyClass() {
    return this.hasBody ? 'slds-card__body slds-card__body_inner' : 'slds-hide';
  }

  get footerClass() {
    return this.hasFooter ? 'slds-card__footer slds-text-align_left' : 'slds-hide';
  }

  handleToggleHelp() {
    this.helpOpen = !this.helpOpen;
    this.writeStored(this.helpOpen ? 'open' : 'closed');
  }

  handleHelpSlotChange(event) {
    this.hasHelp = event.target.assignedNodes().length > 0;
  }

  handleFigureSlotChange(event) {
    this.hasFigure = event.target.assignedNodes().length > 0;
  }

  handleBodySlotChange(event) {
    this.hasBody = event.target.assignedNodes().length > 0;
  }

  handleFooterSlotChange(event) {
    this.hasFooter = event.target.assignedNodes().length > 0;
  }

  readStored() {
    if (!this.helpStorageKey) {
      return null;
    }
    try {
      return window.localStorage.getItem(STORAGE_PREFIX + this.helpStorageKey);
    } catch {
      return null;
    }
  }

  writeStored(value) {
    if (!this.helpStorageKey) {
      return;
    }
    try {
      window.localStorage.setItem(STORAGE_PREFIX + this.helpStorageKey, value);
    } catch {
      // Storage blocked or full: the help simply opens as on a first visit.
    }
  }
}
