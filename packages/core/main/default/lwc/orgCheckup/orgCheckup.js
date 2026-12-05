import { LightningElement } from 'lwc';
import getLastRun from '@salesforce/apex/HealthCheckController.getLastRun';
import TITLE from '@salesforce/label/c.Core_HealthCheck_OrgCheckupTitle';
import RUN_HEALTH_CHECK from '@salesforce/label/c.Core_OrgOptimizer_RunHealthCheck';
import HEALTH_CHECK_NOT_RUN from '@salesforce/label/c.Core_OrgOptimizer_HealthCheckNotRunHeading';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

/**
 * The Org Checkup page (admin guide health-check.md): Health Check on a tab of its own. It never
 * runs on open: with a stored last run the panel shows that run with Run Again; without one the
 * page says Not Run Yet with Run Health Check. Reading needs no permission; only Manage BarnCRM
 * Settings fixes, checked by the panel's controller.
 */
export default class OrgCheckup extends LightningElement {
  helpReady = isHelpLoaded('Core');

  labels = {
    title: TITLE,
    runHealthCheck: RUN_HEALTH_CHECK,
    healthCheckNotRun: HEALTH_CHECK_NOT_RUN,
    get intro() {
      return helpText('Core', 'Core_OrgOptimizer_HealthCheckIntro');
    }
  };

  /** The stored last run, once read; undefined while reading. */
  lastRun;
  requested = false;

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
    this.readLastRun();
  }

  async readLastRun() {
    try {
      this.lastRun = await getLastRun();
    } catch {
      // The panel, once asked to run, reports what failed.
      this.lastRun = {};
    }
  }

  get loaded() {
    return this.lastRun !== undefined;
  }

  get hasLastRun() {
    return Boolean(this.lastRun && this.lastRun.ranAt);
  }

  /** The panel shows once asked to run, or straight away when a stored run is there to show. */
  get showPanel() {
    return this.requested || this.hasLastRun;
  }

  /** Until Run Health Check is pressed here, the panel shows the stored run, not a new one. */
  get lastResultFirst() {
    return !this.requested;
  }

  handleRun() {
    this.requested = true;
  }
}
