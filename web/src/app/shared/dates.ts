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

type CalendarUnit = 'day' | 'week' | 'month' | 'quarter' | 'year';
export interface DateRange { from: string; to?: string }

// All calendar ranges are half-open. Only the period containing today is truncated.
export function calendarRange(unit: CalendarUnit, anchor: string, today: string, weekStartsOn = 1): DateRange {
  let from: string;
  let end: string;
  if (unit === 'day' || unit === 'week') {
    const daysSinceStart = unit === 'week' ? (calendarDay(anchor).getDay() - weekStartsOn + 7) % 7 : 0;
    from = moveDay(anchor, -daysSinceStart);
    end = moveDay(from, unit === 'week' ? 7 : 1);
  } else {
    const months = unit === 'year' ? 12 : unit === 'quarter' ? 3 : 1;
    const index = monthIndex(anchor);
    const start = index - index % months;
    from = monthKey(start) + '-01';
    end = monthKey(start + months) + '-01';
  }
  return { from, to: from <= today && today < end ? moveDay(today, 1) : end };
}

export function tabRange(period: string, today: string): DateRange {
  return period === 'future' ? { from: moveDay(today, 1) } : calendarRange('month', period + '-01', today);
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
