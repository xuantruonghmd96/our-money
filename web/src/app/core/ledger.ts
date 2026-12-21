import { Injectable, computed, inject, signal } from '@angular/core';
import { rxResource, toObservable } from '@angular/core/rxjs-interop';
import { forkJoin, map, of, switchMap } from 'rxjs';
import { ApiClient, MonthlyReport, Transaction } from './api/client';
import { balances } from '../shared/money';
import { localDate, monthIndex } from '../shared/dates';

const selectionKey = 'our-money.selection';
const periodKey = 'our-money.month';

// Scoped to the authenticated shell. Leaving it destroys the data and cancels pending reads.
@Injectable()
export class Ledger {
  private readonly api = inject(ApiClient);
  private readonly selection = signal(sessionStorage.getItem(selectionKey) ?? '');
  readonly today = signal(localDate());
  readonly currentMonth = computed(() => this.today().slice(0, 7));
  private readonly selectedMonth = signal(sessionStorage.getItem(periodKey));
  readonly month = computed(() => {
    const saved = this.selectedMonth();
    return saved && /^(?!0000)\d{4}-(0[1-9]|1[0-2])$/.test(saved)
      && monthIndex(saved) <= monthIndex(this.currentMonth()) + 1 ? saved : this.currentMonth();
  });
  private readonly months = toObservable(this.month);

  readonly data = rxResource({
    params: () => this.selection(),
    stream: ({ params: selection }) => forkJoin({
      wallets: this.api.listWallets(), categories: this.api.listCategories(),
    }).pipe(switchMap(({ wallets, categories }) => {
      const totals = balances(wallets);
      const wallet = wallets.find(w => w.id === selection);
      const currency = wallet?.currency ?? (totals.has(selection) ? selection : wallets[0]?.currency ?? 'VND');
      const walletId = wallet?.id;
      const account = {
        wallets, categories, wallet, currency, totals,
        balance: wallet?.balanceMinor ?? totals.get(currency) ?? 0n,
        categoryById: new Map(categories.map(c => [c.id, c])),
        walletById: new Map(wallets.map(w => [w.id, w])),
      };
      // Keep the strip mounted while replacing both monthly results together.
      return this.months.pipe(switchMap(month => {
        const results = wallets.length ? forkJoin({
          transactions: this.api.listTransactions({ month, walletId }),
          report: this.api.getMonthlyReport({ month, walletId, currency }),
        }) : of({ transactions: [] as Transaction[], report: null as MonthlyReport | null });
        return results.pipe(map(data => ({ ...account, ...data, month })));
      }));
    })),
  });

  readonly view = computed(() => this.data.value()!);
  readonly loadingMonth = computed(() => this.view().month !== this.month());

  selectMonth(month: string) {
    const selected = month === this.currentMonth() ? null : month;
    if (selected) sessionStorage.setItem(periodKey, selected);
    else sessionStorage.removeItem(periodKey);
    this.selectedMonth.set(selected);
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
