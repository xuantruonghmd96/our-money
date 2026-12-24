import type { Category, CategoryTotal, Transaction } from '../../core/api/client';
import { calendarDay, moveDay, periodIndex, periodStart, type CalendarUnit, type DateRange, type Period } from '../../shared/dates';
import { breakdown, money, precision } from '../../shared/money';

export const signedAmount = (entry: Transaction) => entry.direction === 'inflow' ? entry.amountMinor : -entry.amountMinor;

export function activityGroups(entries: Transaction[], keyFor: (entry: Transaction) => string | null) {
  const groups = new Map<string | null, { key: string | null; rows: Transaction[]; net: bigint }>();
  let net = 0n;
  // The transaction endpoint returns most recent entries first, so group insertion order is the recency order.
  for (const entry of entries) {
    const key = keyFor(entry);
    const group = groups.get(key) ?? { key, rows: [], net: 0n };
    const movement = signedAmount(entry);
    group.rows.push(entry);
    group.net += movement;
    net += movement;
    groups.set(key, group);
  }
  return { net, groups: [...groups.values()] };
}

export function categoryBreakdown(rows: CategoryTotal[], catalog: Map<string, Category>, parentId?: string) {
  const grouped = new Map<string, CategoryTotal>();
  for (const row of rows) {
    const category = catalog.get(row.categoryId);
    if (!category) continue;
    if (parentId && category.parentId !== parentId && category.id !== parentId) continue;
    const id = !parentId && category.parentId && catalog.has(category.parentId) ? category.parentId : category.id;
    grouped.set(id, { ...row, categoryId: id, amountMinor: (grouped.get(id)?.amountMinor ?? 0n) + row.amountMinor });
  }
  const items = [...grouped.values()].sort((a, b) => a.amountMinor === b.amountMinor
    ? a.categoryId.localeCompare(b.categoryId) : a.amountMinor > b.amountMinor ? -1 : 1);
  const total = items.reduce((sum, item) => sum + item.amountMinor, 0n);
  return { total, rows: breakdown(items, total) };
}

export function donutCallouts(rows: ReturnType<typeof breakdown>) {
  const rotation = -60 - (rows[0]?.end ?? 0) * 0.018;
  const pointers = rows.map(row => {
    const angle = (rows.length === 1 ? 0 : rotation + (row.start + row.end) * 0.018) * Math.PI / 180;
    const x = 175 + 73 * Math.cos(angle);
    const y = 109 + 73 * Math.sin(angle);
    return { id: row.categoryId, x, y, right: x >= 175 };
  });
  const callouts = [false, true].flatMap(right => {
    // Keep the largest callouts on each side readable on a portrait display.
    const side = pointers.filter(pointer => pointer.right === right).slice(0, 3).sort((a, b) => a.y - b.y);
    let next = 28;
    return side.map((pointer, index) => {
      const y = Math.max(next, Math.min(pointer.y, 190 - (side.length - index - 1) * 58));
      next = y + 58;
      const elbow = right ? 270 : 80;
      const end = right ? 280 : 70;
      return { id: pointer.id, right, top: y / 218 * 100, points: `${pointer.x},${pointer.y} ${elbow},${y} ${end},${y}` };
    });
  });
  return { rotation, callouts };
}

const compact = new Intl.NumberFormat('en', { notation: 'compact', maximumFractionDigits: 1 });
const dayAndMonth = new Intl.DateTimeFormat('en', { month: 'short', day: 'numeric' });
const percentOf = (part: bigint, whole: bigint) => Number(part * 10000n / whole) / 100;

function tickScale(largest: bigint, currency: string) {
  const goal = (largest + 2n) / 3n || 1n;
  const magnitude = 10n ** BigInt(goal.toString().length - 1);
  const step = [magnitude, 2n * magnitude, (5n * magnitude + 1n) / 2n, 5n * magnitude, 10n * magnitude]
    .find(value => value >= goal)!;
  const steps = Number((largest + step - 1n) / step) || 1;
  const max = BigInt(steps) * step;
  const scale = 10n ** BigInt(precision(currency));
  const ticks = Array.from({ length: steps + 1 }, (_, index) => {
    const value = BigInt(index) * step;
    const whole = value / scale;
    return { label: whole >= 1000n ? compact.format(whole) : money(value, currency).replace(/\.0+$/, ''),
      position: percentOf(value, max) };
  });
  return { max, ticks };
}

function bucketUnit(period: Period, from: string, through: string, future: boolean, weekStartsOn: number): CalendarUnit {
  if (!future && period.unit !== 'all' && period.unit !== 'custom') {
    if (period.unit === 'year' || period.unit === 'quarter') return 'month';
    return period.unit === 'month' ? 'week' : 'day';
  }
  return (['day', 'week', 'month', 'year'] as const).find(unit =>
    periodIndex(unit, through, weekStartsOn) - periodIndex(unit, from, weekStartsOn) < 12) ?? 'year';
}

export function activityTrend(entries: Transaction[], period: Period, range: Partial<DateRange>,
  currency: string, weekStartsOn: number, future: boolean) {
  const from = range.from ?? entries.at(-1)?.localDate;
  const through = range.to ? moveDay(range.to, -1) : entries[0]?.localDate ?? from;
  if (!from || !through) return null;

  const unit = bucketUnit(period, from, through, future, weekStartsOn);
  const first = periodIndex(unit, from, weekStartsOn);
  const last = !future && (period.unit === 'quarter' || period.unit === 'year')
    ? first + (period.unit === 'quarter' ? 2 : 11) : periodIndex(unit, through, weekStartsOn);
  // Very long history fits into equally sized groups of calendar years.
  const stride = Math.max(1, Math.ceil((last - first + 1) / 12));
  const amounts = Array<bigint>(Math.ceil((last - first + 1) / stride)).fill(0n);
  for (const entry of entries) {
    const index = Math.floor((periodIndex(unit, entry.localDate, weekStartsOn) - first) / stride);
    if (index >= 0 && index < amounts.length) amounts[index] += entry.amountMinor;
  }
  const largest = amounts.reduce((max, value) => value > max ? value : max, 0n);
  const { max, ticks } = tickScale(largest, currency);
  const count = BigInt(amounts.length);
  const total = amounts.reduce((sum, value) => sum + value, 0n);
  const average = unit === 'month' ? (total + count / 2n) / count : null;
  const bars = amounts.map((value, index) => {
    const start = first + index * stride;
    const startDate = periodStart(unit, start, weekStartsOn);
    const upper = Math.min(last, start + stride - 1);
    const height = percentOf(value, max);
    const amount = money(value, currency);
    if (unit === 'week') {
      const clippedStart = calendarDay(startDate < from ? from : startDate);
      const clippedEnd = calendarDay(upper === last ? through : moveDay(periodStart(unit, upper + 1, weekStartsOn), -1));
      return { height, amount, short: dayAndMonth.format(clippedStart), name: dayAndMonth.formatRange(clippedStart, clippedEnd) };
    }
    const day = calendarDay(startDate);
    const lastDay = periodStart(unit, upper, weekStartsOn);
    const short = unit === 'month' ? day.toLocaleDateString('en', { month: 'short' })
      : unit === 'year' ? String(day.getFullYear()) : dayAndMonth.format(day);
    const name = unit === 'month' ? day.toLocaleDateString('en', { month: 'long' })
      : unit === 'year' && upper > start ? short + '–' + calendarDay(lastDay).getFullYear() : short;
    return { height, amount, short, name };
  });
  return { bars, ticks, average, highest: amounts.indexOf(largest), compact: bars.length > 6 };
}
