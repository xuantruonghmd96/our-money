import { Injectable, computed, inject, signal } from '@angular/core';
import { rxResource, toObservable } from '@angular/core/rxjs-interop';
import { forkJoin, map, of, switchMap } from 'rxjs';
import { ApiClient, Report, Transaction } from './api/client';
import { balances } from '../shared/money';
import { localDate, localMidnight, tabRange } from '../shared/dates';

const selectionKey = 'our-money.selection';
const periodKey = 'our-money.month';

// Scoped to the authenticated shell. Leaving it destroys the data and cancels pending reads.
@Injectable()
export class Ledger {
  private readonly api = inject(ApiClient);
  private readonly selection = signal(sessionStorage.getItem(selectionKey) ?? '');
  readonly today = signal(localDate());
  readonly currentMonth = computed(() => this.today().slice(0, 7));
  private readonly selectedPeriod = signal(sessionStorage.getItem(periodKey));
  readonly period = computed(() => {
    const saved = this.selectedPeriod();
    if (saved === 'future') return saved;
    if (!saved || !/^(?!0000)\d{4}-(0[1-9]|1[0-2])$/.test(saved)) return this.currentMonth();
    return saved > this.currentMonth() ? 'future' : saved;
  });
  readonly future = computed(() => this.period() === 'future');
  // Keep the outgoing list's labels paired with its data during a period change.
  readonly range = computed(() => ({ period: this.period(), ...tabRange(this.period(), this.today()) }));
  private readonly ranges = toObservable(this.range);

  readonly data = rxResource({
    params: () => this.selection(),
    stream: ({ params: selection }) => forkJoin({
      wallets: this.api.listWallets({ asOf: this.today() }), categories: this.api.listCategories({ includeDebt: true }),
    }).pipe(switchMap(({ wallets, categories }) => {
      const totals = balances(wallets);
      const displayWallets = wallets.map(w => ({ ...w, displayIcon: w.icon ?? (w.type === 'credit' ? 'basic.card' : 'basic.wallet') }));
      const activeWallets = displayWallets.filter(w => !w.isArchived);
      const wallet = activeWallets.find(w => w.id === selection);
      const currency = wallet?.currency ?? (totals.has(selection) ? selection : wallets[0]?.currency ?? 'VND');
      const walletId = wallet?.id;
      const account = {
        wallets, activeWallets, archived: displayWallets.filter(w => w.isArchived), categories, wallet, currency, totals,
        projectedTotals: balances(wallets, 'projectedBalanceMinor'),
        categoryById: new Map(categories.map(c => [c.id, c])),
        walletById: new Map(displayWallets.map(w => [w.id, w])),
      };
      // Only the list and report depend on the selected range. Replace them together.
      return this.ranges.pipe(switchMap(range => {
        const bounds = { from: localMidnight(range.from), to: range.to && localMidnight(range.to) };
        const results = wallets.length ? forkJoin({
          transactions: this.api.listTransactions({ ...bounds, walletId }),
          report: this.api.getReport({ ...bounds, walletId, currency }),
        }) : of({ transactions: [] as Transaction[], report: null as Report | null });
        return results.pipe(map(data => ({ ...account, ...data, range })));
      }));
    })),
  });

  readonly view = computed(() => this.data.value()!);
  readonly loadingPeriod = computed(() => this.view().range !== this.range());
  readonly balance = computed(() => {
    const { wallet, currency, totals, projectedTotals } = this.view();
    if (this.future()) return wallet?.projectedBalanceMinor ?? projectedTotals.get(currency) ?? 0n;
    return wallet?.balanceMinor ?? totals.get(currency) ?? 0n;
  });

  contains(date: string) {
    const { from, to } = this.range();
    return date >= from && (!to || date < to);
  }

  selectPeriod(period: string) {
    const selected = period === this.currentMonth() ? null : period;
    if (selected) sessionStorage.setItem(periodKey, selected);
    else sessionStorage.removeItem(periodKey);
    this.selectedPeriod.set(selected);
  }

  select(walletIdOrCurrency: string) {
    sessionStorage.setItem(selectionKey, walletIdOrCurrency);
    this.selection.set(walletIdOrCurrency);
  }

  refresh() {
    this.today.set(localDate());
    this.data.reload();
  }
}
