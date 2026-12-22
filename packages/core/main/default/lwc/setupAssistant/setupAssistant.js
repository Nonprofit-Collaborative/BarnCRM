import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { registerRefreshHandler, unregisterRefreshHandler } from 'lightning/refresh';
import getSettingsLink from '@salesforce/apex/SettingsController.getSettingsLink';
import getState from '@salesforce/apex/SetupAssistantController.getState';
import completeStep from '@salesforce/apex/SetupAssistantController.completeStep';
import skipStep from '@salesforce/apex/SetupAssistantController.skipStep';
import resetSetup from '@salesforce/apex/SetupAssistantController.reset';
import startBarnCRM from '@salesforce/apex/SetupAssistantController.startBarnCRM';
import checkSettingsSave from '@salesforce/apex/SetupAssistantController.checkSettingsSave';
import saveStepValues from '@salesforce/apex/SetupAssistantController.saveStepValues';
import assignAccess from '@salesforce/apex/SetupAssistantController.assignAccess';

import HEADING from '@salesforce/label/c.Core_SetupAssistant_Heading';
import DONE_BADGE from '@salesforce/label/c.Core_SetupAssistant_DoneBadge';
import TODO_BADGE from '@salesforce/label/c.Core_SetupAssistant_ToDoBadge';
import SKIPPED_BADGE from '@salesforce/label/c.Core_SetupAssistant_SkippedBadge';
import NEXT from '@salesforce/label/c.Core_Import_NextButton';
import SKIP from '@salesforce/label/c.Core_SetupAssistant_SkipButton';
import FINISH from '@salesforce/label/c.Core_SetupAssistant_FinishButton';
import COMPLETE_HEADING from '@salesforce/label/c.Core_SetupAssistant_CompleteHeading';
import ELAPSED from '@salesforce/label/c.Core_SetupAssistant_ElapsedLabel';
import REOPEN from '@salesforce/label/c.Core_SetupAssistant_ReopenButton';
import USER_LABEL from '@salesforce/label/c.Core_Section_Person';
import ROLE_LABEL from '@salesforce/label/c.Core_Access_RoleLabel';
import GIVE_ACCESS from '@salesforce/label/c.Core_Access_AddButton';
import CREATE_USER from '@salesforce/label/c.Core_Access_CreateUserLink';
import AUTOMATIC_ACCESS from '@salesforce/label/c.Core_Access_AutomaticAccessLink';
import LOAD_SAMPLE from '@salesforce/label/c.Core_SetupAssistant_LoadSampleButton';
import IMPORT_BUTTON from '@salesforce/label/c.Core_HubHome_RecurringLink';
import START_BUTTON from '@salesforce/label/c.Core_SetupAssistant_StartButton';
import SHOW_NONPROFIT from '@salesforce/label/c.Core_ModuleManager_ShowNonprofit';
import FEATURES_QUESTION from '@salesforce/label/c.Core_SetupAssistant_FeaturesQuestion';
import SAVE_CHECK_HEADING from '@salesforce/label/c.Core_SetupAssistant_SaveCheckHeading';
import OPEN_IN_SETUP from '@salesforce/label/c.Core_SetupNote_OpenInSetup';
import CHECK_AGAIN from '@salesforce/label/c.Core_SuiteChoice_CheckAgain';
import BarnConfirmModal from 'c/barnConfirmModal';
// Static, as every Core panel is: a dynamic import('c/x') is not namespaced in a managed
// install (settingsConsole, scripts/ci/check-lwc-namespace.py). A module's own screen, such as
// Sample Data, is reached by navigation, because Core cannot import from a package that depends
// on it.
import HouseholdNamingSettings from 'c/householdNamingSettings';
import CANCEL from '@salesforce/label/c.Core_CmdtManager_CancelButton';
import START_AGAIN from '@salesforce/label/c.Core_SetupAssistant_StartAgainButton';
import OPEN_SECTION from '@salesforce/label/c.Core_SetupAssistant_OpenSectionButton';
import PROGRESS_FORMAT from '@salesforce/label/c.Core_SetupAssistant_ProgressFormat';
import NEW_TAB from '@salesforce/label/c.Core_Kit_NewTab';
import { setupPath } from 'c/setupLinks';
import { tabPageReference } from 'c/barnTabs';
import { bodyMessage } from 'c/findCsv';
import { waitForSave } from 'c/settingSaveOutcome';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

