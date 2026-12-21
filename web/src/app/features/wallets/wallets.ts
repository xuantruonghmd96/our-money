import { Component, inject } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { Ledger } from '../../core/ledger';
import { money } from '../../shared/money';
import { en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { AddWallet } from './add-wallet';

@Component({
  selector: 'app-wallets',
  imports: [Icon, AddWallet, RouterLink],
  template: `
    @let view = ledger.view();
    <main class="page">
      <header class="top">
        <a routerLink="/transactions" class="icon" [attr.aria-label]="t.back"><app-icon name="back" /></a>
        <h1>{{ t.wallets }}</h1>
        <button class="icon" [attr.aria-label]="t.addWallet" (click)="create.open()"><app-icon name="plus" [size]="26" /></button>
      </header>
      @if (view.wallets.length) {
        <section class="card totals">
          <h2 class="sub">{{ t.totalBalance }}</h2>
          @for (total of view.totals; track total[0]) {
            <p class="balance">{{ money(total[1], total[0], true) }}</p>
          }
        </section>
        <section class="card">
          @for (w of view.wallets; track w.id; let i = $index) {
            <button class="row" (click)="select(w.id)">
              <span class="avatar" [class.bank]="i % 2"><app-icon [name]="i % 2 ? 'bank' : 'wallet'" /></span>
              <span class="grow label">{{ w.name }}<span class="sub">{{ t.regular }} · {{ w.currency }}</span></span>
              <span class="amount">{{ money(w.balanceMinor, w.currency, true) }}</span>
            </button>
          }
        </section>
      } @else {
        <section class="empty">
          <span class="emblem"><app-icon name="wallet" [size]="30" /></span>
          <h2>{{ t.firstWallet }}</h2>
          <p>{{ t.walletHelp }}</p>
          <button class="primary" (click)="create.open()">{{ t.addWallet }}</button>
        </section>
      }
    </main>
    <app-add-wallet #create (created)="ledger.refresh()" />
  `,
  styles: `
    .totals { padding: 16px 20px; }
    .totals .balance { text-align: left; margin-top: 2px; }
    .bank { background: var(--cat-blue); }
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
