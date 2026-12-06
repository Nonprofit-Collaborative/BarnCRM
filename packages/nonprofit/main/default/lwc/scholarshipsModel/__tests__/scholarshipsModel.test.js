import { BYTE_ORDER_MARK, toCsv } from 'c/findCsv';
import { EXPORT_COLUMNS, weightedTotal } from 'c/scholarshipsModel';

describe('c-scholarships-model', () => {
  const criteria = [
    { key: 'need', max: 10, weight: 2 },
    { key: 'essay', max: 10, weight: 1 }
  ];

  it('weighs and caps scores like Apex', () => {
    expect(weightedTotal(criteria, { need: 8, essay: '6' })).toBe(22);
    expect(weightedTotal(criteria, { need: 15, essay: -3 })).toBe(20);
    expect(weightedTotal(criteria, {})).toBe(0);
    expect(weightedTotal(null, null)).toBe(0);
  });

  it('writes the export with the shared CSV writer: a byte order mark, a heading, a guarded formula', () => {
    const csv = toCsv(EXPORT_COLUMNS, [{ name: 'DSB-1', award: '=1+1', amount: 500 }]);
    expect(csv.startsWith(BYTE_ORDER_MARK + 'Disbursement,Award,Recipient,Payee,Amount,')).toBe(
      true
    );
    expect(csv).toContain("\r\nDSB-1,'=1+1,,,500,");
    expect(EXPORT_COLUMNS).toHaveLength(12);
  });
});
