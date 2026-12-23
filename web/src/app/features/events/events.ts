import { Component, ElementRef, inject, signal, viewChild } from '@angular/core';
import { rxResource } from '@angular/core/rxjs-interop';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { ApiClient, MoneyEvent } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { CatalogIcon } from '../../shared/catalog-icon';
import { en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { money } from '../../shared/money';
import { ReferenceDelete } from '../../shared/reference-delete';
import { IconPicker } from '../wallets/icon-picker';
import { eventDates } from './event-dates';

@Component({
  selector: 'app-events',
  imports: [CatalogIcon, Icon, IconPicker, ReactiveFormsModule, ReferenceDelete, RouterLink],
  templateUrl: './events.html',
  styleUrl: '../../shared/edit-dialog.css',
  styles: `
    :host-context([data-theme=image]) .page { background: var(--scrim), var(--dialog-base); }
    .event { min-height: 64px; }
    .amount span { display: block; }
    .date { width: 56px; }
    input { height: 44px; }
    input[type=date] { font-weight: 500; position: relative; padding: 0; }
    input[type=date]::-webkit-calendar-picker-indicator { position: absolute; inset: 0; opacity: 0; width: 100%; height: 100%; cursor: pointer; }
  `,
})
export class Events {
  private readonly api = inject(ApiClient);
  private readonly dialog = viewChild.required<ElementRef<HTMLDialogElement>>('dialog');
  readonly events = rxResource({ stream: () => this.api.listEvents() });
  readonly t = en;
  readonly message = errorMessage;
  readonly dates = eventDates;
  readonly money = money;
  readonly original = signal<MoneyEvent | null>(null);
  readonly icon = signal('basic.calendar');
  readonly busy = signal(false);
  readonly error = signal('');
  readonly form = inject(NonNullableFormBuilder).group({
    name: ['', [Validators.required, Validators.pattern(/\S/)]],
    startDate: '', endDate: '', note: '',
  }, { validators: group => {
    const { startDate, endDate } = group.value;
    return startDate && endDate && startDate > endDate ? { range: true } : null;
  } });

  open(item: MoneyEvent | null = null) {
    this.original.set(item);
    this.error.set('');
    this.icon.set(item?.icon ?? 'basic.calendar');
    this.form.reset({ name: item?.name ?? '', startDate: item?.startDate ?? '', endDate: item?.endDate ?? '', note: item?.note ?? '' });
    this.dialog().nativeElement.showModal();
  }

  async save() {
    this.form.markAllAsTouched();
    if (this.form.invalid || this.busy()) return;
    const { name, startDate, endDate, note } = this.form.getRawValue();
    const body = { name: name.trim(), icon: this.icon(), startDate: startDate || null, endDate: endDate || null, note: note.trim() || null };
    const id = this.original()?.id;
    this.busy.set(true);
    this.error.set('');
    try {
      await firstValueFrom(id ? this.api.updateEvent(id, body) : this.api.createEvent(body));
      this.refresh();
    } catch (error) {
      this.error.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }

  refresh() {
    this.dialog().nativeElement.close();
    this.events.reload();
  }
}
