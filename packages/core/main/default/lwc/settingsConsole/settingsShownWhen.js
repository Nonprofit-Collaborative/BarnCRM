/**
 * Show-only-when: a setting row whose Shown When names another row and a value shows only
 * while that row holds the value. Framework-free, so it runs anywhere the console's rows do.
 *
 * A Shown When value is `DeveloperName=value`, the value as the console holds it (`true` for a
 * ticked checkbox, otherwise the stored value); several conditions separated by `|` show the
 * row when any one is met. Blank means always shown. The rules:
 * - values are read live, unsaved edits included;
 * - a row also hides while the row it depends on is hidden (chains);
 * - a condition naming a row that is installed but not on the page (`offPage`) is not met,
 *   since that row is hidden; one naming a row that is not installed at all is ignored (met);
 * - hiding never changes a value: a pending edit on a hidden row stays and is saved.
 *
 * Every row is known by its id (`rowId`): its Setting Definition's DeveloperName, unique across
 * every package. Its settings field (`key`) is not: two modules may each have a
 * `Reminders_Enabled__c`, so nothing on the page is looked up by key.
 */

/** A row's id on the page: its DeveloperName, else (a row built without one) its key. */
export function rowId(setting) {
  return (setting && (setting.name || setting.key)) || '';
}

/** The conditions of a Shown When value: `[{ name, value }]`, empty for always shown. */
export function parseShownWhen(text) {
  if (typeof text !== 'string') {
    return [];
  }
  return text
    .split('|')
    .map((part) => part.trim())
    .filter((part) => part)
    .map((part) => {
      const at = part.indexOf('=');
      return at < 0
        ? { name: part, value: '' }
        : { name: part.slice(0, at).trim(), value: part.slice(at + 1).trim() };
    })
    .filter((condition) => condition.name);
}

/** The value the console holds for a row: its unsaved edit, else its shown value, as text. */
export function heldValue(setting, pending) {
  const edits = pending || {};
  const id = rowId(setting);
  const edited = Object.prototype.hasOwnProperty.call(edits, id) && edits[id] !== undefined;
  if (setting.dataType === 'Checkbox') {
    return String(edited ? edits[id] === true : Boolean(setting.checked));
  }
  const value = edited ? edits[id] : setting.value;
  return value === null || value === undefined ? '' : String(value);
}

function same(left, right) {
  return String(left).trim().toLowerCase() === String(right).trim().toLowerCase();
}

/** Every row of every section, by DeveloperName in lower case. */
function rowsByName(sections) {
  const byName = new Map();
  (sections || []).forEach((section) => {
    (section.settings || []).forEach((setting) => {
      if (setting.name) {
        byName.set(String(setting.name).toLowerCase(), setting);
      }
    });
  });
  return byName;
}

/**
 * The ids of the rows hidden now, as a Set.
 *
 * @param sections every section the console has (`{ settings: [{ key, name, shownWhen, dataType, value, checked }] }`)
 * @param pending the unsaved edits, by row id
 * @param offPage the DeveloperNames installed but not on the page (the model's hiddenControllers)
 */
export function hiddenKeys(sections, pending, offPage) {
  const byName = rowsByName(sections);
  const absent = new Set((offPage || []).map((name) => String(name).toLowerCase()));
  const shownByName = new Map();
  const checking = new Set();
  // Set while an answer leans on a row still being worked out (a loop of rows naming each
  // other, which CI refuses). Such an answer is not kept, so no row's result depends on which
  // row of the loop was asked first.
  let inLoop = false;

  const isShown = (setting) => {
    const conditions = parseShownWhen(setting.shownWhen);
    if (conditions.length === 0) {
      return true;
    }
    const own = rowId(setting).toLowerCase();
    if (shownByName.has(own)) {
      return shownByName.get(own);
    }
    if (checking.has(own)) {
      // A loop is a shipping mistake: show rather than hide forever.
      inLoop = true;
      return true;
    }
    checking.add(own);
    const loopBefore = inLoop;
    inLoop = false;
    const shown = conditions.some((condition) => {
      const wanted = condition.name.toLowerCase();
      const controller = byName.get(wanted);
      if (!controller) {
        return !absent.has(wanted);
      }
      return isShown(controller) && same(heldValue(controller, pending), condition.value);
    });
    checking.delete(own);
    if (!inLoop) {
      shownByName.set(own, shown);
    }
    inLoop = loopBefore || inLoop;
    return shown;
  };

  const hidden = new Set();
  (sections || []).forEach((section) => {
    (section.settings || []).forEach((setting) => {
      inLoop = false;
      if (!isShown(setting)) {
        hidden.add(rowId(setting));
      }
    });
  });
  return hidden;
}

/**
 * What a row waits on, for a message that names it: one entry per condition of its Shown When
 * whose row is on the page, `{ label, isCheckbox, valueLabel }`, where `valueLabel` is the
 * choice's label when the row offers one, else the value as written. Empty for a row shown
 * always.
 */
export function dependsOn(setting, sections) {
  const byName = rowsByName(sections);
  const found = [];
  parseShownWhen(setting && setting.shownWhen).forEach((condition) => {
    const controller = byName.get(condition.name.toLowerCase());
    if (!controller) {
      return;
    }
    const option = (controller.options || []).find((choice) => same(choice.value, condition.value));
    found.push({
      label: controller.label,
      isCheckbox: controller.dataType === 'Checkbox',
      valueLabel: option ? option.label : condition.value
    });
  });
  return found;
}
