import { Component, DestroyRef, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { ActivatedRoute, NavigationEnd, Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { Ledger } from './core/ledger';
import { SessionStore, errorMessage } from './core/auth/session';
import { localDate } from './shared/dates';
import { en } from './shared/english';
import { Icon } from './shared/icon';
import { AddWallet } from './features/wallets/add-wallet';

@Component({
  selector: 'app-shell',
  providers: [Ledger],
  imports: [RouterOutlet, RouterLink, RouterLinkActive, Icon, AddWallet],
  host: { '(window:focus)': 'checkDay()', '[class.with-bottom-nav]': 'showNavigation()' },
  templateUrl: './shell.html',
})
export class Shell {
  readonly ledger = inject(Ledger);
  readonly session = inject(SessionStore);
  readonly t = en;
  readonly message = errorMessage;
  readonly showNavigation = signal(false);

  private midnight?: ReturnType<typeof setTimeout>;

  constructor() {
    const route = inject(ActivatedRoute);
    this.checkDay();
    inject(DestroyRef).onDestroy(() => clearTimeout(this.midnight));
    // Refresh read screens on navigation while keeping an open transaction draft intact.
    inject(Router).events.pipe(takeUntilDestroyed()).subscribe(event => {
      if (!(event instanceof NavigationEnd)) return;
      this.showNavigation.set(route.firstChild?.snapshot.data['mainTab'] === true);
      if (!route.firstChild?.snapshot.data['editor'] && (this.ledger.data.hasValue() || this.ledger.data.error())) {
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
