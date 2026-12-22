import { LightningElement, wire, track } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import Toast from 'lightning/toast';
import BarnConfirmModal from 'c/barnConfirmModal';

import getAccessOverview from '@salesforce/apex/AccessController.getAccessOverview';
import searchUsersApex from '@salesforce/apex/AccessController.searchUsers';
import assignRoleApex from '@salesforce/apex/AccessController.assignRole';
import removeRoleApex from '@salesforce/apex/AccessController.removeRole';
import assignAddOnApex from '@salesforce/apex/AccessController.assignAddOn';
import removeAddOnApex from '@salesforce/apex/AccessController.removeAddOn';

import ADD_BUTTON from '@salesforce/label/c.Core_Access_AddButton';
import ADD_ON_ADD_BUTTON from '@salesforce/label/c.Core_Access_AddOnAddButton';
import ADD_ON_LABEL from '@salesforce/label/c.Core_Access_AddOnLabel';
import ADD_ON_PICKER_PLACEHOLDER from '@salesforce/label/c.Core_Access_AddOnPickerPlaceholder';
import ADD_ONS_HEADING from '@salesforce/label/c.Core_Access_AddOnsHeading';
import AUTOMATIC_ACCESS_LINK from '@salesforce/label/c.Core_Access_AutomaticAccessLink';
import CANCEL_BUTTON from '@salesforce/label/c.Core_CmdtManager_CancelButton';
import CONFIRM_ADD_TITLE from '@salesforce/label/c.Core_Access_AddButton';
import CONFIRM_REMOVE_TITLE from '@salesforce/label/c.Core_Access_ConfirmRemoveTitle';
import CREATE_USER_LINK from '@salesforce/label/c.Core_Access_CreateUserLink';
import LOADING_ROLES from '@salesforce/label/c.Core_Access_LoadingRoles';
import PAGE_TITLE from '@salesforce/label/c.Core_Access_PageTitle';
import OPEN_ACCESS_EXPLORER from '@salesforce/label/c.Core_Access_OpenAccessExplorer';
import canManageSettings from '@salesforce/customPermission/Manage_BarnCRM_Settings';
import getAccessExplorerUrl from '@salesforce/apex/AccessController.getAccessExplorerUrl';
import REMOVE_BUTTON from '@salesforce/label/c.Core_Find_Remove';
import ROLE_LABEL from '@salesforce/label/c.Core_Access_RoleLabel';
import ROLE_PICKER_PLACEHOLDER from '@salesforce/label/c.Core_Access_RolePickerPlaceholder';
import SEARCH_LABEL from '@salesforce/label/c.Core_Access_SearchLabel';
import SEARCH_PLACEHOLDER from '@salesforce/label/c.Core_Access_SearchPlaceholder';
import REMOVE_PERSON from '@salesforce/label/c.Core_Access_RemovePerson';
import TOAST_ERROR_TITLE from '@salesforce/label/c.Core_Access_ToastErrorTitle';
import TOAST_SUCCESS_TITLE from '@salesforce/label/c.Core_SetupAssistant_DoneBadge';
import USERS_IN_ROLE from '@salesforce/label/c.Core_Access_UsersInRole';
import NEW_TAB from '@salesforce/label/c.Core_Kit_NewTab';
import ORGANIZATIONS_HEADING from '@salesforce/label/c.Core_Access_OrganizationsHeading';
import OPEN_IN_SETUP from '@salesforce/label/c.Core_SetupNote_OpenInSetup';
import { setupPath } from 'c/setupLinks';
import { helpText, isHelpLoaded, loadHelp } from 'c/barnHelpText';

const ADMIN_ROLE = 'BarnCRM_Admin_Group';
const SETUP_USERS_PAGE = setupPath('users');
const SETUP_PERMISSION_SETS_PAGE = setupPath('permissionSets');
// Which record type new organizations use (AccessController.ORGANIZATION_TYPE_*), by its sentence.
const ORGANIZATION_TYPE_TEXT = {
  Shipped: () => helpText('Core', 'Core_Access_OrganizationsShipped'),
  None: () => helpText('Core', 'Core_Access_OrganizationsNone'),
  Own: () => helpText('Core', 'Core_Access_OrganizationsOwn')
};
// User access policies cannot be created from a package, so this opens the guide with the exact definitions.
const AUTOMATIC_ACCESS_GUIDE =
  'https://github.com/Nonprofit-Collaborative/BarnCRM/blob/main/docs/admin-guide/automatic-access.md';
