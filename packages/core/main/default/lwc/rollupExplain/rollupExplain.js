import { LightningElement, api } from 'lwc';
import explain from '@salesforce/apex/RollupExplainController.explain';
import TITLE from '@salesforce/label/c.Rollups_RollupEase_ExplainTitle';
import CALCULATE_NOW from '@salesforce/label/c.Rollups_RollupEase_ExplainCalculateNow';
import REFRESH from '@salesforce/label/c.Core_OrgOptimizer_Refresh';
import ROWS_HEADING from '@salesforce/label/c.Rollups_RollupEase_RowsHeading';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

/**
 * Explain These Totals (Rollup Builder ease of use U5): on a record page, each total a
 * BarnCRM rollup fills there, what it counts, how many records counted and were left out and
 * why, when it was last calculated, and links to the records read. Reads only; writes nothing.
 *
 * The card reads nothing until the person clicks Explain These Totals, since explaining a
 * household's totals takes many queries. An administrator's recalculation, the costliest part,
 * runs only on a second click (Recalculate Without Saving); Refresh then keeps it.
 */
export default class RollupExplain extends LightningElement {
  helpReady = isHelpLoaded('Rollups');

  @api recordId;

  labels = {
    title: TITLE,
    calculateNow: CALCULATE_NOW,
    get empty() {
      return helpText('Rollups', 'Core_RollupEase_ExplainEmpty');
    },
    get seen() {
      return helpText('Rollups', 'Core_RollupEase_ExplainSeen');
    },
    refresh: REFRESH,
    rowsHeading: ROWS_HEADING
  };

  explanations;
  /** How many more rollups were not explained, when the page load ran short of reads. */
  more;
  error;
  loading = false;
  /** Whether the person has asked for the totals to be explained. */
  requested = false;
  /** Whether the recalculation was asked for, so Refresh asks for it again. */
  calculateNow = false;
  /** Whether the person may ask for the recalculation (an administrator). */
  canCalculateNow = false;

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Rollups').then(() => {
        this.helpReady = true;
      });
    }
  }

  load() {
    this.requested = true;
    this.loading = true;
    this.error = undefined;
    return explain({ recordId: this.recordId, calculateNow: this.calculateNow })
      .then((result) => {
        this.canCalculateNow = Boolean(result && result.canCalculateNow);
        this.more = result && result.note;
        this.explanations = ((result && result.totals) || []).map((item) => ({
          ...item,
          heading: `${item.fieldLabel}: ${item.value}`,
          adminLine: item.calculatedNow
            ? helpText('Rollups', 'Core_RollupEase_ExplainAdmin').replace('{0}', item.calculatedNow)
            : undefined,
          rowList: ((item.rows && item.rows.rows) || []).map((row) => ({
            ...row,
            url: '/' + row.recordId,
            outcomeClass: row.counted ? 'slds-text-color_success' : 'slds-text-color_weak'
          }))
        }));
      })
      .catch((error) => {
        this.explanations = undefined;
        this.more = undefined;
        this.error =
          error && error.body && error.body.message
            ? error.body.message
            : helpText('Rollups', 'Core_Rollups_UnexpectedError');
      })
      .finally(() => {
        this.loading = false;
      });
  }

  handleExplain() {
    return this.load();
  }

  handleCalculateNow() {
    this.calculateNow = true;
    return this.load();
  }

  handleRefresh() {
    return this.load();
  }

  /** Before the first click: only the Explain These Totals button shows. */
  get notRequested() {
    return !this.requested;
  }

  /** The administrator's button, until the recalculation is shown. */
  get showCalculateNow() {
    return this.canCalculateNow && !this.calculateNow && this.hasExplanations;
  }

  get isEmpty() {
    return Array.isArray(this.explanations) && this.explanations.length === 0 && !this.more;
  }

  get hasExplanations() {
    return Array.isArray(this.explanations) && this.explanations.length > 0;
  }
}
