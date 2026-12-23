import { Component, computed, inject, input, output, signal, viewChild } from '@angular/core';
import { firstValueFrom } from 'rxjs';
import { ApiClient, ReferenceImpact } from '../core/api/client';
import { errorMessage } from '../core/auth/session';
import { Ledger } from '../core/ledger';
import { en } from './english';
import { Sheet } from './sheet';

@Component({
  selector: 'app-reference-delete',
  imports: [Sheet],
  template: `
    <app-sheet [title]="t.deleteNamed(item()?.name ?? '')">
      <div class="stack">
        @if (impact(); as preview) {
          <p>{{ t.entryCount(preview.transactionCount) }}{{ wallets() ? ' · ' + wallets() : '' }}</p>
          <p>{{ t.keepEntries }} @if (kind() === 'participant' && preview.transactionCount) { {{ t.deletedPerson }} }</p>
        } @else if (!error()) { <p role="status">{{ t.loading }}</p> }
        @if (error()) { <p class="error" role="alert">{{ error() }}</p> }
        @if (impact()) {
          <button class="primary danger" [disabled]="busy()" (click)="remove()">{{ t.delete }}</button>
        } @else if (error()) { <button class="link" (click)="preview(item()!)">{{ t.retry }}</button> }
        <button class="link" [disabled]="busy()" (click)="sheet().close()">{{ t.cancel }}</button>
      </div>
    </app-sheet>
  `,
  styles: ':host { overflow-wrap: anywhere; }',
})
export class ReferenceDelete {
  private readonly api = inject(ApiClient);
  private readonly ledger = inject(Ledger);
  readonly t = en;
  readonly sheet = viewChild.required(Sheet);
  readonly kind = input.required<'event' | 'participant'>();
  readonly deleted = output<void>();
  readonly item = signal<{ id: string; name: string } | null>(null);
  readonly impact = signal<ReferenceImpact | undefined>(undefined);
  readonly wallets = computed(() => this.impact()?.walletIds
    .map(id => this.ledger.view().walletById.get(id)?.name ?? en.deletedWallet).join(', '));
  readonly error = signal('');
  readonly busy = signal(false);

  async preview(item: { id: string; name: string }) {
    if (this.busy()) return;
    this.item.set(item);
    this.impact.set(undefined);
    this.error.set('');
    this.sheet().open();
    try {
      const result = await firstValueFrom(this.kind() === 'event' ? this.api.getEventImpact(item.id)
        : this.api.getParticipantImpact(item.id));
      if (this.item() === item) this.impact.set(result);
    } catch (error) {
      if (this.item() === item) this.error.set(errorMessage(error));
    }
  }

  async remove() {
    const id = this.item()?.id;
    if (!id || !this.impact() || this.busy()) return;
    this.busy.set(true);
    this.error.set('');
    try {
      await firstValueFrom(this.kind() === 'event' ? this.api.deleteEvent(id) : this.api.deleteParticipant(id));
      this.sheet().close();
      this.deleted.emit();
    } catch (error) {
      this.error.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }
}
