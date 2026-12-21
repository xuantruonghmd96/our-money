import { Component, inject } from '@angular/core';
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

  constructor() {
    // Refresh read screens on navigation while keeping an open transaction draft intact.
    inject(Router).events.pipe(takeUntilDestroyed()).subscribe(event => {
      if (event instanceof NavigationEnd && !event.urlAfterRedirects.startsWith('/transactions/')
        && this.ledger.data.hasValue()) {
        this.ledger.refresh();
      }
    });
  }

  checkDay() { this.ledger.today.set(localDate()); }
}
