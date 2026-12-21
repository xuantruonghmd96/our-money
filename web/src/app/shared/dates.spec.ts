import { monthIndex, monthKey } from './dates';

describe('local calendar months', () => {
  it('crosses year boundaries in both directions without day overflow', () => {
    expect(monthKey(monthIndex('2026-01') - 1)).toBe('2025-12');
    expect(monthKey(monthIndex('2026-12') + 1)).toBe('2027-01');
    expect(monthKey(monthIndex('2024-03') - 1)).toBe('2024-02');
  });

  it('preserves four-digit years across the API range', () => {
    expect(monthIndex('0001-01')).toBe(0);
    expect(monthKey(0)).toBe('0001-01');
    expect(monthKey(9999 * 12 - 1)).toBe('9999-12');
  });
});
