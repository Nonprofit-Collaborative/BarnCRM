import { rowId } from './settingsShownWhen';

/**
 * The box (SettingSections.LIMITS_AND_RETENTION) that holds a page's batch sizes, run limits
 * and keep-for-days values.
 */
export const LIMITS_BOX = 'Limits and Retention';

/**
 * The boxes shown last on their page and closed until opened: Limits and Retention, and the
 * boxes some pages name for the same kind of rows (cutoffs, due days, send and sign-in limits).
 * scripts/ci/check-custom-metadata.py reads this list from here, so it is written once.
 */
export const CLOSED_BOXES = [LIMITS_BOX, 'Thresholds and Retention', 'Request Due Dates', 'Limits'];

function isClosedBox(name) {
  const wanted = String(name || '').toLowerCase();
  return CLOSED_BOXES.some((box) => box.toLowerCase() === wanted);
}

/**
 * A page's rows as boxes (sub-sections): `[{ id, label, rows, collapsible }]`. Each row names
 * its box (`box`, from the row's Box); a row that names none is in the box titled with the
 * page's name. Boxes come in the order of their first row (rows arrive in Sort Order), except
 * the closed boxes (CLOSED_BOXES), which are always last and collapsible. No row is ever
 * dropped.
 *
 * A box's id is its name, never translated: a link may name it instead of a page, and the
 * console then opens the page it is on and scrolls to it.
 */
export function groupRows(pageName, rows) {
  const boxes = [];
  rows.forEach((row) => {
    const name = row.box || pageName;
    let box = boxes.find((candidate) => candidate.id.toLowerCase() === String(name).toLowerCase());
    if (!box) {
      box = { id: name, label: name, rows: [], collapsible: isClosedBox(name) };
      boxes.push(box);
    }
    box.rows.push(row);
  });
  return [...boxes.filter((box) => !box.collapsible), ...boxes.filter((box) => box.collapsible)];
}

/**
 * The page and box a link names, when it names a box rather than a page, among the sections
 * the console has (`{ name, settings }`): `{ page, box }`, else undefined. Capitals and
 * spacing are ignored.
 */
export function findBox(sections, requested) {
  const wanted = String(requested || '')
    .trim()
    .toLowerCase();
  if (!wanted) {
    return undefined;
  }
  for (const section of sections) {
    const row = (section.settings || []).find(
      (setting) => setting.box && setting.box.toLowerCase() === wanted
    );
    if (row) {
      return { page: section.name, box: row.box };
    }
  }
  return undefined;
}

/** The box a setting shows in on its page, by its row id (rowId), among these sections. */
export function boxOf(sections, sectionName, id) {
  const section = sections.find((candidate) => candidate.name === sectionName);
  const setting = section && (section.settings || []).find((candidate) => rowId(candidate) === id);
  return setting ? setting.box || section.name : undefined;
}

export { isClosedBox };
