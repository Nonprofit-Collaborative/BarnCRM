import { LightningElement, api } from 'lwc';
import INPUT_LABEL from '@salesforce/label/c.Core_SettingsSearch_InputLabel';
import PLACEHOLDER from '@salesforce/label/c.Core_SettingsSearch_InputLabel';
import RESULTS_HEADING from '@salesforce/label/c.Core_SettingsSearch_ResultsHeading';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';
import { matchSettings } from './settingsMatch';

export default class SettingsSearch extends LightningElement {
  helpReady = isHelpLoaded('Core');

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
  }

  labels = {
    inputLabel: INPUT_LABEL,
    placeholder: PLACEHOLDER,
    resultsHeading: RESULTS_HEADING,
    get noResults() {
      return helpText('Core', 'Core_SettingsSearch_NoResultsMessage');
    },
    get onlyHidden() {
      return helpText('Core', 'Core_SettingsSearch_OnlyHiddenMessage');
    }
  };

  /**
   * Every row the console holds (`{ id, key, label, helpLine, description, section, box, hidden,
   * waitsOn }`), searched here with no server call. A row the console hides now by its Shown
   * When (`hidden`) is never offered as a link, so a result never lands on a row that is not on
   * the page; it comes back once the row shows.
   */
  @api rows = [];

  term = '';

  get matches() {
    return matchSettings(this.rows, this.term);
  }

  /** The hits for rows on the page now. */
  get shownResults() {
    return this.matches.filter((hit) => !hit.hidden);
  }

  /** The hits for rows hidden now, each with what it waits on ("Shows when ... is on"). */
  get hiddenResults() {
    return this.matches.filter((hit) => hit.hidden);
  }

  get hasResults() {
    return this.shownResults.length > 0;
  }

  /** Every hit is a row hidden by its Shown When: say so, and name what each waits on. */
  get showOnlyHidden() {
    return this.shownResults.length === 0 && this.hiddenResults.length > 0;
  }

  get showNoResults() {
    return this.term.trim() !== '' && this.matches.length === 0;
  }

  handleInput(event) {
    this.term = event.target.value || '';
  }

  /** Tells the console which page to open and which row (its id) to go to. */
  handleSelect(event) {
    const section = event.currentTarget.dataset.section;
    const key = event.currentTarget.dataset.key;
    this.dispatchEvent(new CustomEvent('settingselect', { detail: { section, key } }));
  }
}
