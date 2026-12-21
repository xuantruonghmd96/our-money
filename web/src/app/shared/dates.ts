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

export function instantFor(value: string, original?: string) {
  const date = original ? new Date(original) : new Date();
  const [year, month, day] = value.split('-').map(Number);
  date.setFullYear(year, month - 1, day);
  return date.toISOString();
}
