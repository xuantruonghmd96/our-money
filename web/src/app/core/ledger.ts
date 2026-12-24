import { Injectable, computed, inject, signal } from '@angular/core';
import { rxResource, toObservable } from '@angular/core/rxjs-interop';
import { forkJoin, map, Observable, of, switchMap } from 'rxjs';
import { ApiClient, Report, ReportSettings, Transaction, Wallet } from './api/client';
import { balances } from '../shared/money';
import { isFuture, localDate, localMidnight, Period, periodRange, restorePeriod } from '../shared/dates';

const selectionKey = 'our-money.selection';
const periodKey = 'our-money.month';

// Scoped to the authenticated shell. Leaving it destroys the data and cancels pending reads.
@Injectable()
export class Ledger {
  private readonly api = inject(ApiClient);
  private readonly selection = signal(sessionStorage.getItem(selectionKey) ?? '');
  readonly today = signal(localDate());
  readonly period = signal(restorePeriod(sessionStorage.getItem(periodKey)));
  readonly future = computed(() => isFuture(this.period(), this.today()));
  private readonly periods = toObservable(this.period);

  readonly data = rxResource({
    params: () => this.selection(),
    stream: ({ params: selection }) => forkJoin({
      settings: this.api.getReportSettings(),
      wallets: this.api.listWallets({ asOf: this.today() }), categories: this.api.listCategories({ includeDebt: true }),
    }).pipe(switchMap(({ wallets, categories, settings }) => {
      const includedWallets = wallets.filter(w => !w.excludeFromTotal);
      const totals = balances(includedWallets);
      if (!totals.size && wallets.length) totals.set(settings.baseCurrency, 0n);
      const displayWallets = wallets.map(w => ({ ...w, displayIcon: w.icon ?? (w.type === 'credit' ? 'basic.card' : 'basic.wallet') }));
      const activeWallets = displayWallets.filter(w => !w.isArchived);
      const wallet = activeWallets.find(w => w.id === selection);
      const defaultCurrency = totals.has(settings.baseCurrency) ? settings.baseCurrency : includedWallets[0]?.currency ?? settings.baseCurrency;
      const currency = wallet?.currency ?? (totals.has(selection) ? selection : defaultCurrency);
      const account = {
        settings, wallets, activeWallets, archived: displayWallets.filter(w => w.isArchived), categories, wallet, currency, totals,
        projectedTotals: balances(includedWallets, 'projectedBalanceMinor'),
        categoryById: new Map(categories.map(c => [c.id, c])),
        walletById: new Map(displayWallets.map(w => [w.id, w])),
      };
      // Only the list and report depend on the selected range. Replace them together.
      return this.periods.pipe(switchMap(period => this.readPeriod(period, settings, wallet, !!wallets.length)),
        map(data => ({ ...account, ...data })));
    })),
  });

  private readPeriod(period: Period, settings: ReportSettings, wallet: Wallet | undefined, hasWallets: boolean) {
    const asOf = this.today();
    const range = periodRange(period, asOf, settings.weekStartsOn);
    const walletId = wallet?.id;
    const bounds = { from: range.from && localMidnight(range.from), to: range.to && localMidnight(range.to) };
    const transactions = this.api.listTransactions({ ...bounds, walletId, respectWalletExclusions: walletId ? undefined : true });
    const results = (): Observable<{ transactions: Transaction[]; report: Report | null }> => {
      if (!hasWallets) return of({ transactions: [], report: null });
      if (period.unit === 'all' || period.unit === 'custom') {
        return forkJoin({ transactions, report: this.api.getReport({ period: period.unit, ...bounds, walletId }) });
      }
      const report = this.api.getReport(isFuture(period, asOf)
        ? { period: 'future', asOf, walletId }
        : { period: period.unit, anchor: period.anchor ?? asOf, asOf, walletId });
      return forkJoin({ transactions, report });
    };
    return results().pipe(map(data => ({ ...data, range, period })));
  }

  readonly view = computed(() => this.data.value()!);
  readonly loadingPeriod = computed(() => this.view().period !== this.period());
  readonly balance = computed(() => {
    const { wallet, currency, totals, projectedTotals } = this.view();
    if (this.future()) return wallet?.projectedBalanceMinor ?? projectedTotals.get(currency) ?? 0n;
    return wallet?.balanceMinor ?? totals.get(currency) ?? 0n;
  });

  contains(date: string) {
    const { from, to } = this.view().range;
    return (!from || date >= from) && (!to || date < to);
  }

  selectPeriod(period: Period) {
    const parts = period.unit === 'custom' ? [period.unit, period.from, period.through] :
      [period.unit, 'anchor' in period ? period.anchor : undefined];
    sessionStorage.setItem(periodKey, parts.filter(Boolean).join(':'));
    this.period.set(period);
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