const MINIMUM_SEARCH_LENGTH = 2;

/**
 * Squeezes any run of whitespace down to one space. A role description comes from the
 * permission set group's own description element, where the source file may have wrapped
 * it across lines, and the line breaks are not part of the sentence.
 *
 * @param {string} text the text to tidy
 * @returns {string} the same words on one line
 */
function oneLine(text) {
  return text ? text.replace(/\s+/g, ' ').trim() : '';
}

/**
 * Fills the numbered slots in a Custom Label, so that "{0} now has the {1} role."
 * becomes a sentence about a real person.
 *
 * @param {string} template the label text
 * @param {Array<string>} values the values to put in the slots, in order
 * @returns {string} the finished sentence
 */
function format(template, values) {
  return values.reduce(
    (text, value, index) => text.replace(new RegExp(`\\{${index}\\}`, 'g'), () => String(value)),
    template
  );
}

export default class AccessManager extends LightningElement {
  helpReady = isHelpLoaded('Core');

  connectedCallback() {
    if (!this.helpReady) {
      loadHelp('Core').then(() => {
        this.helpReady = true;
      });
    }
  }

  labels = {
    newTab: NEW_TAB,
    organizationsHeading: ORGANIZATIONS_HEADING,
    openInSetup: OPEN_IN_SETUP,
    addButton: ADD_BUTTON,
    addOnAddButton: ADD_ON_ADD_BUTTON,
    addOnLabel: ADD_ON_LABEL,
    addOnPickerPlaceholder: ADD_ON_PICKER_PLACEHOLDER,
    get addOnsDescription() {
      return helpText('Core', 'Core_Access_AddOnsDescription');
    },
    addOnsHeading: ADD_ONS_HEADING,
    get changeReadOnlyNotice() {
      return helpText('Core', 'Core_Access_ErrorNeedsAccessManager');
    },
    get noOneHasAddOn() {
      return helpText('Core', 'Core_Access_NoOneHasAddOn');
    },
    get automaticAccessHelp() {
      return helpText('Core', 'Core_Access_AutomaticAccessHelp');
    },
    automaticAccessLink: AUTOMATIC_ACCESS_LINK,
    cancelButton: CANCEL_BUTTON,
    confirmAddTitle: CONFIRM_ADD_TITLE,
    confirmRemoveTitle: CONFIRM_REMOVE_TITLE,
    get createUserHelp() {
      return helpText('Core', 'Core_Access_CreateUserHelp');
    },
    createUserLink: CREATE_USER_LINK,
    loadingRoles: LOADING_ROLES,
    get noOneInRole() {
      return helpText('Core', 'Core_Access_NoOneInRole');
    },
    get pageDescription() {
      return helpText('Core', 'Core_Access_PageDescription');
    },
    pageTitle: PAGE_TITLE,
    openAccessExplorer: OPEN_ACCESS_EXPLORER,
    get readOnlyNotice() {
      return helpText('Core', 'Core_Access_ReadOnlyNotice');
    },
    removeButton: REMOVE_BUTTON,
    roleLabel: ROLE_LABEL,
    rolePickerPlaceholder: ROLE_PICKER_PLACEHOLDER,
    searchLabel: SEARCH_LABEL,
    get searchNoResults() {
      return helpText('Core', 'Core_Access_SearchNoResults');
    },
    searchPlaceholder: SEARCH_PLACEHOLDER,
    get selfRemovalWarning() {
      return helpText('Core', 'Core_Access_SelfRemovalWarning');
    },
    usersInRole: USERS_IN_ROLE
  };

  setupUsersPage = SETUP_USERS_PAGE;
  automaticAccessGuide = AUTOMATIC_ACCESS_GUIDE;

  @track roles = [];
  @track assignments = [];
  @track searchResults = [];
  @track addOns = [];
  @track addOnAssignments = [];

  canManage = false;
  canChangeAccess = false;
  selectedAddOn = '';
  currentUserId;
  loadError;
  isLoading = true;
  working = false;

  searchTerm = '';
  highlightedIndex = -1;
  selectedUser;
  selectedRole = '';
  /** The person just given access, whose standard Salesforce access the page checks. */
  checkedUserId;

  overviewResult;
  pendingSearchTerm;

