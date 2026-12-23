import { Component, inject } from '@angular/core';
import { Router } from '@angular/router';
import { Ledger } from '../../core/ledger';
import { money } from '../../shared/money';
import { en } from '../../shared/english';
import { CatalogIcon } from '../../shared/catalog-icon';
import { Icon } from '../../shared/icon';
import { AddWallet } from './add-wallet';

@Component({
  selector: 'app-wallets',
  imports: [Icon, AddWallet, CatalogIcon],
  template: `
    @let view = ledger.view();
    <main class="page">
      <h1 class="sr">{{ t.wallets }}</h1>
      @if (view.wallets.length) {
        <section class="card totals">
          <h2 class="sub">{{ t.totalBalance }}</h2>
          @for (total of view.totals; track total[0]) {
            <p class="balance">{{ money(total[1], total[0], true) }}</p>
          }
        </section>
        <section class="card">
          @for (w of view.activeWallets; track w.id) {
            <div class="wallet">
              <button class="row" (click)="select(w.id)">
                <app-catalog-icon [icon]="w.displayIcon" />
                <span class="grow label">{{ w.name }}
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
          <button class="row add-wallet" type="button" (click)="create.open()">
            <app-icon name="plus" />{{ t.addWallet }}
          </button>
        </section>
        @if (view.archived.length) {
          <details class="card">
            <summary class="row">{{ t.archived }} <span class="grow muted">{{ view.archived.length }}</span><app-icon name="right" /></summary>
            @for (w of view.archived; track w.id) {
              <button class="row" (click)="create.open(w)">
                <app-catalog-icon [icon]="w.displayIcon" /><span class="grow">{{ w.name }}</span>
                <span class="amount">{{ money(w.balanceMinor, w.currency, true) }}</span>
                <app-icon class="muted" name="right" [size]="18" />
              </button>
            }
          </details>
        }
      } @else {
        <section class="empty">
          <span class="emblem"><app-icon name="wallet" [size]="30" /></span>
          <h2>{{ t.firstWallet }}</h2>
          <p>{{ t.walletHelp }}</p>
          <button class="primary" (click)="create.open()">{{ t.addWallet }}</button>
        </section>
      }
    </main>
    <app-add-wallet #create (changed)="ledger.refresh()" />
  `,
  styles: `
    .totals { padding: 16px 20px; }
    .totals .balance { text-align: left; margin-top: 2px; }
    .wallet { display: flex; align-items: center; padding-right: 4px; border-bottom: 1px solid var(--divider); }
    .wallet .row { padding-right: 0; min-width: 0; min-height: 64px; }
    summary { cursor: pointer; }
    details[open] summary app-icon { transform: rotate(90deg); }
    .add-wallet { color: var(--accent); font-weight: 600; }
  `,
})
export class Wallets {
  readonly ledger = inject(Ledger);
  private readonly router = inject(Router);
  readonly t = en;
  readonly money = money;

  select(id: string) {
    this.ledger.select(id);
    void this.router.navigateByUrl('/transactions');
  }
}