const CREATE_USER_URL = setupPath('users');
const APEX_SETTINGS_URL = setupPath('apexSettings');
// User access policies are created in Setup, not by a package, so the step links to the guide.
const AUTOMATIC_ACCESS_GUIDE =
  'https://github.com/Nonprofit-Collaborative/BarnCRM/blob/main/docs/admin-guide/automatic-access.md';
// The tabs Getting Started opens, by page reference rather than by URL, so the links keep
// working on the mobile app and once a namespace is assigned.
const IMPORT_TAB = 'Super_Importer';
const SAMPLE_DATA_TAB = 'Sample_Data';

/** Step one, finished only by its own Turn On BarnCRM button. */
const START_STEP = 'start';
const HOUSEHOLDS_STEP = 'households';

/** Where the settings save check has got. */
const CHECKING = 'checking';
const ACCEPTED = 'accepted';
const REFUSED = 'refused';

/** The one sentence the Households step leads with, for what detection found. */
const SHAPE_SENTENCES = {
  PersonAccounts: () => helpText('Core', 'Core_SetupAssistant_ShapePersonAccounts'),
  Npsp: () => helpText('Core', 'Core_SetupAssistant_ShapeNpsp'),
  Fresh: () => helpText('Core', 'Core_SetupAssistant_ShapeFresh')
};

/**
 * Getting Started in the SLDS Setup Assistant layout: every step listed with a progress ring
 * and a Done, Skipped or To Do badge, one step open in place (any step opens on click), Skip
 * for Now and Next, and it opens on the step Maria stopped at.
 *
 * Step one, Turn On BarnCRM, first tries one settings save: if Salesforce refuses it, the step
 * shows the one Setup change that fixes it, with Open in Setup and Check Again. It then asks
 * whether the nonprofit modules show and which switches to turn on, and its Turn On BarnCRM
 * button saves both. The Households step says what was detected and hosts Core's household
 * naming panel. A step's fields, including the ones a module adds, come from Apex and are
 * shown by one field panel.
 */
export default class SetupAssistant extends NavigationMixin(LightningElement) {
  helpReady = isHelpLoaded('Core');

  /** Set by the Hub home page when Maria asked to reopen a finished setup. */
  @api reopened = false;

  reopenedHere = false;
  // Set when Maria clicks Finish on the last step, so a setup she reopened collapses back
  // to the completion screen rather than sitting on the last step with nowhere to go.
  finishedHere = false;
  state;
  activeIndex = 0;
  errorMessage;
  namingType = HouseholdNamingSettings;
  focusStepHeading = false;
  chosenUserId;
  chosenRole;
  accessGranted = false;
  /** The person just given a role, whose standard Salesforce access the step checks. */
  checkedUserId;
  userFilter = { criteria: [{ fieldPath: 'IsActive', operator: 'eq', value: true }] };

  // Turn On BarnCRM's answers, until it is clicked.
  showNonprofitChoice;
  unticked = new Set();
  starting = false;
  saveCheck;