  /**
   * Org Optimizer opened on Access Explorer; only for people who can open it, and only
   * while the Org Optimizer module is installed.
   */
  accessExplorerUrl;

  @wire(getAccessExplorerUrl)
  wiredOpenLink({ data }) {
    this.accessExplorerUrl = data && canManageSettings ? data : undefined;
  }

  @wire(getAccessOverview)
  handleOverview(response) {
    this.overviewResult = response;
    const { data, error } = response;
    if (data) {
      this.isLoading = false;
      this.canManage = data.canManage;
      this.currentUserId = data.currentUserId;
      this.roles = data.roles || [];
      this.assignments = data.assignments || [];
      this.canChangeAccess = Boolean(data.canChangeAccess);
      this.addOns = data.addOns || [];
      this.addOnAssignments = data.addOnAssignments || [];
      this.organizationTypeKind = data.organizationTypeKind;
      this.organizationTypeLabel = data.organizationTypeLabel;
      this.loadError = data.success ? undefined : data.message;
    } else if (error) {
      this.isLoading = false;
      this.loadError = helpText('Core', 'Core_Access_ErrorUnexpected');
    }
  }

  organizationTypeKind;
  organizationTypeLabel;
  permissionSetsUrl = SETUP_PERMISSION_SETS_PAGE;

  /** Who can create organizations, by the record type they use, or null while unknown. */
  get organizationTypeText() {
    const sentence = ORGANIZATION_TYPE_TEXT[this.organizationTypeKind];
    if (!sentence) {
      return null;
    }
    return sentence().replace('{0}', this.organizationTypeLabel || '');
  }

  /** The org's own record type is given in Setup, so the page links there. */
  get showOrganizationSetupLink() {
    return this.organizationTypeKind === 'Own';
  }

  /** @returns {boolean} true while the page has nothing to show yet */
  get showSpinner() {
    return this.isLoading || this.working;
  }

  /** @returns {boolean} true when the person may not change roles */
  get isReadOnly() {
    return !this.canManage;
  }

  /** @returns {Array<object>} one card per role, with the people who hold it */
  get roleCards() {
    const usersByRole = {};
    this.assignments.forEach((entry) => {
      usersByRole[entry.roleDeveloperName] = entry.users || [];
    });
    return this.roles.map((role) => {
      const users = (usersByRole[role.developerName] || []).map((person) => ({
        ...person,
        removeLabel: format(REMOVE_PERSON, [person.name])
      }));
      return {
        developerName: role.developerName,
        label: role.label,
        description: oneLine(role.description),
        users,
        hasUsers: users.length > 0,
        count: users.length,
        heading: `${role.label} (${users.length})`
      };
    });
  }

  /** @returns {boolean} true when there is at least one extra permission to show */
  get hasAddOns() {
    return this.addOns.length > 0;
  }

  /** @returns {boolean} true when the person may give and remove roles and extra permissions */
  get showChangeControls() {
    return this.canManage && this.canChangeAccess;
  }

  /**
   * @returns {boolean} true when the person may manage settings but lacks Assign Permission
   * Sets, so the page explains BarnCRM Access Manager (without Manage BarnCRM Settings the
   * read-only notice says it instead)
   */
  get showChangeReadOnly() {
    return this.canManage && !this.canChangeAccess;
  }

  /** @returns {Array<object>} one card per extra permission, with the people given it */
  get addOnCards() {
    const usersByName = {};
    this.addOnAssignments.forEach((entry) => {
      usersByName[entry.permissionSetName] = entry.users || [];
    });
    return this.addOns.map((addOn) => {
      const users = (usersByName[addOn.developerName] || []).map((person) => ({
        ...person,
        removeLabel: format(REMOVE_PERSON, [person.name])
      }));
      return {
        developerName: addOn.developerName,
        label: addOn.label,
        description: oneLine(addOn.description),
        warning: addOn.isDestructive ? addOn.warning : '',
        users,
        hasUsers: users.length > 0,
        heading: `${addOn.label} (${users.length})`
      };
    });
  }

  /** @returns {Array<object>} the extra permissions as options for their picker */
  get addOnOptions() {
    return this.addOns.map((addOn) => ({ label: addOn.label, value: addOn.developerName }));
  }

  /** @returns {object|undefined} the extra permission chosen in the picker */
  get chosenAddOn() {
    return this.addOns.find((addOn) => addOn.developerName === this.selectedAddOn);
  }

