import { Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import type { Transaction } from '../../core/api/client';
import { Ledger } from '../../core/ledger';
import { PeriodHeader } from '../../shared/period-header';
import { Avatar } from '../../shared/avatar';
import { CatalogIcon } from '../../shared/catalog-icon';
import { categoryName, en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { PeriodSwipe } from '../../shared/period-swipe';
import { PeriodTabs } from '../../shared/period-tabs';
import { byDay, money } from '../../shared/money';
import { calendarDay } from '../../shared/dates';
import { Summary } from '../../shared/summary';
import { AddWallet } from '../wallets/add-wallet';

@Component({
  selector: 'app-dashboard',
  templateUrl: './dashboard.html',
  styleUrl: './dashboard.css',
  imports: [PeriodHeader, Icon, Avatar, CatalogIcon, PeriodTabs, PeriodSwipe, Summary, AddWallet, RouterLink],
})
export class Dashboard {
  readonly ledger = inject(Ledger);
  readonly t = en;
  readonly money = money;
  readonly categoryName = categoryName;
  readonly filter = signal('');

  readonly summary = computed(() => {
    const { report, transactions } = this.ledger.view();
    if (!report) return null;
    let inflowMinor = 0n, outflowMinor = 0n;
    const omitted = new Set<string>();
    for (const item of transactions) {
      if (item.currency !== report.currency) omitted.add(item.currency);
      else if (item.direction === 'inflow') inflowMinor += item.amountMinor;
      else outflowMinor += item.amountMinor;
    }
    return { currency: report.currency, inflowMinor, outflowMinor, netMinor: inflowMinor - outflowMinor,
      omittedCurrencies: [...omitted].sort() };
  });

  transactionDetails(item: Transaction): string {
    const participant = item.type === 'debt' || item.participantId ? item.participantName ?? this.t.someone : null;
    return [participant, item.includeInReports ? null : this.t.excluded, item.eventName, item.note]
      .filter(Boolean).join(' · ');
  }

  readonly days = computed(() => {
    const view = this.ledger.view();
    const needle = this.filter().toLowerCase().trim();
    const entries = view.transactions.filter(t => !needle || [
      t.note, t.eventName, t.participantName ?? (t.type === 'debt' || t.participantId ? en.someone : ''),
      view.walletById.get(t.walletId)?.name, categoryName(view.categoryById.get(t.categoryId)!),
    ].some(v => v?.toLowerCase().includes(needle)));
    return byDay(entries).map(day => {
      const date = calendarDay(day.date);
      return {
        ...day,
        number: date.getDate(),
        weekday: day.date === this.ledger.today() ? en.today : date.toLocaleDateString('en', { weekday: 'long' }),
        month: date.toLocaleDateString('en', { month: 'long', year: 'numeric' }),
      };
    });
  });
}
