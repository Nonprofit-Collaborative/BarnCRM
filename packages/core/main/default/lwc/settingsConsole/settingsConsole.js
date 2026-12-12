import { LightningElement, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import getConsoleModel from '@salesforce/apex/SettingsController.getConsoleModel';
import saveSettings from '@salesforce/apex/SettingsController.saveSettings';
import getRecentChanges from '@salesforce/apex/SettingsController.getRecentChanges';
import { waitForSave } from 'c/settingSaveOutcome';
import TITLE from '@salesforce/label/c.Core_Settings_Title';
import NOT_SET from '@salesforce/label/c.Core_Settings_NotSet';
import SECTIONS_HEADING from '@salesforce/label/c.Core_Settings_SectionsHeading';
import HELP_ARIA from '@salesforce/label/c.Core_Settings_HelpAria';
import RECENT_HEADING from '@salesforce/label/c.Core_Settings_RecentChangesHeading';
import COLUMN_SETTING from '@salesforce/label/c.Core_Settings_ColumnSetting';
import COLUMN_OLD from '@salesforce/label/c.Core_Settings_ColumnOldValue';
import COLUMN_NEW from '@salesforce/label/c.Core_SuperTransform_NewValue';
import COLUMN_BY from '@salesforce/label/c.Core_SetupChanges_ColChangedBy';
import COLUMN_AT from '@salesforce/label/c.Core_SetupChanges_ColChangedAt';
import OPEN_IN_SETUP from '@salesforce/label/c.Core_SetupNote_OpenInSetup';
import NEW_TAB from '@salesforce/label/c.Core_Kit_NewTab';
import { setupValuePath } from 'c/setupLinks';
import OPEN_SECTION from '@salesforce/label/c.Core_Settings_OpenSectionButton';
import OPEN_NAMED from '@salesforce/label/c.Core_Settings_OpenNamedButton';
import FEEDBACK_LINK from '@salesforce/label/c.Core_Settings_FeedbackLink';
import FEEDBACK_ARIA from '@salesforce/label/c.Core_Settings_FeedbackAria';
import FEEDBACK_URL from '@salesforce/label/c.Core_Settings_FeedbackUrl';
import DEFAULT_BADGE from '@salesforce/label/c.Core_Settings_DefaultBadge';
import SAVE from '@salesforce/label/c.Core_Kit_Save';
import SAVE_ALL_DEFAULTS from '@salesforce/label/c.Core_Settings_SaveAllDefaults';
import KEEP_DEFAULT from '@salesforce/label/c.Core_Settings_KeepDefaultButton';
import KEEP_DEFAULT_ARIA from '@salesforce/label/c.Core_Settings_KeepDefaultAria';
import USE_SUGGESTION from '@salesforce/label/c.Core_Settings_UseSuggestion';
import USE_SUGGESTION_ARIA from '@salesforce/label/c.Core_Settings_UseSuggestionAria';
import TAB_LABEL from '@salesforce/label/c.Core_Format_Pair';
import SECTION from '@salesforce/label/c.Core_SetupChanges_ColSection';
import SAVES_ON_ITS_OWN from '@salesforce/label/c.Core_Settings_SavesOnItsOwn';
import CANCEL from '@salesforce/label/c.Core_CmdtManager_CancelButton';
import { EnclosingTabId } from 'lightning/platformWorkspaceApi';
import { labelTab } from 'c/workspaceTabs';
import { groupRows, findBox, boxOf, isClosedBox } from './settingsGroups';
import { navigationGroups, openPageReference } from './settingsNavigation';
import { hiddenKeys, rowId, dependsOn } from './settingsShownWhen';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';
import BarnConfirmModal from 'c/barnConfirmModal';
import HouseholdNamingSettings from 'c/householdNamingSettings';
import AccessManager from 'c/accessManager';
import SeasonalAddressJob from 'c/seasonalAddressJob';
import ErrorDigestJob from 'c/errorDigestJob';
import NightlyJobsPanel from 'c/nightlyJobsPanel';
import ModuleManager from 'c/moduleManager';
import CustomMetadataManager from 'c/customMetadataManager';
import OrganizationAddressSettings from 'c/organizationAddressSettings';
import ImportFieldConnection from 'c/importFieldConnection';

/** The page state key a link to a section uses: `c__section`, or the namespace's. */
const SECTION_STATE = '__section';
const RECENT_LIMIT = 10;
/** The stored name of the General section (SettingSections.GENERAL), not a display label. */
const GENERAL_SECTION = 'General';
/** The stored name of the Integrations section: links only, with nothing to save. */
const INTEGRATIONS_SECTION = 'Integrations';

// The three household naming patterns are edited in the naming panel (a Component row), which
// saves them. Their plain rows are hidden while that panel is in the section so a pattern has
// one editor. The settings and their definitions stay; search still finds them and
// lands on the panel. The six organization address parts are handled the same way by the
// address panel.
const PANEL_SETTINGS = {
  householdNamingSettings: [
    'Household_Name_Pattern__c',
    'Formal_Greeting_Pattern__c',
    'Informal_Greeting_Pattern__c'
  ],
  organizationAddressSettings: [
    'Organization_Street__c',
    'Organization_Street_2__c',
    'Organization_City__c',
    'Organization_State__c',
    'Organization_Postal_Code__c',
    'Organization_Country__c'
  ]
};

/**
 * The dialog a checkbox asks before it is turned on, or null. A riskier checkbox (its Setting
 * Definition has a Turn On Confirmation) brings its dialog's words from the server, so turning
 * it on is confirmed first; the server records who and when.
 */
function confirmationFor(setting) {
  const dialog = setting && setting.turnOnConfirmation;
  if (!dialog) {
    return null;
  }
  return {
    size: 'small',
    label: dialog.title,
    message: dialog.message,
    confirmLabel: dialog.button,
    cancelLabel: CANCEL,
    confirmVariant: 'destructive'
  };
}

/** The panel row that edits this setting, when its section shows that panel. */
function panelRowFor(section, key) {
  const component = Object.keys(PANEL_SETTINGS).find((name) => PANEL_SETTINGS[name].includes(key));
  return component
    ? section.settings.find((setting) => setting.component === component)
    : undefined;
}

/** True for a setting row whose section also shows the panel that edits it. */
function isHiddenPanelSetting(section, setting) {
  return Boolean(panelRowFor(section, setting.key));
}

/** The row with this id (rowId) in one section, or undefined. */
function rowIn(section, id) {
  return section ? (section.settings || []).find((setting) => rowId(setting) === id) : undefined;
}

const TAB_ICON = 'standard:settings';

/**
 * The rows hidden by their Shown When, worked out once per model and set of unsaved edits:
 * several getters ask during one render. The rows search looks through, likewise.
 */
const HIDDEN_BY_MODEL = new WeakMap();
const SEARCH_ROWS_BY_MODEL = new WeakMap();

/** One condition of a row's Shown When in words: "Send reminders is on", "Frequency is Weekly". */
function conditionText(condition) {
  if (condition.isCheckbox) {
    return String(condition.valueLabel).toLowerCase() === 'false'
      ? helpText('Core', 'Core_Settings_ConditionOff', condition.label)
      : helpText('Core', 'Core_Settings_ConditionOn', condition.label);
  }
  return helpText('Core', 'Core_Settings_ConditionValue', condition.label, condition.valueLabel);
}

/** What a row hidden by its Shown When waits on, in words: "Shows when Send reminders is on". */
function waitsOnText(setting, sections) {
  const conditions = dependsOn(setting, sections).map(conditionText);
  if (conditions.length === 0) {
    return '';
  }
  const joined = conditions.reduce((text, next) =>
    helpText('Core', 'Core_Settings_ConditionOr', text, next)
  );
  return helpText('Core', 'Core_Settings_ShowsWhen', joined);
}

/** A Record Type List value, stored as developer names separated by commas, as a list. */
function splitList(text) {
  if (typeof text !== 'string' || text.trim() === '') {
    return [];
  }
  return text
    .split(',')
    .map((name) => name.trim())
    .filter((name) => name);
}

/**
 * The panel a Component row names, from the panels Core itself ships, or undefined. Each is a
 * static import: a dynamic `import('c/x')` is not namespaced in a managed install, so the
 * browser asks for `c:x`, finds nothing, and the row would read as "not installed"
 * (scripts/ci/check-lwc-namespace.py). Core cannot name a component from a package that depends
 * on it, so a module reaches its own settings page by navigation instead. A name not
 * listed here gets the "not installed" row.
 */
function coreComponent(name) {
  switch (name) {
    case 'householdNamingSettings':
      return HouseholdNamingSettings;
    case 'accessManager':
      return AccessManager;
    case 'seasonalAddressJob':
      return SeasonalAddressJob;
    case 'errorDigestJob':
      return ErrorDigestJob;
    case 'nightlyJobsPanel':
      return NightlyJobsPanel;
    case 'moduleManager':
      return ModuleManager;
    case 'customMetadataManager':
      return CustomMetadataManager;
    case 'organizationAddressSettings':
      return OrganizationAddressSettings;
    case 'importFieldConnection':
      return ImportFieldConnection;
    default:
      return undefined;
  }
}

export default class SettingsConsole extends NavigationMixin(LightningElement) {
  helpReady = isHelpLoaded('Core');

  labels = {
    title: TITLE,
    sectionsHeading: SECTIONS_HEADING,
    get purpose() {
      return helpText('Core', 'Core_Settings_Purpose');
    },
    get saved() {
      return helpText('Core', 'Core_Settings_SavedMessage');
    },
    get saveError() {
      return helpText('Core', 'Core_Settings_SaveErrorMessage');
    },
    get savingNow() {
      return helpText('Core', 'Core_Settings_SavingMessage');
    },
    get stillSaving() {
      return helpText('Core', 'Core_Settings_StillSavingMessage');
    },
    get outOfRange() {
      return helpText('Core', 'Core_Settings_NumberOutOfRangeOnPage');
    },
    get loadError() {
      return helpText('Core', 'Core_Settings_LoadErrorMessage');
    },
    get readOnly() {
      return helpText('Core', 'Core_Settings_ReadOnlyNotice');
    },
    get emptySection() {
      return helpText('Core', 'Core_Settings_EmptySectionMessage');
    },
    recentHeading: RECENT_HEADING,
    get recentEmpty() {
      return helpText('Core', 'Core_Settings_RecentChangesEmpty');
    },
    get notInstalled() {
      return helpText('Core', 'Core_Settings_ComponentNotInstalled');
    },
    get fromSetupHelp() {
      return helpText('Core', 'Core_Settings_FromSetupHelp');
    },
    openInSetup: OPEN_IN_SETUP,
    newTab: NEW_TAB,
    feedbackLink: FEEDBACK_LINK,
    feedbackAria: FEEDBACK_ARIA,
    feedbackUrl: FEEDBACK_URL,
    defaultBadge: DEFAULT_BADGE,
    keepDefault: KEEP_DEFAULT,
    useSuggestion: USE_SUGGESTION,
    section: SECTION,
    savesOnItsOwn: SAVES_ON_ITS_OWN
  };

  columns = [
    { label: COLUMN_SETTING, fieldName: 'settingName', type: 'text' },
    { label: COLUMN_OLD, fieldName: 'oldValue', type: 'text' },
    { label: COLUMN_NEW, fieldName: 'newValue', type: 'text' },
    { label: COLUMN_BY, fieldName: 'changedBy', type: 'text' },
    {
      label: COLUMN_AT,
      fieldName: 'changedAt',
      type: 'date',
      typeAttributes: {
        year: 'numeric',
        month: 'short',
        day: 'numeric',
        hour: '2-digit',
        minute: '2-digit'
      }
    }
  ];

  sections = [];
  /** The rows a Shown When names that are installed but not on the page (the model's list). */
  hiddenControllers = [];
  changes = [];
  canEdit = false;
  selectedSection;
  pending = {};
  message;
  messageIsError = false;
  /** Set only for "Saved": saving and still-saving are not a success yet. */
  messageIsSuccess = false;
  /** Read out by the shell's status region: how many rows an edit showed or hid. */
  statusMessage;
  loading = true;
  saving = false;
  requestedSection;
  enclosingTabId;
  focusKey;
  /** The box a link named, scrolled to once its page has rendered. */
  focusBox;
  /** The closed-by-default boxes opened, by `section|box`. */
  openBoxes = {};
  boxRequestHandled = false;
  /** Set when a section is chosen in the Section box, so its heading takes focus. */
  focusSectionHeading = false;

  @wire(CurrentPageReference)
  handlePageReference(pageReference) {
    // Getting Started links here with the section its step belongs to.
    const state = (pageReference && pageReference.state) || {};
    const key = Object.keys(state).find((name) => name.endsWith(SECTION_STATE));
    const requested = key && state[key];
    if (requested) {
      this.requestedSection = requested;
      this.boxRequestHandled = false;
      this.selectRequestedSection();
    }
  }

  /** In a console the tab is named for the section on screen. */
  @wire(EnclosingTabId)
  wiredTabId(tabId) {
    this.enclosingTabId = tabId;
    this.nameTab();
  }

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
    this.load();
  }

  renderedCallback() {
    this.nameTab();
    this.focusChosenSetting();
    this.scrollToChosenBox();
    this.focusFirstHeading();
  }

  nameTab() {
    const label = this.selectedSection
      ? TAB_LABEL.replace('{0}', TITLE).replace('{1}', this.selectedSection)
      : TITLE;
    labelTab(this, label, TAB_ICON);
  }

  /**
   * The ids (rowId) of the rows hidden now by their Shown When, read from the values on the
   * page, unsaved edits included. Hiding changes no value: a pending edit on a hidden row is
   * kept and saved.
   */
  get hiddenRowKeys() {
    const cached = HIDDEN_BY_MODEL.get(this.sections);
    if (cached && cached.pending === this.pending) {
      return cached.keys;
    }
    const keys = hiddenKeys(this.sections, this.pending, this.hiddenControllers);
    HIDDEN_BY_MODEL.set(this.sections, { pending: this.pending, keys });
    return keys;
  }

  /**
   * Every row search may find, from the model the page already holds: what it matches on, where
   * it is, and, for a row its Shown When hides now, what it waits on.
   */
  get searchRows() {
    const cached = SEARCH_ROWS_BY_MODEL.get(this.sections);
    if (cached && cached.pending === this.pending) {
      return cached.rows;
    }
    const hidden = this.hiddenRowKeys;
    const rows = [];
    this.sections.forEach((section) => {
      (section.settings || []).forEach((setting) => {
        const id = rowId(setting);
        const isHidden = hidden.has(id);
        rows.push({
          id,
          key: setting.key,
          label: setting.label,
          helpLine: setting.helpLine,
          description: setting.description,
          section: section.name,
          box: setting.box,
          hidden: isHidden,
          waitsOn: isHidden ? waitsOnText(setting, this.sections) : undefined
        });
      });
    });
    SEARCH_ROWS_BY_MODEL.set(this.sections, { pending: this.pending, rows });
    return rows;
  }

  /** True for a row its Shown When hides now. */
  isHiddenRow(setting) {
    return this.hiddenRowKeys.has(rowId(setting));
  }

  /**
   * The sections, each with only the rows it shows now, less any whose every row its Shown When
   * hides: what the section list offers and what a link may open.
   */
  get shownSections() {
    return this.sections
      .map((section) => {
        const settings = section.settings || [];
        const shown = settings.filter((setting) => !this.isHiddenRow(setting));
        return {
          section: { ...section, settings: shown },
          emptied: settings.length > shown.length && shown.length === 0
        };
      })
      .filter((entry) => !entry.emptied)
      .map((entry) => entry.section);
  }

  /** The section list in short groups, each section with its icon, Error Log last. */
  get navigationGroups() {
    return navigationGroups(this.shownSections);
  }

  /** The same sections, in the same order, for the Section box on a narrow screen. */
  get sectionOptions() {
    const options = [];
    this.navigationGroups.forEach((group) => {
      group.items.forEach((item) => options.push({ label: item.label, value: item.name }));
    });
    return options;
  }

  get currentSection() {
    return this.sections.find((section) => section.name === this.selectedSection);
  }

  get currentSettings() {
    const section = this.currentSection;
    if (!section) {
      return [];
    }
    return section.settings
      .filter((setting) => !isHiddenPanelSetting(section, setting))
      .filter((setting) => !this.isHiddenRow(setting))
      .map((setting) => this.toRow(setting));
  }

  /**
   * The page's rows in boxed sub-sections, each with a heading in title case. A panel alone
   * in a box named like it keeps its heading for search and focus, hidden so the title does
   * not show twice. A closed box (Limits and Retention and its kind) stays closed until opened.
   */
  get currentGroups() {
    return groupRows(this.selectedSection, this.currentSettings).map((box, index) => {
      const open = !box.collapsible || Boolean(this.openBoxes[`${this.selectedSection}|${box.id}`]);
      return {
        ...box,
        headingId: `settings-box-${index}`,
        showRows: open,
        expanded: String(open),
        chevron: open ? 'utility:chevrondown' : 'utility:chevronright',
        rows: box.rows.map((row) => ({
          ...row,
          headingClass:
            box.rows.length === 1 && String(row.label).toLowerCase() === box.label.toLowerCase()
              ? 'slds-assistive-text'
              : 'slds-text-heading_small slds-var-m-bottom_x-small'
        }))
      };
    });
  }

  get sectionIsEmpty() {
    return !this.loading && this.currentSettings.length === 0;
  }

  /** Recent Changes shows on the General section only, however the section was reached. */
  get showRecentChanges() {
    return this.selectedSection === GENERAL_SECTION;
  }

  get hasChangesToShow() {
    return this.changes.length > 0;
  }

  get showReadOnlyNotice() {
    return !this.loading && !this.canEdit;
  }

  get isDirty() {
    return Object.keys(this.pending).length > 0;
  }

  /** Save and Discard Changes show to editors, except on the Integrations page. */
  get showSaveBar() {
    return this.canEdit && this.selectedSection !== INTEGRATIONS_SECTION;
  }

  /** How many settings have unsaved edits, in any section: the save bar's count. */
  get dirtyCount() {
    return Object.keys(this.pending).length;
  }

  /**
   * The defaults the section on screen shows that nobody saved and that may be kept as shown,
   * keyed by row id to the value shown: the rows Keep This Setting would offer, less any with an
   * unsaved edit (that edit is sent instead), any its Shown When hides, and any whose value
   * BarnCRM's own detection still decides (`detectionDecides`, the household membership mode),
   * even when detection agrees today: keeping it in passing would stop detection for good.
   * Empty for someone who cannot edit.
   */
  get keepableDefaults() {
    const section = this.currentSection;
    if (!this.canEdit || !section) {
      return {};
    }
    const values = {};
    section.settings
      .filter((setting) => !isHiddenPanelSetting(section, setting))
      .filter((setting) => !this.isHiddenRow(setting))
      .filter(
        (setting) =>
          setting.unsavedDefault &&
          !setting.detectionMayChange &&
          !setting.detectionDecides &&
          !setting.defaultText &&
          !(rowId(setting) in this.pending)
      )
      .forEach((setting) => {
        values[rowId(setting)] = setting.value;
      });
    return values;
  }

  get keepableCount() {
    return Object.keys(this.keepableDefaults).length;
  }

  /** With nothing changed the button reads Save All Defaults; once something is, Save. */
  get saveLabel() {
    return this.isDirty ? SAVE : SAVE_ALL_DEFAULTS;
  }

  /** The bar shows with nothing changed while there are defaults to keep. */
  get saveBarActionable() {
    return !this.isDirty && this.keepableCount > 0;
  }

  /**
   * What the save bar covers, in words. With nothing changed it says how many defaults Save All
   * Defaults keeps; with edits it describes them and adds that Save keeps the section's unsaved
   * defaults too.
   */
  get saveBarText() {
    if (!this.isDirty) {
      const count = this.keepableCount;
      return count === 1
        ? helpText('Core', 'Core_Settings_SaveAllDefaultsOne')
        : helpText('Core', 'Core_Settings_SaveAllDefaultsMany', count);
    }
    const text = this.changesText;
    return this.keepableCount > 0
      ? helpText('Core', 'Core_Settings_UnsavedPlusDefaults', text)
      : text;
  }

  /**
   * The unsaved rows of the section on screen, and those left in other sections, which Save
   * sends too. Panels never count.
   */
  get changesText() {
    const section = this.currentSection;
    const keys = section ? section.settings.map(rowId) : [];
    const pendingKeys = Object.keys(this.pending);
    const here = pendingKeys.filter((key) => keys.includes(key)).length;
    const elsewhere = pendingKeys.length - here;
    if (elsewhere > 0) {
      return helpText('Core', 'Core_Settings_UnsavedInSections', here, elsewhere);
    }
    return here === 1
      ? helpText('Core', 'Core_Settings_UnsavedOneInSection')
      : helpText('Core', 'Core_Settings_UnsavedInSection', here);
  }

  /** Error red, success green only for "Saved", and the body colour for anything in between. */
  get messageClass() {
    if (this.messageIsError) {
      return 'slds-text-color_error slds-p-vertical_x-small';
    }
    return this.messageIsSuccess
      ? 'slds-text-color_success slds-p-vertical_x-small'
      : 'slds-p-vertical_x-small';
  }

  /** Shows a message: `error`, `success` (only "Saved"), or neither for a state in progress. */
  showMessage(text, tone) {
    this.messageIsError = tone === 'error';
    this.messageIsSuccess = tone === 'success';
    this.message = text;
  }

  toRow(setting) {
    const id = rowId(setting);
    const pendingValue = this.pending[id];
    const hasPending = pendingValue !== undefined;
    const isCheckbox = setting.dataType === 'Checkbox';
    // A default nobody saved, still on screen: the admin can keep it as a saved choice (RM1).
    const showsUnsavedDefault = Boolean(setting.unsavedDefault) && !hasPending;
    const ctor = coreComponent(setting.component);
    return {
      ...setting,
      id,
      isCheckbox,
      isText: setting.dataType === 'Text',
      isNumber: setting.dataType === 'Number',
      // A Record Type row is one choice from a list, so it is the same dropdown.
      // A Picklist From Field row is the same dropdown, of a field's active values; while the
      // org lacks the field the server sends it as Text. A Record Name row (an email template,
      // by unique name) is the same dropdown of the object's active records, or Text likewise.
      isPicklist:
        setting.dataType === 'Picklist' ||
        setting.dataType === 'RecordType' ||
        setting.dataType === 'PicklistFromField' ||
        setting.dataType === 'RecordName',
      isDateTime: setting.dataType === 'DateTime',
      // A blank date and time is never an empty box with nothing said: it reads "Not set", and
      // the row's description says what that means for it.
      blankDateTime:
        setting.dataType === 'DateTime' && !(hasPending ? pendingValue : setting.value),
      blankText: setting.defaultText || NOT_SET,
      isRecord: setting.dataType === 'Record',
      // A Field List is the same checkbox list, of an object's fields.
      isRecordTypeList: setting.dataType === 'RecordTypeList' || setting.dataType === 'FieldList',
      isComponent: setting.dataType === 'Component',
      // A value Setup holds: shown read only, never saved.
      isSetupValue: setting.dataType === 'SetupValue',
      // The Setup page that changes it, opened in a new tab.
      setupUrl: setting.dataType === 'SetupValue' ? setupValuePath(setting.key) : undefined,
      // The description sits behind an info icon, with Learn More beside it (UX PR 6).
      hasHelpContent: Boolean(setting.description || setting.helpUrl),
      // One short sentence under the name, which a screen reader reads with the row; the line
      // below it keeps the Default badge and the (i).
      helpLine: setting.helpLine || undefined,
      // Null, not undefined, so a row with no help line carries no aria-describedby at all.
      helpLineId: setting.helpLine ? `help-line-${id}` : null,
      // A control is described by its help line; a panel, which has no one control, by its group.
      groupHelpLineId:
        setting.helpLine && setting.dataType === 'Component' ? `help-line-${id}` : null,
      showsHelpLine: Boolean(setting.description || setting.helpUrl || showsUnsavedDefault),
      // What a blank Text row means, shown in its empty box (never a value to keep).
      placeholder: setting.defaultText || undefined,
      // Company Information's value for a blank row, offered to fill in until it is saved.
      showsSuggestion: Boolean(setting.suggestedValue) && this.canEdit && !hasPending,
      suggestionText: helpText('Core', 'Core_Settings_CompanySuggestion').replace(
        '{0}',
        setting.suggestedValue || ''
      ),
      useSuggestionLabel: USE_SUGGESTION_ARIA.replace('{0}', setting.label),
      helpLabel: HELP_ARIA.replace('{0}', setting.label),
      disabled: !this.canEdit,
      ctor,
      navigatesAway: setting.dataType === 'Component' && !setting.component,
      savesOnItsOwn: Boolean(ctor),
      // The button names its destination ("Open Rollup Builder"), else the generic wording.
      openLabel: setting.navigationLabel
        ? OPEN_NAMED.replace('{0}', setting.navigationLabel)
        : OPEN_SECTION,
      missing: setting.dataType === 'Component' && Boolean(setting.component) && !ctor,
      checked: isCheckbox ? (hasPending ? pendingValue === true : setting.checked) : false,
      value: hasPending ? pendingValue : setting.value,
      selected: splitList(hasPending ? pendingValue : setting.value),
      showsUnsavedDefault,
      // No one-click keep for a default BarnCRM's detection would replace (a Person Account org's
      // household membership): the admin chooses it by hand instead.
      // Nor for a blank that only says what it means ("Not set"): there is no value to keep.
      canKeepDefault:
        showsUnsavedDefault && this.canEdit && !setting.detectionMayChange && !setting.defaultText,
      keepDefaultLabel: KEEP_DEFAULT_ARIA.replace('{0}', setting.label)
    };
  }

  async load() {
    this.loading = true;
    // Both lists are asked for together; each is shown as it arrives and has its own error handling.
    const changesLoaded = this.loadChanges();
    try {
      const model = await getConsoleModel();
      this.applyModel(model);
      this.message = undefined;
    } catch {
      this.showMessage(this.labels.loadError, 'error');
    }
    this.loading = false;
    await changesLoaded;
  }

  /**
   * Follows a save's deployment until the callback reports it: shows "Saving..." and
   * asks about every two seconds for up to two minutes. Returns Succeeded, Failed or Pending;
   * a failure is shown and the page reloads what is really saved.
   */
  async followSave(deploymentId) {
    if (!deploymentId) {
      return 'Succeeded';
    }
    this.showMessage(this.labels.savingNow);
    const outcome = await waitForSave(deploymentId);
    if (outcome.status === 'Failed') {
      this.showMessage(outcome.message || this.labels.saveError, 'error');
      await this.reloadModel();
    } else if (outcome.status === 'Pending') {
      this.showMessage(this.labels.stillSaving);
    }
    return outcome.status;
  }

  /** Reads the console model again without clearing the message on screen. */
  async reloadModel() {
    try {
      this.applyModel(await getConsoleModel());
      this.refreshPanels();
    } catch {
      // The message already on screen says what happened; the page keeps what it showed.
    }
  }

  async loadChanges() {
    try {
      this.changes = (await getRecentChanges({ limitCount: RECENT_LIMIT })) || [];
    } catch {
      this.changes = [];
    }
  }

  applyModel(model) {
    this.sections = (model && model.sections) || [];
    this.hiddenControllers = (model && model.hiddenControllers) || [];
    this.canEdit = Boolean(model && model.canEdit);
    const shown = this.shownSections;
    if (!this.selectRequestedSection() && !this.selectedSection && shown.length > 0) {
      this.selectedSection = shown[0].name;
    }
  }

  /**
   * Opens the section a link asked for, when the model has one by that name. A link may name a
   * box instead, such as Households or Relationships on People and Households: its page opens,
   * scrolled to that box once per link, and a closed box is opened.
   */
  selectRequestedSection() {
    if (!this.requestedSection) {
      return false;
    }
    const wanted = this.requestedSection.toLowerCase();
    const shown = this.shownSections;
    const match = shown.find((section) => section.name.toLowerCase() === wanted);
    if (match) {
      this.selectedSection = match.name;
      return true;
    }
    const target = findBox(shown, this.requestedSection);
    if (!target) {
      return false;
    }
    this.selectedSection = target.page;
    this.openBoxFor(target.page, target.box);
    if (!this.boxRequestHandled) {
      this.boxRequestHandled = true;
      this.focusBox = target.box;
    }
    return true;
  }

  /**
   * Opens a tool's one home, its tab, or a module's own settings page on its tab. A target
   * that is an object (Form__c, Error_Log__c) opens that object's tab.
   */
  handleOpenSection(event) {
    const { target } = event.currentTarget.dataset;
    if (!target) {
      return;
    }
    this[NavigationMixin.Navigate](openPageReference(target));
  }

  /** Opens or closes a closed-by-default box (Limits and Retention and its kind). */
  handleToggleBox(event) {
    const id = event.currentTarget.dataset.boxToggle;
    const key = `${this.selectedSection}|${id}`;
    this.openBoxes = { ...this.openBoxes, [key]: !this.openBoxes[key] };
  }

  /** Opens the closed-by-default box a setting or a link lands in, so it can be seen. */
  openBoxFor(sectionName, boxName) {
    if (boxName && isClosedBox(boxName)) {
      this.openBoxes = { ...this.openBoxes, [`${sectionName}|${boxName}`]: true };
    }
  }

  handleSectionSelect(event) {
    this.selectedSection = event.detail.name;
  }

  /** A section chosen in the Section box: focus moves to its first heading. */
  handleSectionPick(event) {
    this.selectedSection = event.detail.value;
    this.focusSectionHeading = true;
  }

  /** Moves focus to the open section's first box heading once it has rendered. */
  focusFirstHeading() {
    if (!this.focusSectionHeading) {
      return;
    }
    const heading = this.template.querySelector('section[data-box] h2');
    if (heading && typeof heading.focus === 'function') {
      this.focusSectionHeading = false;
      heading.focus();
    }
  }

  /**
   * Asks each mounted panel that can re-read its own data to do so. Also run after a save,
   * since a saved setting can change what a panel shows (the Seasonal Addresses switch
   * schedules or stops the swap the panel below it reports on).
   */
  refreshPanels() {
    this.template.querySelectorAll('[data-panel]').forEach((panel) => {
      if (typeof panel.refresh === 'function') {
        panel.refresh();
      }
    });
  }

  /** A panel saved its own settings (the organization address): Recent changes now lists them. */
  handleSettingsSaved() {
    this.loadChanges();
  }

  handleSearchSelect(event) {
    if (event.detail && event.detail.section) {
      const sameSection = this.selectedSection === event.detail.section;
      this.selectedSection = event.detail.section;
      this.openBoxFor(
        event.detail.section,
        boxOf(this.sections, event.detail.section, event.detail.key)
      );
      this.focusKey = this.visibleKeyFor(event.detail.section, event.detail.key);
      if (sameSection) {
        // Nothing re-renders when the section is already open, so go to the row now.
        this.focusChosenSetting();
      }
    }
  }

  /** A setting hidden behind a panel is found on that panel, so a search for it lands there. */
  visibleKeyFor(sectionName, id) {
    const section = this.sections.find((candidate) => candidate.name === sectionName);
    const setting = rowIn(section, id);
    const panel = setting && panelRowFor(section, setting.key);
    return panel ? rowId(panel) : id;
  }

  // The admin guide says a search result takes you to the setting, not just its section, so
  // once the section has rendered the chosen row is scrolled to and focused.
  focusChosenSetting() {
    if (!this.focusKey) {
      return;
    }
    const key = this.focusKey;
    const row = Array.from(this.template.querySelectorAll('[data-key]')).find(
      (candidate) => candidate.dataset.key === key
    );
    if (!row) {
      return;
    }
    this.focusKey = undefined;
    if (typeof row.scrollIntoView === 'function') {
      row.scrollIntoView({ block: 'center' });
    }
    if (typeof row.focus === 'function') {
      row.focus();
    }
  }

  /** Scrolls to the box a link named and moves focus to its heading, once it has rendered. */
  scrollToChosenBox() {
    if (!this.focusBox) {
      return;
    }
    const box = Array.from(this.template.querySelectorAll('[data-box]')).find(
      (candidate) => candidate.dataset.box === this.focusBox
    );
    if (!box) {
      return;
    }
    this.focusBox = undefined;
    if (typeof box.scrollIntoView === 'function') {
      box.scrollIntoView({ block: 'start' });
    }
    const heading = box.querySelector('h2');
    if (heading && typeof heading.focus === 'function') {
      heading.focus();
    }
  }

  /** The setting row with this id (rowId), in any section. */
  settingFor(id) {
    for (const section of this.sections) {
      const found = rowIn(section, id);
      if (found) {
        return found;
      }
    }
    return undefined;
  }

  /**
   * Records an edit, and tells a screen reader how many rows it showed or hid elsewhere on the
   * page (a switch whose Shown When rows appear below it).
   */
  setPending(id, value) {
    const before = this.hiddenRowKeys;
    this.pending = { ...this.pending, [id]: value };
    const after = this.hiddenRowKeys;
    const shown = [...before].filter((hidden) => !after.has(hidden)).length;
    const hidden = [...after].filter((nowHidden) => !before.has(nowHidden)).length;
    if (shown > 0) {
      this.statusMessage =
        shown === 1
          ? helpText('Core', 'Core_Settings_RowsShownOne')
          : helpText('Core', 'Core_Settings_RowsShownMany', shown);
    } else if (hidden > 0) {
      this.statusMessage =
        hidden === 1
          ? helpText('Core', 'Core_Settings_RowsHiddenOne')
          : helpText('Core', 'Core_Settings_RowsHiddenMany', hidden);
    }
  }

  async handleChange(event) {
    const target = event.target;
    const key = target.dataset.key;
    const kind = target.dataset.kind;
    let value;
    if (kind === 'Checkbox') {
      value = target.checked;
      const confirmation = value === true ? confirmationFor(this.settingFor(key)) : null;
      if (confirmation && (await BarnConfirmModal.open(confirmation)) !== true) {
        // Cancelled: the box goes back to off and nothing is saved.
        target.checked = false;
        return;
      }
    } else if (kind === 'Picklist') {
      value = event.detail.value;
    } else if (kind === 'Record') {
      value = event.detail.recordId || '';
    } else if (kind === 'RecordTypeList') {
      value = (event.detail.value || []).join(',');
    } else {
      value = event.target.value;
    }
    this.setPending(key, value);
    this.message = undefined;
  }

  handleDiscard() {
    this.pending = {};
    this.message = undefined;
  }

  /**
   * A pending number on a row its Shown When hides now, outside its range: the page cannot mark
   * it, so the message names the row and the setting that shows it. Undefined when there is none.
   */
  hiddenOutOfRange() {
    const hidden = this.hiddenRowKeys;
    for (const id of Object.keys(this.pending)) {
      const setting = hidden.has(id) ? this.settingFor(id) : undefined;
      if (!setting || setting.dataType !== 'Number') {
        continue;
      }
      const raw = this.pending[id];
      const value = raw === '' || raw === null || raw === undefined ? NaN : Number(raw);
      if (Number.isNaN(value)) {
        continue;
      }
      const low = setting.minValue;
      const high = setting.maxValue;
      const outside =
        (low !== null && low !== undefined && value < low) ||
        (high !== null && high !== undefined && value > high);
      if (outside) {
        const waitsOn = waitsOnText(setting, this.sections);
        return helpText(
          'Core',
          'Core_Settings_HiddenNumberOutOfRange',
          setting.label,
          low === null || low === undefined ? '' : low,
          high === null || high === undefined ? '' : high,
          waitsOn
        );
      }
    }
    return undefined;
  }

  async handleSave() {
    const defaults = this.keepableDefaults;
    if (!this.canEdit || (!this.isDirty && Object.keys(defaults).length === 0)) {
      return;
    }
    // A number outside its range is marked on the box and nothing is sent; the
    // server refuses it too, for anyone who saves another way.
    const numbers = Array.from(
      this.template.querySelectorAll('lightning-input[data-kind="Number"]')
    );
    const invalid = numbers.filter((input) => input.reportValidity() === false);
    if (invalid.length > 0) {
      this.showMessage(this.labels.outOfRange, 'error');
      return;
    }
    // A number edited and then hidden by its Shown When has no box to mark, so it is named.
    const hiddenProblem = this.hiddenOutOfRange();
    if (hiddenProblem) {
      this.showMessage(hiddenProblem, 'error');
      return;
    }
    // One send: the pending edits and the section's keepable defaults, as Keep This Setting
    // would send each of them.
    await this.send({ ...defaults, ...this.pending });
  }

  /**
   * Keeps the default a row shows as a saved choice (RM1): the shown value goes through the
   * same save as a value chosen by hand, so the permission, validation, change history and
   * any follow-on work are the same. Other unsaved edits stay on the page.
   */
  async handleKeepDefault(event) {
    const key = event.currentTarget.dataset.keep;
    const setting = rowIn(this.currentSection, key);
    if (
      !this.canEdit ||
      !setting ||
      !setting.unsavedDefault ||
      setting.detectionMayChange ||
      setting.defaultText
    ) {
      return;
    }
    await this.send({ [key]: setting.value });
  }

  /**
   * Fills a blank row with Company Information's value as an unsaved edit, so it is saved (or
   * discarded) with the save bar like any value typed by hand.
   */
  handleUseSuggestion(event) {
    const key = event.currentTarget.dataset.suggest;
    const setting = rowIn(this.currentSection, key);
    if (!this.canEdit || !setting || !setting.suggestedValue) {
      return;
    }
    this.setPending(key, setting.suggestedValue);
    this.message = undefined;
  }

  /** Saves the given values, then leaves on the page only the edits that were not sent. */
  async send(values) {
    this.saving = true;
    try {
      const model = await saveSettings({ values });
      this.applyModel(model);
      const remaining = { ...this.pending };
      Object.keys(values).forEach((key) => delete remaining[key]);
      this.pending = remaining;
      this.refreshPanels();
      const outcome = await this.followSave(model && model.deploymentId);
      if (outcome === 'Succeeded') {
        this.showMessage(this.labels.saved, 'success');
        await this.loadChanges();
      }
    } catch (error) {
      this.showMessage(this.readError(error) || this.labels.saveError, 'error');
    } finally {
      this.saving = false;
    }
  }

  readError(error) {
    if (error && error.body && error.body.message) {
      return error.body.message;
    }
    return undefined;
  }
}
