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
      <section class="card">
        <p class="row"><app-icon name="user" /><span class="grow">{{ session.email }}</span></p>
        <a class="row" routerLink="/categories">
          <app-icon name="tag" /><span class="grow">{{ t.categories }}</span><app-icon class="muted" name="right" [size]="18" />
        </a>
        <a class="row" routerLink="/events">
          <app-icon name="calendar" /><span class="grow">{{ t.events }}</span><app-icon class="muted" name="right" [size]="18" />
        </a>
        <a class="row" routerLink="/participants">
          <app-icon name="user" /><span class="grow">{{ t.participants }}</span><app-icon class="muted" name="right" [size]="18" />
        </a>
        <button class="row out" type="button" (click)="session.signOut()">
          <app-icon name="logout" />{{ t.logout }}
        </button>
      </section>
    </main>
  `,
})
export class Account {
  readonly session = inject(SessionStore);
  readonly t = en;
}