  labels = {
    newTab: NEW_TAB,
    heading: HEADING,
    next: NEXT,
    skip: SKIP,
    finish: FINISH,
    get readOnly() {
      return helpText('Core', 'Core_SetupAssistant_ReadOnlyNotice');
    },
    completeHeading: COMPLETE_HEADING,
    elapsed: ELAPSED,
    reopen: REOPEN,
    user: USER_LABEL,
    role: ROLE_LABEL,
    giveAccess: GIVE_ACCESS,
    get accessGranted() {
      return helpText('Core', 'Core_SetupAssistant_AccessGrantedMessage');
    },
    createUser: CREATE_USER,
    automaticAccess: AUTOMATIC_ACCESS,
    loadSample: LOAD_SAMPLE,
    importButton: IMPORT_BUTTON,
    startAgain: START_AGAIN,
    openSection: OPEN_SECTION,
    startButton: START_BUTTON,
    showNonprofit: SHOW_NONPROFIT,
    get showNonprofitHelp() {
      return helpText('Core', 'Core_SetupAssistant_ShowNonprofitHelp');
    },
    featuresQuestion: FEATURES_QUESTION,
    get staysOn() {
      return helpText('Core', 'Core_SetupAssistant_StaysOnNote');
    },
    get modulesNote() {
      return helpText('Core', 'Core_SetupAssistant_ModulesNote');
    },
    saveCheckHeading: SAVE_CHECK_HEADING,
    get saveCheckRefused() {
      return helpText('Core', 'Core_SetupAssistant_SaveCheckRefused');
    },
    get saveCheckRunning() {
      return helpText('Core', 'Core_SetupAssistant_SaveCheckRunning');
    },
    openInSetup: OPEN_IN_SETUP,
    checkAgain: CHECK_AGAIN
  };

