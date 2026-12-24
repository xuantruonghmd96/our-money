const pad = (value: number) => String(value).padStart(2, '0');

export function localDate(date = new Date()): string {
  return [String(date.getFullYear()).padStart(4, '0'), pad(date.getMonth() + 1), pad(date.getDate())].join('-');
}

// Count local calendar months from January 0001 without converting through UTC.
export function monthIndex(month: string): number {
  const [year, number] = month.split('-').map(Number);
  return (year - 1) * 12 + number - 1;
}

export function monthKey(index: number): string {
  return String(Math.floor(index / 12) + 1).padStart(4, '0') + '-' + pad(index % 12 + 1);
}

export function calendarDay(value: string) {
  return new Date(value + 'T12:00:00');
}

export function moveDay(value: string, delta: number) {
  const day = calendarDay(value);
  day.setDate(day.getDate() + delta);
  return localDate(day);
}

export type CalendarUnit = 'day' | 'week' | 'month' | 'quarter' | 'year';
export interface DateRange { from: string; to?: string }

// All calendar ranges are half-open. Only the period containing today is truncated.
export function calendarRange(unit: CalendarUnit, anchor: string, today: string, weekStartsOn = 1): DateRange {
  const index = periodIndex(unit, anchor, weekStartsOn);
  const from = periodStart(unit, index, weekStartsOn);
  const end = periodStart(unit, index + 1, weekStartsOn);
  return { from, to: from <= today && today < end ? moveDay(today, 1) : end };
}

export type Period = { unit: CalendarUnit; anchor?: string } | { unit: 'custom'; from: string; through: string } | { unit: 'all' };

export function isDate(value: string) {
  return /^(?!0000)\d{4}-\d{2}-\d{2}$/.test(value) && localDate(calendarDay(value)) === value;
}

export function restorePeriod(value: string | null): Period {
  const [unit, start, end] = (value ?? '').split(':');
  if (unit === 'all') return { unit };
  if (unit === 'custom' && isDate(start) && isDate(end) && start <= end && end < '9999-12-31')
    return { unit, from: start, through: end };
  if (unit === 'day' || unit === 'week' || unit === 'month' || unit === 'quarter' || unit === 'year')
    return { unit, anchor: start === 'future' || isDate(start) ? start : undefined };
  // Retain the prototype's month selection on upgrade.
  if (unit === 'future' || isDate(unit + '-01'))
    return { unit: 'month', anchor: unit === 'future' ? unit : unit + '-01' };
  return { unit: 'month' };
}

export function isFuture(period: Period, today: string) {
  return 'anchor' in period && !!period.anchor && (period.anchor === 'future' || period.anchor > today);
}

export function periodRange(period: Period, today: string, weekStartsOn: number): Partial<DateRange> {
  if (period.unit === 'all') return {};
  if (period.unit === 'custom') return { from: period.from, to: moveDay(period.through, 1) };
  if (isFuture(period, today)) return { from: moveDay(today, 1) };
  return calendarRange(period.unit, period.anchor ?? today, today, weekStartsOn);
}

// Use calendar days, independent of the length of a local day at DST changes.
// 0001-01-01 was a Monday. The first partial week belongs to index zero.
const firstDay = Date.parse('0001-01-01');
const dayMs = 86_400_000;
const weekOffset = (start: number) => (8 - start) % 7;

export function periodIndex(unit: CalendarUnit, date: string, weekStartsOn: number) {
  if (unit === 'day' || unit === 'week') {
    const day = (Date.parse(date) - firstDay) / dayMs;
    return unit === 'day' ? day : Math.floor((day + weekOffset(weekStartsOn)) / 7);
  }
  return Math.floor(monthIndex(date) / (unit === 'year' ? 12 : unit === 'quarter' ? 3 : 1));
}

export function periodStart(unit: CalendarUnit, index: number, weekStartsOn: number) {
  if (unit === 'day' || unit === 'week') {
    const day = unit === 'day' ? index : Math.max(0, index * 7 - weekOffset(weekStartsOn));
    return new Date(firstDay + day * dayMs).toISOString().slice(0, 10);
  }
  return monthKey(index * (unit === 'year' ? 12 : unit === 'quarter' ? 3 : 1)) + '-01';
}

export function localMidnight(day: string): string {
  const offset = -new Date(day + 'T00:00:00').getTimezoneOffset();
  const minutes = Math.abs(offset);
  return day + 'T00:00:00' + (offset < 0 ? '-' : '+') + pad(Math.floor(minutes / 60)) + ':' + pad(minutes % 60);
}

export function instantFor(value: string, original?: string) {
  const date = original ? new Date(original) : new Date();
  const [year, month, day] = value.split('-').map(Number);
  date.setFullYear(year, month - 1, day);
  return date.toISOString();
}
