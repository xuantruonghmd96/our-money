import { Component, computed, inject } from '@angular/core';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { Ledger } from '../../core/ledger';
import { money } from '../../shared/money';
import { en } from '../../shared/english';
import { CatalogIcon } from '../../shared/catalog-icon';
import { Icon } from '../../shared/icon';
import { AddWallet } from './add-wallet';

@Component({
  selector: 'app-wallets',
  imports: [Icon, RouterLink, AddWallet, CatalogIcon],
  template: `
    @let view = ledger.view();
    <main class="page">
      <header class="top list-header">
        <a [routerLink]="origin ?? '/account'" [replaceUrl]="!!origin" class="icon" [attr.aria-label]="t.back"><app-icon name="back" /></a>
        <h1>{{ t.wallets }}</h1>
        <button class="icon add" [attr.aria-label]="t.addWallet" (click)="create.open()"><app-icon name="plus" [size]="24" /></button>
      </header>
      @if (view.wallets.length) {
        @if (origin) {
          <section class="card">
            @for (total of view.totals; track total[0]) {
              @let selected = !view.wallet && view.currency === total[0];
              @let label = view.totals.size > 1 ? t.allWallets + ' · ' + total[0] : t.allWallets;
              <button class="row all" [attr.aria-label]="label" [attr.aria-pressed]="selected" (click)="select(total[0])">
                <span class="avatar"><app-icon name="wallet" /></span>
                <span class="grow label">{{ label }}</span>
                <span class="amount">{{ money(total[1], total[0], true) }}</span>
                @if (selected) { <app-icon class="check" name="check" [size]="20" /> }
              </button>
            }
          </section>
        } @else {
          <section class="card totals">
            <h2 class="sub">{{ t.totalBalance }}</h2>
            @for (total of view.totals; track total[0]) {
              <p class="balance">{{ money(total[1], total[0], true) }}</p>
            }
          </section>
        }
        @for (group of walletGroups(); track group.title) {
          <section class="card" [attr.aria-label]="group.title">
            <h2 class="sub group-title">{{ group.title }}</h2>
            @for (w of group.wallets; track w.id) {
              <div class="wallet">
                <button class="row" [attr.aria-pressed]="origin ? view.wallet?.id === w.id : null" (click)="select(w.id)">
                  <app-catalog-icon [icon]="w.displayIcon" />
                  <span class="grow label">{{ w.name }}
                    @if (origin && view.wallet?.id === w.id) { <app-icon class="check" name="check" [size]="18" /> }
                    <span class="sub">{{ w.type === 'credit' ? t.credit : t.regular }} · {{ w.currency }}</span>
                  </span>
                  <span class="amount">{{ money(w.balanceMinor, w.currency, true) }}
                    @if (w.amountOwedMinor !== null) {
                      <span class="sub">{{ money(w.amountOwedMinor, w.currency) }} {{ t.owed }}</span>
                    }
                    @if (w.availableCreditMinor !== null) {
                      <span class="sub">{{ money(w.availableCreditMinor, w.currency) }} {{ t.available }}</span>
                    }
                  </span>
                </button>
                <button class="icon muted" [attr.aria-label]="t.editWallet" [attr.aria-description]="w.name" (click)="create.open(w)">
                  <app-icon name="more" />
                </button>
              </div>
            }
            @if (group.archived.length) {
              <details>
                <summary class="row">
                  <span class="grow">{{ t.archived }}</span>
                  <span class="muted">{{ group.archived.length }}</span>
                  <app-icon class="muted" name="right" />
                </summary>
                @for (w of group.archived; track w.id) {
                  <button class="row" (click)="create.open(w)">
                    <app-catalog-icon [icon]="w.displayIcon" /><span class="grow">{{ w.name }}</span>
                    <span class="amount">{{ money(w.balanceMinor, w.currency, true) }}</span>
                    <app-icon class="muted" name="right" [size]="18" />
                  </button>
                }
              </details>
            }
          </section>
        }
      } @else {
        <section class="empty">
          <span class="emblem"><app-icon name="wallet" [size]="30" /></span>
          <h2>{{ t.firstWallet }}</h2>
          <p>{{ t.walletHelp }}</p>
        </section>
      }
    </main>
    <app-add-wallet #create (changed)="ledger.refresh()" />
  `,
  styles: `
    .all { min-height: 64px; }
    .all .avatar { background: var(--selected); color: var(--on-selected); }
    .check { color: var(--accent); }
    .totals { padding: 16px 20px; }
    .totals .balance { text-align: left; margin-top: 2px; }
    .group-title { margin: 0; padding: 12px 20px 4px; font-weight: 600; }
    .wallet { display: flex; align-items: center; padding-right: 4px; }
    .wallet + .wallet, .wallet + details { border-top: 1px solid var(--divider); }
    .wallet .row { padding-right: 0; min-width: 0; min-height: 64px; }
    summary { cursor: pointer; }
    details[open] summary app-icon { transform: rotate(90deg); }
  `,
})
export class Wallets {
  readonly ledger = inject(Ledger);
  private readonly router = inject(Router);
  private readonly from = inject(ActivatedRoute).snapshot.queryParamMap.get('from');
  readonly origin = this.from === 'report' ? '/report' : this.from === 'transactions' ? '/transactions' : null;
  readonly t = en;
  readonly money = money;
  readonly walletGroups = computed(() => {
    const { activeWallets, archived } = this.ledger.view();
    return [
      { title: en.includeInTotal, excluded: false },
      { title: en.excludeFromTotal, excluded: true },
    ].map(({ title, excluded }) => ({
      title,
      wallets: activeWallets.filter(w => !!w.excludeFromTotal === excluded),
      archived: archived.filter(w => !!w.excludeFromTotal === excluded),
    })).filter(group => group.wallets.length || group.archived.length);
  });

  select(walletIdOrCurrency: string) {
    this.ledger.select(walletIdOrCurrency);
    void this.router.navigateByUrl(this.origin ?? '/transactions', { replaceUrl: !!this.origin });
  }
}
