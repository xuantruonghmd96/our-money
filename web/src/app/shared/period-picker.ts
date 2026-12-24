import { Component, ElementRef, inject, signal, viewChild } from '@angular/core';
import { Ledger } from '../core/ledger';
import { Period, isDate } from './dates';
import { en } from './english';
import { Icon } from './icon';
import { Sheet } from './sheet';

@Component({
  selector: 'app-period-picker',
  imports: [Icon, Sheet],
  template: `
    <dialog #menu class="options" [attr.aria-label]="t.selectPeriod" (pointerdown)="$event.target === menu && menu.close()">
      <div role="menu" [attr.aria-label]="t.selectPeriod">
        @for (unit of units; track unit) {
          @let active = unit === ledger.period().unit;
          <button role="menuitemradio" [attr.aria-checked]="active" (click)="menu.close(); choose(unit)"
            (keydown)="navigate($event, $index)">
            <span class="grow">{{ t.periods[unit] }}</span>
            @if (active) { <app-icon name="check" [size]="20" /> }
          </button>
        }
      </div>
    </dialog>
    <app-sheet [title]="t.periods.custom">
      <form class="stack" (submit)="$event.preventDefault(); apply(from.value, through.value)">
        <label class="field">{{ t.from }}
          <input #from type="date" class="control" required min="0001-01-01" max="9999-12-30" (input)="invalid.set(false)" />
        </label>
        <label class="field">{{ t.to }}
          <input #through type="date" class="control" required min="0001-01-01" max="9999-12-30" (input)="invalid.set(false)" />
        </label>
        @if (invalid()) { <p role="alert" class="error">{{ t.invalidRange }}</p> }
        <button class="primary">{{ t.save }}</button>
      </form>
    </app-sheet>
  `,
  styles: `
    .options { margin: var(--picker-top, 60px) var(--picker-end, 52px) auto auto; }
    button[aria-checked=true] { font-weight: 600; }
    app-icon { color: var(--accent); }
  `,
})
export class PeriodPicker {
  readonly ledger = inject(Ledger);
  readonly t = en;
  readonly units = ['day', 'week', 'month', 'quarter', 'year', 'custom', 'all'] as const;
  readonly invalid = signal(false);
  private readonly menu = viewChild.required<ElementRef<HTMLDialogElement>>('menu');
  private readonly sheet = viewChild.required(Sheet);
  private readonly from = viewChild.required<ElementRef<HTMLInputElement>>('from');
  private readonly through = viewChild.required<ElementRef<HTMLInputElement>>('through');

  open(trigger: HTMLButtonElement) {
    const menu = this.menu().nativeElement;
    const { bottom, right } = trigger.getBoundingClientRect();
    menu.style.setProperty('--picker-top', (bottom + 4) + 'px');
    menu.style.setProperty('--picker-end', (document.documentElement.clientWidth - right) + 'px');
    trigger.focus({ preventScroll: true });
    menu.showModal();
    menu.querySelector<HTMLButtonElement>('button[aria-checked=true]')?.focus();
  }

  navigate(event: KeyboardEvent, index: number) {
    if (!['ArrowUp', 'ArrowDown', 'Home', 'End'].includes(event.key)) return;
    event.preventDefault();
    const next = event.key === 'Home' ? 0 : event.key === 'End' ? this.units.length - 1 :
      (index + (event.key === 'ArrowUp' ? -1 : 1) + this.units.length) % this.units.length;
    this.menu().nativeElement.querySelectorAll('button')[next].focus();
  }

  choose(unit: Period['unit']) {
    if (unit !== 'custom') return this.ledger.selectPeriod({ unit });
    const current = this.ledger.period();
    this.invalid.set(false);
    this.from().nativeElement.value = current.unit === 'custom' ? current.from : this.ledger.today();
    this.through().nativeElement.value = current.unit === 'custom' ? current.through : this.ledger.today();
    this.sheet().open();
  }

  apply(from: string, through: string) {
    if (!isDate(from) || !isDate(through) || from > through || through >= '9999-12-31') return this.invalid.set(true);
    this.ledger.selectPeriod({ unit: 'custom', from, through });
    this.sheet().close();
  }
}
