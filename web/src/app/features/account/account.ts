import { Component, inject } from '@angular/core';
import { RouterLink } from '@angular/router';
import { SessionStore } from '../../core/auth/session';
import { en } from '../../shared/english';
import { Icon } from '../../shared/icon';

@Component({
  selector: 'app-account',
  imports: [Icon, RouterLink],
  template: `
    <main class="page">
      <h1 class="sr">{{ t.account }}</h1>
      <section class="card row profile">
        <span class="avatar">{{ session.email?.slice(0, 1)?.toUpperCase() }}</span>
        <strong class="grow">{{ session.email }}</strong>
      </section>
      <section class="card">
        @for (item of sections; track item.link) {
          <a class="row" [routerLink]="item.link">
            <app-icon class="muted" [name]="item.icon" [size]="24" />
            <span class="grow">{{ item.label }}</span><app-icon class="muted" name="right" [size]="18" />
          </a>
        }
      </section>
      <section class="card">
        <a class="row" routerLink="/settings">
          <app-icon class="muted" name="settings" [size]="24" />
          <span class="grow">{{ t.settings }}</span><app-icon class="muted" name="right" [size]="18" />
        </a>
      </section>
      <section class="card">
        <button class="row" type="button" (click)="session.signOut()">
          <app-icon class="muted" name="logout" [size]="24" />{{ t.logout }}
        </button>
      </section>
    </main>
  `,
  styles: `
    .profile { min-height: 88px; }
    .avatar { width: 48px; height: 48px; background: var(--selected); color: var(--on-selected); font-size: 18px; font-weight: 600; }
  `,
})
export class Account {
  readonly session = inject(SessionStore);
  readonly t = en;
  readonly sections = [
    { link: '/wallets', icon: 'wallet', label: en.wallets },
    { link: '/categories', icon: 'folder', label: en.categories },
    { link: '/events', icon: 'event', label: en.events },
    { link: '/participants', icon: 'group', label: en.participants },
  ] as const;
}