  createUserUrl = CREATE_USER_URL;
  apexSettingsUrl = APEX_SETTINGS_URL;
  automaticAccessUrl = AUTOMATIC_ACCESS_GUIDE;

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
    this.refreshHandlerId = registerRefreshHandler(this, this.refreshHandler);
    this.load();
  }

  disconnectedCallback() {
    unregisterRefreshHandler(this.refreshHandlerId);
  }

  /** The page asked to refresh. */
  refreshHandler() {
    return this.load().then(() => true);
  }

  async load() {
    try {
      this.applyState(await getState(), true);
      this.errorMessage = undefined;
    } catch (error) {
      this.errorMessage = bodyMessage(
        error,
        helpText('Core', 'Core_SetupAssistant_LoadErrorMessage')
      );
    }
  }

  applyState(state, moveToFirstUnfinished) {
    if (!state) {
      return;
    }
    this.state = state;
    if (moveToFirstUnfinished) {
      this.activeIndex = this.firstUnfinishedIndex(state);
      this.finishedHere = false;
    }
    this.dispatchEvent(
      new CustomEvent('setupchanged', {
        detail: {
          stepsCompleted: state.stepsCompleted,
          stepsTotal: state.stepsTotal,
          isComplete: state.isComplete
        }
      })
    );
    this.checkSaveWhenStarting();
  }

  // A skipped step is not a finished step, so a later visit opens on it again, which is what
  // the admin guide promises. Skipping only moves past it for the rest of this sitting.
  // With nothing left unfinished Getting Started is being reopened, and the admin guide says
  // that opens on the first step, not on the last one.
  firstUnfinishedIndex(state) {
    const steps = state.steps || [];
    const index = steps.findIndex((step) => !step.completed);
    return index < 0 ? 0 : index;
  }

  get steps() {
    return (this.state && this.state.steps) || [];
  }

  get canEdit() {
    return Boolean(this.state && this.state.canEdit);
  }

  get isReadOnly() {
    return Boolean(this.state) && !this.state.canEdit;
  }

  get activeStep() {
    return this.steps[this.activeIndex];
  }

  get activeKey() {
    return this.activeStep ? this.activeStep.key : undefined;
  }

  get ruleText() {
    if (!this.activeStep) {
      return '';
    }
    if (this.isStartStep) {
      return helpText('Core', 'Core_SetupAssistant_RuleStart');
    }
    return this.activeStep.completionRule === 'Setting'
      ? helpText('Core', 'Core_SetupAssistant_RuleSetting')
      : helpText('Core', 'Core_SetupAssistant_RuleAction');
  }

  // "{0} of {1}" is a translatable sentence, not punctuation, so the wording is a label.
  get progressText() {
    return this.state
      ? PROGRESS_FORMAT.replace('{0}', this.state.stepsCompleted).replace(
          '{1}',
          this.state.stepsTotal
        )
      : '';
  }

  get showCompletionScreen() {
    if (!this.state || !this.state.isComplete) {
      return false;
    }
    return this.finishedHere || (!this.reopened && !this.reopenedHere);
  }

  get showPanels() {
    return Boolean(this.state) && !this.showCompletionScreen;
  }

  get isLastStep() {
    return this.state ? this.activeIndex >= this.state.stepsTotal - 1 : true;
  }

  get forwardLabel() {
    return this.isLastStep ? this.labels.finish : this.labels.next;
  }

  /** Step one has neither Next nor Skip for Now until Turn On BarnCRM has been clicked. */
  get showForward() {
    return !this.showStartForm;
  }

  /** Step one has no Skip for Now: nothing runs until Turn On BarnCRM is done. */
  get showSkip() {
    return !this.isStartStep;
  }

  /** Every step with its ring, badge and whether it is the open one. */
  get stepRows() {
    return this.steps.map((step, index) => {
      const isActive = index === this.activeIndex;
      let badge = TODO_BADGE;
      let badgeStatus = 'neutral';
      let ringVariant = 'base';
      if (step.completed) {
        badge = DONE_BADGE;
        badgeStatus = 'done';
        ringVariant = 'base-autocomplete';
      } else if (step.skipped) {
        badge = SKIPPED_BADGE;
        badgeStatus = 'skipped';
        ringVariant = 'warning';
      }
      return {
        ...step,
        index,
        isActive,
        expanded: isActive ? 'true' : 'false',
        badge,
        badgeStatus,
        ringVariant,
        ringValue: step.completed ? 100 : 0
      };
    });
  }

  get elapsedText() {
    return this.state &&
      this.state.elapsedMinutes !== null &&
      this.state.elapsedMinutes !== undefined
      ? this.labels.elapsed.replace('{0}', this.state.elapsedMinutes)
      : '';
  }

  get isStartStep() {
    return this.activeKey === START_STEP;
  }

  /** Turn On BarnCRM's questions show until it has been clicked, to editors only. */
  get showStartForm() {
    return Boolean(
      this.isStartStep && this.canEdit && this.activeStep && !this.activeStep.completed
    );
  }

  get start() {
    return (this.state && this.state.start) || {};
  }

  get showNonprofitChecked() {
    if (this.showNonprofitChoice !== undefined) {
      return this.showNonprofitChoice;
    }
    return this.start.showNonprofitModules !== false;
  }

  get features() {
    return (this.start.features || []).map((feature) => ({
      ...feature,
      // A switch that waits (its row says why) cannot be ticked; one already on stays on.
      checked: feature.isOn || (!feature.blockedReason && !this.unticked.has(feature.key)),
      disabled: feature.isOn || this.starting || Boolean(feature.blockedReason)
    }));
  }

  get saveCheckRunning() {
    return this.saveCheck === CHECKING;
  }

  get saveCheckRefused() {
    return this.saveCheck === REFUSED;
  }

  get startDisabled() {
    return this.starting || this.saveCheck === CHECKING || this.saveCheck === REFUSED;
  }

  get isHouseholdsStep() {
    return this.activeKey === HOUSEHOLDS_STEP;
  }

  get households() {
    return (this.state && this.state.households) || {};
  }

  get detectedSentence() {
    const sentence = SHAPE_SENTENCES[this.households.detectedShape] || SHAPE_SENTENCES.Fresh;
    return sentence();
  }

  get otherRollupTools() {
    return (this.households.otherRollupTools || []).map((message, index) => ({
      key: String(index),
      message
    }));
  }

  get isAccessStep() {
    return this.activeKey === 'access';
  }

  get isDataStep() {
    return this.activeKey === 'data';
  }

  get importAvailable() {
    return Boolean(this.state && this.state.importAvailable);
  }

  get importMissing() {
    return helpText('Core', 'Core_SetupAssistant_ImportMissing');
  }

  /** Start Over sits in a reopened, finished checklist, for editors only. */
  get canStartAgain() {
    return this.canEdit && Boolean(this.state && this.state.isComplete);
  }

  get roleOptions() {
    return ((this.state && this.state.roles) || []).map((role) => ({
      label: role.label || role.developerName || role,
      value: role.developerName || role
    }));
  }

  /** The fields this step declares, whichever package declared them. */
  get stepFields() {
    return (this.activeStep && this.activeStep.fields) || [];
  }

  get hasStepFields() {
    return this.stepFields.length > 0;
  }

  /**
   * Tries one settings save the first time Turn On BarnCRM is open and unfinished, so a refusal
   * shows before Maria answers anything. A save still running when the check stops asking is
   * not a refusal: Turn On BarnCRM stays available.
   */
  checkSaveWhenStarting() {
    if (this.saveCheck || !this.showStartForm) {
      return;
    }
    this.runSaveCheck();
  }

  async runSaveCheck() {
    this.saveCheck = CHECKING;
    try {
      const check = await checkSettingsSave();
      if (check && check.refused) {
        this.saveCheck = REFUSED;
        return;
      }
      const outcome = await waitForSave(check && check.deploymentId);
      this.saveCheck = outcome.status === 'Failed' ? REFUSED : ACCEPTED;
    } catch {
      this.saveCheck = REFUSED;
    }
  }

  handleCheckSaveAgain() {
    this.runSaveCheck();
  }

  handleShowNonprofitChange(event) {
    this.showNonprofitChoice = event.target.checked;
  }

  handleFeatureChange(event) {
    const key = event.target.dataset.key;
    const unticked = new Set(this.unticked);
    if (event.target.checked) {
      unticked.delete(key);
    } else {
      unticked.add(key);
    }
    this.unticked = unticked;
  }

  async handleStart() {
    const featureKeys = this.features
      .filter((feature) => feature.checked)
      .map((feature) => feature.key);
    this.starting = true;
    try {
      await this.call(
        startBarnCRM,
        { showNonprofitModules: this.showNonprofitChecked, featureKeys },
        false,
        () => this.advance()
      );
    } finally {
      this.starting = false;
    }
  }

  /** Opens the settings section this step's answers live in afterwards. */
  async handleOpenSection() {
    const section = this.activeStep && this.activeStep.target ? this.activeStep.target : '';
    try {
      // The tab and the section key are qualified for the org's namespace in Apex.
      const link = await getSettingsLink();
      this[NavigationMixin.Navigate]({
        type: 'standard__navItemPage',
        attributes: { apiName: link.tabApiName },
        state: { [link.sectionKey]: section }
      });
    } catch (error) {
      this.errorMessage = bodyMessage(
        error,
        helpText('Core', 'Core_SetupAssistant_LoadErrorMessage')
      );
    }
  }

  async handleOpenImport() {
    this[NavigationMixin.Navigate](await tabPageReference(IMPORT_TAB));
  }

  /** Opens the step whose name was clicked, in place. */
  handleOpenStep(event) {
    const index = Number(event.currentTarget.dataset.index);
    if (index !== this.activeIndex) {
      this.moveTo(index);
    }
  }

  // Nothing moves on until the save has answered, so an error is never reported about a step
  // Maria has already left. Turn On BarnCRM is recorded only by its own button.
  async handleForward() {
    if (
      this.canEdit &&
      this.activeStep &&
      this.activeStep.completionRule === 'Action' &&
      !this.isStartStep
    ) {
      await this.call(completeStep, { stepKey: this.activeKey }, false, () => this.advance());
      return;
    }
    this.advance();
  }

  async handleSkip() {
    if (!this.canEdit) {
      this.advance();
      return;
    }
    await this.call(skipStep, { stepKey: this.activeKey }, false, () => this.advance());
  }

  advance() {
    if (!this.isLastStep) {
      this.moveTo(this.activeIndex + 1);
    } else {
      this.reopenedHere = false;
      this.finishedHere = true;
    }
  }

  moveTo(index) {
    this.activeIndex = index;
    this.focusStepHeading = true;
    this.finishedHere = false;
    this.checkSaveWhenStarting();
  }

  /**
   * Start over: the recorded progress is forgotten, the settings are not. It asks first,
   * since every Done and Skipped mark goes.
   */
  async handleReset() {
    const confirmed = await BarnConfirmModal.open({
      size: 'small',
      label: START_AGAIN,
      message: helpText('Core', 'Core_SetupAssistant_StartAgainConfirm'),
      confirmLabel: START_AGAIN,
      cancelLabel: CANCEL
    });
    if (!confirmed) {
      return;
    }
    this.reopenedHere = true;
    await this.call(resetSetup, {}, true);
  }

  handleReopen() {
    this.reopenedHere = true;
    this.moveTo(0);
  }

  /** Moves focus to the open step's name, so a screen reader announces the change. */
  renderedCallback() {
    if (!this.focusStepHeading) {
      return;
    }
    const heading = this.template.querySelector('[data-id="step-toggle"][aria-expanded="true"]');
    if (heading) {
      this.focusStepHeading = false;
      heading.focus();
    }
  }

  handleNamingSaved() {
    this.call(completeStep, { stepKey: HOUSEHOLDS_STEP }, false);
  }

  // A step that asks one question moves on once it is answered; a step with several answers
  // (the organization step) stays open so Maria can fill in the rest. The step says which.
  handleFieldsSave(event) {
    const step = this.activeStep;
    if (!step) {
      return;
    }
    const afterwards = step.advanceOnSave ? () => this.advance() : undefined;
    this.call(
      saveStepValues,
      { stepKey: step.key, values: event.detail.values },
      false,
      afterwards
    );
  }

  handleUserChange(event) {
    this.chosenUserId = event.detail.recordId;
  }

  handleRoleChange(event) {
    this.chosenRole = event.detail.value;
  }

  handleAssignAccess() {
    const userId = this.chosenUserId;
    this.checkedUserId = undefined;
    this.call(assignAccess, { userId, roleDeveloperName: this.chosenRole }, false, () => {
      this.accessGranted = true;
      this.checkedUserId = userId;
      this.chosenUserId = undefined;
      // Recorded in a call of its own: the role is a setup object write, and the step's
      // progress cannot be saved in the same transaction as one.
      this.call(completeStep, { stepKey: 'access' }, false);
      // The picker holds its own selection, so clearing the property is not enough:
      // the admin guide promises the person box empties for the next colleague.
      const picker = this.template.querySelector('[data-id="user-picker"]');
      if (picker && typeof picker.clearSelection === 'function') {
        picker.clearSelection();
      }
    });
  }

  /** Opens the Sample Data tab. */
  async handleShowSampleData() {
    this[NavigationMixin.Navigate](await tabPageReference(SAMPLE_DATA_TAB));
  }

  async call(action, parameters, moveToFirstUnfinished, afterwards) {
    try {
      this.applyState(await action(parameters), Boolean(moveToFirstUnfinished));
      this.errorMessage = undefined;
      if (afterwards) {
        afterwards();
      }
    } catch (error) {
      this.errorMessage = bodyMessage(
        error,
        helpText('Core', 'Core_SetupAssistant_LoadErrorMessage')
      );
    }
  }
}
