import type { CategoryTotal, Transaction, Wallet } from '../core/api/client';

const digits = new Map<string, number>();
export function precision(currency: string): number {
  if (!digits.has(currency)) {
    const format = new Intl.NumberFormat('en', { style: 'currency', currency });
    digits.set(currency, format.resolvedOptions().maximumFractionDigits ?? 2);
  }
  return digits.get(currency)!;
}

function parseMinor(input: string, currency: string): bigint | null {
  const match = /^(\d+|\d{1,3}(?:,\d{3})+)(?:\.(\d+))?$/.exec(input.trim());
  if (!match) return null;
  const places = precision(currency);
  const fraction = match[2] ?? '';
  if (fraction.length > places) return null;
  const value = BigInt(match[1].replaceAll(',', '') + fraction.padEnd(places, '0'));
  return value <= 9223372036854775807n ? value : null;
}

export function toMinor(input: string, currency: string): bigint | null {
  return parseMinor(input, currency) || null;
}

export function walletMinor(input: string, currency: string, signed = false): bigint | null {
  const value = input.trim();
  const negative = signed && /^[-−]/.test(value);
  const amount = parseMinor(negative ? value.slice(1) : value, currency);
  return negative && amount !== null ? -amount : amount;
}

export function money(minor: bigint, currency: string, showUnit = false, signed = false): string {
  const places = precision(currency);
  const scale = 10n ** BigInt(places);
  const absolute = minor < 0n ? -minor : minor;
  const whole = (absolute / scale).toLocaleString('en-US');
  const fraction = places ? '.' + String(absolute % scale).padStart(places, '0') : '';
  const sign = minor < 0n ? '−' : signed && minor > 0n ? '+' : '';
  const unit = showUnit ? ' ' + (currency === 'VND' ? '₫' : currency) : '';
  return sign + whole + fraction + unit;
}

export function balances(wallets: Pick<Wallet, 'currency' | 'balanceMinor' | 'projectedBalanceMinor'>[], field: 'balanceMinor' | 'projectedBalanceMinor' = 'balanceMinor'): Map<string, bigint> {
  const sums = new Map<string, bigint>();
  for (const w of wallets) sums.set(w.currency, (sums.get(w.currency) ?? 0n) + w[field]);
  return sums;
}

export function byDay(entries: Transaction[]) {
  const days = new Map<string, { date: string; entries: Transaction[]; totals: Map<string, bigint> }>();
  for (const t of entries) {
    if (!days.has(t.localDate)) days.set(t.localDate, { date: t.localDate, entries: [], totals: new Map() });
    const day = days.get(t.localDate)!;
    day.entries.push(t);
    const amount = t.direction === 'inflow' ? t.amountMinor : -t.amountMinor;
    day.totals.set(t.currency, (day.totals.get(t.currency) ?? 0n) + amount);
  }
  return [...days.values()];
}

// Round cumulative boundaries so the segments always cover the entire ring.
export function breakdown(rows: CategoryTotal[], total: bigint) {
  let cumulative = 0n;
  let end = 0;
  return rows.map(row => {
    const start = end;
    cumulative += row.amountMinor;
    end = Number((cumulative * 10000n + total / 2n) / total);
    return { ...row, start, end, percent: Math.round(end / 100) - Math.round(start / 100) };
  });
}