  /** @returns {string} what the chosen extra permission grants, shown under the picker */
  get chosenAddOnDescription() {
    return this.chosenAddOn ? oneLine(this.chosenAddOn.description) : '';
  }

  /** @returns {string} the warning for a chosen extra permission that removes data */
  get chosenAddOnWarning() {
    return this.chosenAddOn && this.chosenAddOn.isDestructive ? this.chosenAddOn.warning : '';
  }

  /** @returns {boolean} true while the Give permission button should stay disabled */
  get canSubmitAddOnDisabled() {
    return !(this.selectedUser && this.selectedAddOn) || this.working;
  }

  /** @returns {Array<object>} the five roles as options for the role picker */
  get roleOptions() {
    return this.roles.map((role) => ({ label: role.label, value: role.developerName }));
  }

  /** @returns {boolean} true when a search has run and matched nobody */
  get showNoResults() {
    return (
      this.searchTerm.trim().length >= MINIMUM_SEARCH_LENGTH &&
      this.searchResults.length === 0 &&
      !this.selectedUser
    );
  }

  /** @returns {boolean} true when there are people to choose from */
  get hasSearchResults() {
    return this.searchResults.length > 0;
  }

  /** @returns {Array<object>} the search results, with the highlighted one marked */
  get searchOptions() {
    return this.searchResults.map((person, index) => ({
      ...person,
      optionId: `access-option-${index}`,
      optionClass:
        index === this.highlightedIndex
          ? 'slds-listbox__option slds-listbox__option_entity slds-has-focus'
          : 'slds-listbox__option slds-listbox__option_entity'
    }));
  }

  /** @returns {string} the id of the highlighted option, for screen readers */
  get activeOptionId() {
    return this.highlightedIndex >= 0 ? `access-option-${this.highlightedIndex}` : '';
  }

  /** @returns {string} whether the search list is open, for screen readers */
  get listboxExpanded() {
    return this.hasSearchResults ? 'true' : 'false';
  }

  /** @returns {boolean} true when both a person and a role have been chosen */
  get canSubmit() {
    return Boolean(this.selectedUser && this.selectedRole) && !this.working;
  }

  /** @returns {boolean} true while the Give access button should stay disabled */
  get canSubmitDisabled() {
    return !this.canSubmit || !this.canChangeAccess;
  }

  /**
   * @param {object} action the change about to be confirmed
   * @returns {boolean} true when the person is about to remove their own admin role
   */
  isSelfRemoval(action) {
    return (
      !action.isAssign &&
      action.roleDeveloperName === ADMIN_ROLE &&
      action.userId === this.currentUserId
    );
  }

  /**
   * Searches once at least two characters have been typed, so that an empty or almost
   * empty box does not ask the org for everyone.
   *
   * @param {Event} event the input event from the search box
   */
  handleSearchChange(event) {
    this.searchTerm = event.target.value || '';
    this.selectedUser = undefined;
    this.highlightedIndex = -1;
    if (this.searchTerm.trim().length < MINIMUM_SEARCH_LENGTH) {
      this.searchResults = [];
      this.pendingSearchTerm = undefined;
      return;
    }
    this.runSearch();
  }

  /**
   * Asks Apex for people matching what has been typed. The term the request was made
   * for is remembered, so that a slow answer to an earlier keystroke cannot replace the
   * answer to a later one.
   */
  runSearch() {
    const term = this.searchTerm.trim();
    this.pendingSearchTerm = term;
    searchUsersApex({ term })
      .then((result) => {
        if (this.pendingSearchTerm !== term) {
          return;
        }
        this.searchResults = result && result.success ? result.users || [] : [];
        if (result && !result.success) {
          this.showError(result.message);
        }
      })
      .catch(() => {
        if (this.pendingSearchTerm !== term) {
          return;
        }
        this.searchResults = [];
        this.showError(helpText('Core', 'Core_Access_ErrorUnexpected'));
      });
  }

