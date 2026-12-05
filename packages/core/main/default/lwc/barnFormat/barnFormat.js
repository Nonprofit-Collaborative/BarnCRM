/**
 * The small text and date helpers every package's framework-free modules share: no Lightning
 * or Salesforce import, so the same file runs in a browser, a test or another interface. Modules re-export these rather than keep their own copies.
 */

/**
 * A label with every `{0}`, `{1}` and so on replaced by the values, in order. A placeholder with
 * no value given stays as it is; a value given as null or undefined reads as empty text; a
 * missing label reads as empty text. A value is never read again for placeholders.
 */
export function format(template, ...values) {
  return String(template ?? '').replace(/\{(\d+)\}/g, (match, index) => {
    const position = Number(index);
    if (position >= values.length) {
      return match;
    }
    const value = values[position];
    return value === undefined || value === null ? '' : String(value);
  });
}

/** A date as YYYY-MM-DD in the browser's local time; today when none is given. */
export function isoDate(date = new Date()) {
  const two = (number) => String(number).padStart(2, '0');
  return `${date.getFullYear()}-${two(date.getMonth() + 1)}-${two(date.getDate())}`;
}

/**
 * A YYYY-MM-DD date as the locale writes it (medium style), read as a calendar day; null for
 * none, and the text as given when it is not a date or the locale cannot format it.
 */
export function formatDate(iso, locale) {
  if (!iso) {
    return null;
  }
  const [year, month, day] = String(iso).split('-').map(Number);
  if (!year || !month || !day) {
    return String(iso);
  }
  try {
    return new Intl.DateTimeFormat(locale || undefined, {
      dateStyle: 'medium',
      timeZone: 'UTC'
    }).format(new Date(Date.UTC(year, month - 1, day)));
  } catch {
    return String(iso);
  }
}

const HTML_ESCAPES = Object.freeze({
  '&': '&amp;',
  '<': '&lt;',
  '>': '&gt;',
  '"': '&quot;',
  "'": '&#39;'
});

/** A value made safe to place in HTML text or an attribute; empty text for null or undefined. */
export function escapeHtml(value) {
  return value === undefined || value === null
    ? ''
    : String(value).replace(/[&<>"']/g, (character) => HTML_ESCAPES[character]);
}

/** The plain record path, which works as a link's address everywhere until a click is handled. */
export function recordHref(recordId) {
  return recordId ? `/${recordId}` : undefined;
}

/** A custom field or relationship key with a namespace prefix (`<ns>__Hours__c`, `<ns>__Task__r`). */
const PREFIXED_KEY = /^[A-Za-z0-9]+__(?=[A-Za-z0-9_]+__[cr]$)/;

/**
 * A copy of records an Apex method returned as SObjects, with every custom field and relationship
 * key named without its namespace prefix (`Hours__c` for `<ns>__Hours__c`), at any depth. In a
 * managed install the platform serializes SObject keys with the prefix, so a component that reads
 * a row's Hours__c by that name gets nothing there; reading through this copy works with or
 * without the namespace. For display data only: never send the copy back to Apex as an SObject.
 */
export function withoutNamespace(value) {
  if (Array.isArray(value)) {
    return value.map(withoutNamespace);
  }
  if (value === null || typeof value !== 'object') {
    return value;
  }
  const copy = {};
  Object.keys(value).forEach((key) => {
    copy[key.replace(PREFIXED_KEY, '')] = withoutNamespace(value[key]);
  });
  return copy;
}

/**
 * Keeps the change events of a component's inner inputs inside it. lightning-input and its
 * kind send a bubbling, composed `change`, so a parent listening for the component's own
 * `change` also hears each inner one, with the inner detail (a field name or a typed value
 * where a filter document was expected). Call it with `this.template` from the constructor: the
 * inner handlers still run first, and the component's own `change`, sent from its host, is not
 * affected.
 */
export function keepInnerChangesInside(template) {
  template.addEventListener('change', (event) => event.stopPropagation());
}

/** A time or date as its UTC calendar day, YYYY-MM-DD. */
export function utcIsoDate(time) {
  return new Date(time).toISOString().slice(0, 10);
}

/** The share `part` is of `whole`, as a whole percent; 0 when the whole is not above 0. */
export function percent(part, whole) {
  const total = Number(whole) || 0;
  return total > 0 ? Math.round(((Number(part) || 0) * 100) / total) : 0;
}

/** The barnStatusBadge word a map gives a status; `neutral` for a status it does not name. */
export function badgeWord(words, status) {
  return (words && words[status]) || 'neutral';
}

/** Text that is a plain negative decimal and nothing else. */
const NEGATIVE_NUMBER = /^-\d+(\.\d+)?$/;

/**
 * One CSV cell: empty for null or undefined, an object as JSON, quoted when it holds a comma, a
 * quote or a line break. A text value that starts with = + - @ or a tab or carriage return gets
 * a leading single quote, so a spreadsheet shows it as text and never runs it as a formula; a
 * real number, and text that is only a negative number such as "-25.00", is left alone.
 */
export function csvCell(value) {
  if (value === undefined || value === null) {
    return '';
  }
  let text = typeof value === 'object' ? JSON.stringify(value) : String(value);
  if (typeof value !== 'number' && /^[=+\-@\t\r]/.test(text) && !NEGATIVE_NUMBER.test(text)) {
    text = `'${text}`;
  }
  return /[",\r\n]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
}
