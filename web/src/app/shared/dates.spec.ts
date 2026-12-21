import { calendarRange, localMidnight, monthIndex, monthKey, tabRange } from './dates';

describe('calendar date filters', () => {
  const today = '2026-12-21';

  it.each([
    ['day', '2026-12-21'], ['week', '2026-12-21'], ['month', '2026-12-01'],
    ['quarter', '2026-10-01'], ['year', '2026-01-01'],
  ] as const)('cuts the current %s off at tomorrow', (unit, from) => {
    expect(calendarRange(unit, today, today)).toEqual({ from, to: '2026-12-22' });
  });

  it('keeps historical periods complete and makes Future open-ended', () => {
    expect(calendarRange('week', '2026-12-18', today)).toEqual({ from: '2026-12-14', to: '2026-12-21' });
    expect(tabRange('2024-02', today)).toEqual({ from: '2024-02-01', to: '2024-03-01' });
    expect(tabRange('2026-12', today)).toEqual({ from: '2026-12-01', to: '2026-12-22' });
    expect(tabRange('future', today)).toEqual({ from: '2026-12-22' });
    expect(tabRange('future', '2026-12-31')).toEqual({ from: '2027-01-01' });
    expect(tabRange('future', '2024-02-28')).toEqual({ from: '2024-02-29' });
  });

  it('sends midnight with the calendar date and its local UTC offset', () => {
    expect(localMidnight(today)).toMatch(/^2026-12-21T00:00:00[+-]\d\d:\d\d$/);
    expect(new Date(localMidnight(today)).getTime()).toBe(new Date(2026, 11, 21).getTime());
  });
});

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
