import { Component, inject } from '@angular/core';
import { SessionStore } from '../../core/auth/session';
import { en } from '../../shared/english';
import { Icon } from '../../shared/icon';

@Component({
  selector: 'app-account',
  imports: [Icon],
  template: `
    <main class="page">
      <header class="top"><h1>{{ t.account }}</h1></header>
      <section class="card">
        <p class="row"><app-icon name="user" /><span class="grow">{{ session.email }}</span></p>
        <button class="row out" type="button" (click)="session.signOut()">
          <app-icon name="logout" />{{ t.logout }}
        </button>
      </section>
    </main>
  `,
  styles: `
    .top { padding: 20px 20px 12px; }
    h1 { font-size: 28px; letter-spacing: -.5px; }
  `,
})
export class Account {
  readonly session = inject(SessionStore);
  readonly t = en;
}
