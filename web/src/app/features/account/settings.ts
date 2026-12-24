import { Component, inject, linkedSignal, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { ApiClient, ReportSettings } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { Ledger } from '../../core/ledger';
import { Theme } from '../../core/theme';
import { en } from '../../shared/english';
import { Icon } from '../../shared/icon';

@Component({
  selector: 'app-settings',
  imports: [Icon, RouterLink],
  templateUrl: './settings.html',
  styles: `
    .row { position: relative; font-weight: 500; gap: clamp(8px, 4vw, 16px); }
    span.muted { width: min(124px, 43%); font-weight: 400; }
    app-icon { color: var(--muted); }
    select { position: absolute; inset: 0; width: 100%; opacity: 0; cursor: pointer; }
    .row:focus-within { outline: 2px solid var(--accent); outline-offset: -2px; }
  `,
})
export class Settings {
  private readonly ledger = inject(Ledger);
  private readonly api = inject(ApiClient);
  readonly theme = inject(Theme);
  readonly t = en;
  readonly currencies = Intl.supportedValuesOf('currency');
  readonly names = new Intl.DisplayNames('en', { type: 'currency' });
  readonly days = Array.from({ length: 7 }, (_, i) =>
    new Date(2026, 0, 4 + i).toLocaleDateString('en', { weekday: 'long' }));
  readonly settings = linkedSignal(() => this.ledger.view().settings);
  readonly refreshing = this.ledger.data.isLoading;
  readonly saving = signal(false);
  readonly error = signal('');
  readonly retry = signal<ReportSettings | null>(null);

  async save(change: Partial<ReportSettings>) {
    if (this.saving()) return;
    const previous = this.settings();
    const updated = { ...previous, ...change };
    this.settings.set(updated);
    this.saving.set(true);
    this.error.set('');
    this.retry.set(null);
    try {
      this.settings.set(await firstValueFrom(this.api.updateReportSettings(updated)));
      this.ledger.refresh();
    } catch (error) {
      this.settings.set(previous);
      this.error.set(errorMessage(error));
      this.retry.set(updated);
    } finally {
      this.saving.set(false);
    }
  }
}