  /**
   * Moves through the list of people with the arrow keys, chooses one with Enter, and
   * closes the list with Escape.
   *
   * @param {KeyboardEvent} event the key that was pressed in the search box
   */
  handleSearchKeyDown(event) {
    if (!this.hasSearchResults) {
      return;
    }
    if (event.key === 'ArrowDown') {
      event.preventDefault();
      this.highlightedIndex = (this.highlightedIndex + 1) % this.searchResults.length;
    } else if (event.key === 'ArrowUp') {
      event.preventDefault();
      this.highlightedIndex =
        (this.highlightedIndex - 1 + this.searchResults.length) % this.searchResults.length;
    } else if (event.key === 'Enter' && this.highlightedIndex >= 0) {
      event.preventDefault();
      this.chooseUser(this.searchResults[this.highlightedIndex]);
    } else if (event.key === 'Escape') {
      this.searchResults = [];
      this.highlightedIndex = -1;
    }
  }

  /**
   * Chooses the person whose name was clicked.
   *
   * @param {Event} event the click on one of the search results
   */
  handleUserSelect(event) {
    const userId = event.currentTarget.dataset.userId;
    const person = this.searchResults.find((candidate) => candidate.userId === userId);
    if (person) {
      this.chooseUser(person);
    }
  }

  /**
   * Remembers the chosen person and closes the search list.
   *
   * @param {object} person the person who was chosen
   */
  chooseUser(person) {
    this.selectedUser = person;
    this.searchTerm = person.name;
    this.searchResults = [];
    this.highlightedIndex = -1;
  }

  /**
   * Remembers the chosen role.
   *
   * @param {Event} event the change event from the role picker
   */
  handleRoleChange(event) {
    this.selectedRole = event.detail.value;
  }

  /** Asks the person to confirm giving the chosen role to the chosen person. */
  handleAddClick() {
    if (!this.selectedUser || !this.selectedRole) {
      this.showError(helpText('Core', 'Core_Access_ErrorInvalidInput'));
      return Promise.resolve();
    }
    return this.confirmAndRun({
      isAssign: true,
      userId: this.selectedUser.userId,
      userName: this.selectedUser.name,
      roleDeveloperName: this.selectedRole,
      roleLabel: this.roleLabelFor(this.selectedRole)
    });
  }

  /**
   * Asks the person to confirm taking a role away.
   *
   * @param {Event} event the click on a Remove button
   */
  handleRemoveClick(event) {
    const { userId, userName, role } = event.currentTarget.dataset;
    return this.confirmAndRun({
      isAssign: false,
      userId,
      userName,
      roleDeveloperName: role,
      roleLabel: this.roleLabelFor(role)
    });
  }

  /**
   * Remembers the chosen extra permission.
   *
   * @param {Event} event the change event from the extra permission picker
   */
  handleAddOnChange(event) {
    this.selectedAddOn = event.detail.value;
  }

  /** Asks the person to confirm giving the chosen extra permission to the chosen person. */
  handleAddOnAddClick() {
    if (!this.selectedUser || !this.selectedAddOn) {
      this.showError(helpText('Core', 'Core_Access_ErrorInvalidInput'));
      return Promise.resolve();
    }
    return this.confirmAndRun(
      this.addOnAction(true, this.selectedUser.userId, this.selectedUser.name, this.selectedAddOn)
    );
  }

  /**
   * Asks the person to confirm taking an extra permission away.
   *
   * @param {Event} event the click on a Remove button on an extra permission card
   */
  handleAddOnRemoveClick(event) {
    const { userId, userName, addOn } = event.currentTarget.dataset;
    return this.confirmAndRun(this.addOnAction(false, userId, userName, addOn));
  }

  /**
   * Describes a change to an extra permission in the same shape as a change to a role.
   *
   * @param {boolean} isAssign true to give it, false to take it away
   * @param {string} userId the person's Id
   * @param {string} userName the person's name
   * @param {string} developerName the extra permission's API name
   * @returns {object} the change
   */
  addOnAction(isAssign, userId, userName, developerName) {
    const addOn = this.addOns.find((candidate) => candidate.developerName === developerName);
    return {
      isAssign,
      isAddOn: true,
      userId,
      userName,
      roleDeveloperName: developerName,
      roleLabel: addOn ? addOn.label : developerName,
      warning: isAssign && addOn && addOn.isDestructive ? addOn.warning : ''
    };
  }

