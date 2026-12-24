import { calendarRange, type CalendarUnit, localMidnight, monthIndex, monthKey, periodIndex, periodRange, periodStart, restorePeriod } from './dates';
import calendar from '../../../../shared/fixtures/reports/calendar.json';

describe('calendar date filters', () => {
  const today = '2026-12-21';

  it.each(calendar)('resolves $period at $anchor as of $asOf (week start $weekStartsOn)', row => {
    expect(calendarRange(row.period as CalendarUnit, row.anchor, row.asOf, row.weekStartsOn))
      .toEqual({ from: row.from, to: row.to });
  });

  it.each([
    ['day', '2026-12-21'], ['week', '2026-12-21'], ['month', '2026-12-01'],
    ['quarter', '2026-10-01'], ['year', '2026-01-01'],
  ] as const)('cuts the current %s off at tomorrow', (unit, from) => {
    expect(calendarRange(unit, today, today)).toEqual({ from, to: '2026-12-22' });
  });

  it('keeps historical periods complete and makes Future open-ended', () => {
    expect(calendarRange('week', '2026-12-18', today)).toEqual({ from: '2026-12-14', to: '2026-12-21' });
    expect(periodRange(restorePeriod('2024-02'), today, 1)).toEqual({ from: '2024-02-01', to: '2024-03-01' });
    expect(periodRange(restorePeriod('2026-12'), today, 1)).toEqual({ from: '2026-12-01', to: '2026-12-22' });
    expect(periodRange(restorePeriod('future'), today, 1)).toEqual({ from: '2026-12-22' });
    expect(periodRange(restorePeriod('future'), '2026-12-31', 1)).toEqual({ from: '2027-01-01' });
    expect(periodRange(restorePeriod('future'), '2024-02-28', 1)).toEqual({ from: '2024-02-29' });
  });

  it('maps weekly tabs across New Year for each week start', () => {
    for (let start = 0; start < 7; start++) {
      const i = periodIndex('week', '2026-01-01', start);
      expect(periodStart('week', i, start)).toBe(calendarRange('week', '2026-01-01', today, start).from);
      expect(periodStart('week', i + 1, start)).toBe(calendarRange('week', '2026-01-08', today, start).from);
    }
    expect(calendarRange('week', '2026-01-01', today, 0)).toEqual({ from: '2025-12-28', to: '2026-01-04' });
  });

  it('keeps custom dates inclusive and all time unbounded, and ignores invalid storage', () => {
    expect(periodRange(restorePeriod('custom:2024-02-29:2024-02-29'), today, 0))
      .toEqual({ from: '2024-02-29', to: '2024-03-01' });
    expect(periodRange({ unit: 'all' }, today, 0)).toEqual({});
    expect(restorePeriod('custom:2025-02-29:2025-03-01')).toEqual({ unit: 'month' });
    expect(restorePeriod('custom:2026-03-02:2026-03-01')).toEqual({ unit: 'month' });
    expect(periodRange(restorePeriod('quarter:2025-11-30'), today, 1))
      .toEqual({ from: '2025-10-01', to: '2026-01-01' });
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
