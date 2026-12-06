/**
 * Scholarships' shared logic in plain JavaScript: a review's weighted total as
 * the reviewer types (Apex recomputes it on save) and the disbursement export's columns, which
 * c/findCsv writes as CSV.
 */

/** Each criterion's score, between 0 and its max, times its weight, added together. */
export function weightedTotal(criteria, scores) {
  let total = 0;
  (criteria || []).forEach((criterion) => {
    const given = Number(scores && scores[criterion.key]);
    const max = Number(criterion.max ?? 10);
    const capped = Number.isFinite(given) ? Math.max(0, Math.min(given, max)) : 0;
    total += capped * Number(criterion.weight ?? 1);
  });
  return Math.round(total * 100) / 100;
}

/** The export's columns: the heading and the row key it reads. */
export const EXPORT_COLUMNS = [
  { label: 'Disbursement', path: 'name' },
  { label: 'Award', path: 'award' },
  { label: 'Recipient', path: 'recipient' },
  { label: 'Payee', path: 'payee' },
  { label: 'Amount', path: 'amount' },
  { label: 'Status', path: 'status' },
  { label: 'Scheduled Date', path: 'scheduled' },
  { label: 'Paid Date', path: 'paid' },
  { label: 'Payment Method', path: 'method' },
  { label: 'Reference', path: 'reference' },
  { label: 'Program', path: 'program' },
  { label: 'Cycle', path: 'cycle' }
];
