import { Component, inject } from '@angular/core';
import { RouterOutlet } from '@angular/router';
import { Connection } from './core/connection';
import { Theme } from './core/theme';
import { en } from './shared/english';

@Component({
  selector: 'app-root',
  imports: [RouterOutlet],
  template: `
    @if (connection.offline() || connection.slowRequests()) {
      <p class="notice" role="status">{{ connection.offline() ? t.offline : t.slow }}</p>
    }
    <router-outlet />
  `,
  styles: `
    .notice { position: sticky; top: 0; z-index: 2; background: var(--selected); color: var(--on-selected);
      padding: 8px 16px; text-align: center; font-size: 14px; }
  `,
})
export class App {
  readonly connection = inject(Connection);
  readonly t = en;

  constructor() {
    inject(Theme);
  }
}
