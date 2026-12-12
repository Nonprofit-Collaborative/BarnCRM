/**
 * Settings search over the rows the console already holds. Framework-free, so it runs anywhere
 * the console's rows do, with no server call: a row matches when the term (trimmed, any case)
 * is in its name, help line, description, page, box or settings field.
 */

/** The text a row is searched by, in lower case. */
function searchable(row) {
  return [row.label, row.helpLine, row.description, row.section, row.box, row.key]
    .filter((part) => typeof part === 'string' && part.trim() !== '')
    .join(' ')
    .toLowerCase();
}

/** The rows that match the term, in the order given; none for a blank term. */
export function matchSettings(rows, term) {
  const needle = typeof term === 'string' ? term.trim().toLowerCase() : '';
  if (!needle) {
    return [];
  }
  return (rows || []).filter((row) => searchable(row).includes(needle));
}
