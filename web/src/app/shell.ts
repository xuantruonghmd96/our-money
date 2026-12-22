import { Component, DestroyRef, inject } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { NavigationEnd, Router, RouterOutlet } from '@angular/router';
import { Ledger } from './core/ledger';
import { SessionStore, errorMessage } from './core/auth/session';
import { localDate } from './shared/dates';
import { en } from './shared/english';

@Component({
  selector: 'app-shell',
  providers: [Ledger],
  imports: [RouterOutlet],
  host: { '(window:focus)': 'checkDay()' },
  template: `
    @if (ledger.data.error()) {
      <main class="empty">
        <p role="alert">{{ message(ledger.data.error()) }}</p>
        <button class="primary" (click)="ledger.refresh()">{{ t.retry }}</button>
        <button class="link" (click)="session.signOut()">{{ t.logout }}</button>
      </main>
    } @else if (ledger.data.hasValue()) {
      <router-outlet />
    } @else {
      <p class="empty" role="status">{{ t.loading }}</p>
    }
  `,
})
export class Shell {
  readonly ledger = inject(Ledger);
  readonly session = inject(SessionStore);
  readonly t = en;
  readonly message = errorMessage;

  private midnight?: ReturnType<typeof setTimeout>;

  constructor() {
    this.checkDay();
    inject(DestroyRef).onDestroy(() => clearTimeout(this.midnight));
    // Refresh read screens on navigation while keeping an open transaction draft intact.
    inject(Router).events.pipe(takeUntilDestroyed()).subscribe(event => {
      if (event instanceof NavigationEnd && !event.urlAfterRedirects.startsWith('/transactions/')
        && this.ledger.data.hasValue()) {
        this.ledger.refresh();
      }
    });
  }

  checkDay() {
    const now = new Date();
    if (this.ledger.today() !== localDate(now)) this.ledger.refresh();
    const tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
    clearTimeout(this.midnight);
    this.midnight = setTimeout(() => this.checkDay(), tomorrow.getTime() - now.getTime());
  }
}
