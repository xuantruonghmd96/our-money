import { Transaction } from '../../core/api/client';
import { debtHistory } from './history';

describe('debt history', () => {
  const base = { type: 'debt', currency: 'VND', participantId: 'minh', participantName: 'Minh' } as Transaction;
  const entries = [
    { ...base, id: 'excluded', includeInReports: false },
    { ...base, id: 'deleted', participantName: null },
    { ...base, id: 'anonymous', participantId: null, participantName: null },
    { ...base, id: 'other', participantId: 'other' },
    { ...base, id: 'foreign', currency: 'USD' },
    { ...base, id: 'expense', type: 'expense' as const },
  ];

  it('shows deleted and missing people together, without mixing namesakes or currencies', () => {
    expect(debtHistory(entries, null, 'VND').map(t => t.id)).toEqual(['deleted', 'anonymous']);
    expect(debtHistory(entries, 'minh', 'VND').map(t => t.id)).toEqual(['excluded']);
    expect(debtHistory(entries, 'minh', 'USD').map(t => t.id)).toEqual(['foreign']);
  });
});
