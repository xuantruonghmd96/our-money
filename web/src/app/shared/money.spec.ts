import { walletMinor, balances, breakdown, byDay, money, toMinor } from './money';
import { localDate, moveDay } from './dates';
import fixture from '../../../../shared/fixtures/reports/monthly.json';

describe('currency minor units', () => {
  it('parses grouped amounts and keeps all 64 bits', () => {
    expect(toMinor('80,000', 'VND')).toBe(80000n);
    expect(toMinor('10.01', 'USD')).toBe(1001n);
    expect(toMinor('3.6', 'KWD')).toBe(3600n);
    expect(toMinor('9223372036854775807', 'VND')).toBe(9223372036854775807n);
    expect(money(-9223372036854775807n, 'USD', true)).toBe('−92,233,720,368,547,758.07 USD');
    expect(money(0n, 'VND', true)).toBe('0 ₫');
  });

  it('uses shared ledger precision for currencies also supported on Android', () => {
    expect(toMinor('12.34', 'RSD')).toBe(1234n);
    expect(money(1234n, 'RSD')).toBe('12.34');
    expect(toMinor('12.34', 'VND')).toBeNull();
    expect(toMinor('12.345', 'KWD')).toBe(12345n);
  });

  it('rejects non-positive, malformed, fractional and out-of-range amounts', () => {
    for (const value of ['', '-1', '0', '01,20', '1.1', '1e2', '9223372036854775808']) {
      expect(toMinor(value, 'VND')).toBeNull();
    }
    expect(toMinor('0.001', 'USD')).toBeNull();
  });

  it('accepts zero, and signs only on regular wallet opening amounts', () => {
    expect(walletMinor('0', 'VND')).toBe(0n);
    expect(walletMinor('-20.04', 'USD', true)).toBe(-2004n);
    expect(walletMinor('−9,223,372,036,854,775,807', 'VND', true)).toBe(-9223372036854775807n);
    expect(walletMinor('-20', 'VND')).toBeNull();
    expect(walletMinor('2.5', 'VND')).toBeNull();
    expect(walletMinor('-9223372036854775808', 'VND', true)).toBeNull();
  });

  it('never combines balances in different currencies', () => {
    const base = { id: 'cash', name: 'Cash', type: 'regular' as const };
    const wallets = ['USD', 'VND', 'USD'].map(currency =>
      ({ ...base, currency, balanceMinor: 100n, projectedBalanceMinor: 75n, transactionCount: 2 }));
    expect(balances(wallets).get('USD')).toBe(200n);
    expect(balances(wallets).get('VND')).toBe(100n);
    expect(balances(wallets, 'projectedBalanceMinor').get('USD')).toBe(150n);
    expect(balances(wallets, 'projectedBalanceMinor').get('VND')).toBe(75n);
  });
});

describe('shared monthly fixture', () => {
  const transactions = fixture.transactions.map(t => ({
    ...t, amountMinor: BigInt(t.amountMinor), categoryId: t.category, walletId: 'cash',
    type: t.category.startsWith('income.') ? 'income' as const : 'expense' as const,
    direction: t.category.startsWith('income.') ? 'inflow' as const : 'outflow' as const,
    participantId: null, participantName: null, eventId: null, eventName: null, pairedTransactionId: null, transferRate: null, reportFlagOverridden: false,
    note: null, currency: fixture.currency, id: t.occurredAt,
  }));

  it('uses the server direction for debt even when excluded from reports', () => {
    const debt = { ...transactions[0], type: 'debt' as const, includeInReports: false };
    const days = byDay([
      { ...debt, direction: 'inflow', amountMinor: 300n },
      { ...debt, direction: 'outflow', amountMinor: 200n },
    ]);
    expect(days[0].totals.get(debt.currency)).toBe(100n);
  });

  it('groups by local date and includes excluded transactions in balances', () => {
    const days = byDay(transactions);
    expect(days[0].date).toBe('2026-12-01');
    expect(days[1].totals.get(fixture.currency)).toBe(-115000n);
    const balance = days.reduce((sum, day) => sum + day.totals.get(fixture.currency)!, 0n);
    expect(balance).toBe(BigInt(fixture.expected.balanceMinor));
    const included = byDay(transactions.filter(t => t.includeInReports));
    expect(included.reduce((sum, day) => sum + day.totals.get(fixture.currency)!, 0n)).toBe(BigInt(fixture.expected.netMinor));
  });

  it('divides the ring into contiguous segments that sum to 100 percent', () => {
    const totals = fixture.expected.categories;
    const slices = breakdown([
      { categoryId: 'Food', amountMinor: BigInt(totals.Food), type: 'expense' },
      { categoryId: 'expense.other', amountMinor: BigInt(totals['expense.other']), type: 'expense' },
    ], BigInt(fixture.expected.outflowMinor));
    expect(slices.map(s => s.percent)).toEqual([26, 74]);
    expect(slices[1].end).toBe(10000);
    expect(breakdown([], 0n)).toEqual([]);
  });

  it('handles calendar boundaries in local time', () => {
    expect(moveDay('2024-03-01', -1)).toBe('2024-02-29');
    expect(moveDay('2026-12-31', 1)).toBe('2027-01-01');
    expect(localDate(new Date(2026, 11, 1, 0, 1))).toBe('2026-12-01');
  });
});
