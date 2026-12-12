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
 */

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
  const edited =
    Object.prototype.hasOwnProperty.call(edits, setting.key) && edits[setting.key] !== undefined;
  if (setting.dataType === 'Checkbox') {
    return String(edited ? edits[setting.key] === true : Boolean(setting.checked));
  }
  const value = edited ? edits[setting.key] : setting.value;
  return value === null || value === undefined ? '' : String(value);
}

function same(left, right) {
  return String(left).trim().toLowerCase() === String(right).trim().toLowerCase();
}

/**
 * The keys of the rows hidden now, as a Set.
 *
 * @param sections every section the console has (`{ settings: [{ key, name, shownWhen, dataType, value, checked }] }`)
 * @param pending the unsaved edits, by key
 * @param offPage the DeveloperNames installed but not on the page (the model's hiddenControllers)
 */
export function hiddenKeys(sections, pending, offPage) {
  const byName = new Map();
  (sections || []).forEach((section) => {
    (section.settings || []).forEach((setting) => {
      if (setting.name) {
        byName.set(String(setting.name).toLowerCase(), setting);
      }
    });
  });
  const absent = new Set((offPage || []).map((name) => String(name).toLowerCase()));
  const shownByName = new Map();
  const checking = new Set();

  const isShown = (setting) => {
    const conditions = parseShownWhen(setting.shownWhen);
    if (conditions.length === 0) {
      return true;
    }
    const own = String(setting.name || setting.key).toLowerCase();
    if (shownByName.has(own)) {
      return shownByName.get(own);
    }
    if (checking.has(own)) {
      // A loop of rows naming each other is a shipping mistake: show rather than hide forever.
      return true;
    }
    checking.add(own);
    const shown = conditions.some((condition) => {
      const wanted = condition.name.toLowerCase();
      const controller = byName.get(wanted);
      if (!controller) {
        return !absent.has(wanted);
      }
      return isShown(controller) && same(heldValue(controller, pending), condition.value);
    });
    checking.delete(own);
    shownByName.set(own, shown);
    return shown;
  };

  const hidden = new Set();
  (sections || []).forEach((section) => {
    (section.settings || []).forEach((setting) => {
      if (!isShown(setting)) {
        hidden.add(setting.key);
      }
    });
  });
  return hidden;
}