  /**
   * The wording for one change, by whether it gives or takes away and whether it is a role
   * or an extra permission.
   *
   * @param {object} action the change
   * @returns {object} confirm, success and button wording
   */
  wordingFor(action) {
    if (action.isAddOn) {
      return {
        confirm: action.isAssign
          ? helpText('Core', 'Core_Access_AddOnConfirmAddMessage')
          : helpText('Core', 'Core_Access_AddOnConfirmRemoveMessage'),
        success: action.isAssign
          ? helpText('Core', 'Core_Access_AddOnAssignSuccess')
          : helpText('Core', 'Core_Access_AddOnRemoveSuccess'),
        button: action.isAssign ? this.labels.addOnAddButton : this.labels.removeButton
      };
    }
    return {
      confirm: action.isAssign
        ? helpText('Core', 'Core_Access_ConfirmAddMessage')
        : helpText('Core', 'Core_Access_ConfirmRemoveMessage'),
      success: action.isAssign
        ? helpText('Core', 'Core_Access_AssignSuccess')
        : helpText('Core', 'Core_Access_RemoveSuccess'),
      button: action.isAssign ? this.labels.addButton : this.labels.removeButton
    };
  }

  /**
   * Asks the person to confirm a change in a modal, and carries it out when they do.
   * Cancel, Escape and the close button change nothing.
   *
   * @param {object} action the change: isAssign, isAddOn, userId, userName, roleDeveloperName,
   * roleLabel, and for an extra permission that removes data, warning
   * @returns {Promise} settles once the change is done or declined
   */
  async confirmAndRun(action) {
    const wording = this.wordingFor(action);
    const details = [];
    if (this.isSelfRemoval(action)) {
      details.push(this.labels.selfRemovalWarning);
    }
    if (action.warning) {
      details.push(action.warning);
    }
    const confirmed = await BarnConfirmModal.open({
      size: 'small',
      label: action.isAssign ? this.labels.confirmAddTitle : this.labels.confirmRemoveTitle,
      message: format(wording.confirm, [action.userName, action.roleLabel]),
      details,
      confirmLabel: wording.button,
      cancelLabel: this.labels.cancelButton
    });
    if (confirmed) {
      await this.run(action);
    }
  }

  /**
   * Carries out a confirmed change.
   *
   * @param {object} action the change the person confirmed
   * @returns {Promise} settles once the change is done
   */
  run(action) {
    this.working = true;
    this.checkedUserId = undefined;
    let request;
    if (action.isAddOn) {
      const call = action.isAssign ? assignAddOnApex : removeAddOnApex;
      request = call({ userId: action.userId, permissionSetName: action.roleDeveloperName });
    } else {
      const call = action.isAssign ? assignRoleApex : removeRoleApex;
      request = call({ userId: action.userId, roleDeveloperName: action.roleDeveloperName });
    }
    return request
      .then((result) => {
        if (result && result.success) {
          this.showSuccess(
            format(this.wordingFor(action).success, [action.userName, action.roleLabel])
          );
          this.resetChooser();
          this.checkedUserId = action.isAssign ? action.userId : undefined;
          return refreshApex(this.overviewResult);
        }
        this.showError(result ? result.message : helpText('Core', 'Core_Access_ErrorUnexpected'));
        return null;
      })
      .catch(() => {
        this.showError(helpText('Core', 'Core_Access_ErrorUnexpected'));
      })
      .finally(() => {
        this.working = false;
      });
  }

  /** Empties the person and role choices after a change has been made. */
  resetChooser() {
    this.selectedUser = undefined;
    this.selectedRole = '';
    this.selectedAddOn = '';
    this.searchTerm = '';
    this.searchResults = [];
    this.highlightedIndex = -1;
  }

  /**
   * Finds the label of a role from its DeveloperName.
   *
   * @param {string} developerName the role's DeveloperName
   * @returns {string} the role's label, or its DeveloperName when it is not loaded
   */
  roleLabelFor(developerName) {
    const role = this.roles.find((candidate) => candidate.developerName === developerName);
    return role ? role.label : developerName;
  }

  /**
   * Shows a message saying a change worked.
   *
   * @param {string} message what to say
   */
  showSuccess(message) {
    Toast.show({ label: TOAST_SUCCESS_TITLE, message, variant: 'success' }, this);
  }

  /**
   * Shows a message saying a change did not work.
   *
   * @param {string} message what to say
   */
  showError(message) {
    Toast.show(
      {
        label: TOAST_ERROR_TITLE,
        message: message || helpText('Core', 'Core_Access_ErrorUnexpected'),
        variant: 'error',
        mode: 'sticky'
      },
      this
    );
  }
}
