import {
  Component, ElementRef, Injector, afterNextRender, afterRenderEffect, computed, inject, linkedSignal, signal, viewChild,
} from '@angular/core';
import { Ledger } from '../core/ledger';
import { monthIndex, monthKey } from './dates';
import { en } from './english';
import { Icon } from './icon';

@Component({
  selector: 'app-period-tabs',
  imports: [Icon],
  templateUrl: './period-tabs.html',
  styleUrl: './period-tabs.css',
  host: { '(window:resize)': 'centerOn(center())' },
})
export class PeriodTabs {
  private readonly ledger = inject(Ledger);
  private readonly injector = inject(Injector);
  private readonly strip = viewChild.required<ElementRef<HTMLDivElement>>('strip');
  readonly t = en;
  readonly current = computed(() => monthIndex(this.ledger.currentMonth()));
  readonly selected = computed(() => this.ledger.future() ? this.current() + 1 : monthIndex(this.ledger.period()));
  readonly center = linkedSignal(this.selected);
  readonly motion = signal<'previous' | 'next' | 'fade' | null>(null);

  private key(index: number) {
    return index === this.current() + 1 ? 'future' : monthKey(index);
  }

  // The scroll range covers the calendar, but only render nearby months and the active tab.
  readonly tabs = computed(() => {
    const start = Math.max(0, this.center() - 6);
    const end = Math.min(this.current() + 1, this.center() + 6);
    const indexes = Array.from({ length: end - start + 1 }, (_, i) => start + i);
    if (this.selected() < start) indexes.unshift(this.selected());
    if (this.selected() > end) indexes.push(this.selected());
    return indexes.map(index => {
      const key = this.key(index);
      const offset = index - this.current();
      const label = offset === 1 ? en.future : offset === 0 ? en.thisMonth :
        offset === -1 ? en.lastMonth : null;
      return { index, key, label };
    });
  });

  constructor() {
    afterRenderEffect({
      earlyRead: () => this.selected() * this.tabWidth(),
      write: left => { this.strip().nativeElement.scrollLeft = left(); },
    });
  }

  private tabWidth() {
    // Preserve fractional pixels at browser zoom levels across thousands of months.
    return this.strip().nativeElement.getBoundingClientRect().width / 3;
  }

  centerOn(index: number) {
    this.strip().nativeElement.scrollLeft = index * this.tabWidth();
  }

  browse() {
    const strip = this.strip().nativeElement;
    const middle = Math.round(strip.scrollLeft / this.tabWidth());
    this.center.set(Math.max(0, Math.min(middle, this.current() + 1)));
  }

  wheel(event: WheelEvent) {
    if (event.ctrlKey || event.shiftKey || event.deltaX || !event.deltaY) return;
    const strip = this.strip().nativeElement;
    const distance = event.deltaMode === WheelEvent.DOM_DELTA_PIXEL ? event.deltaY : Math.sign(event.deltaY) * this.tabWidth();
    event.preventDefault();
    strip.scrollLeft += distance;
  }

  select(index: number, jump = false) {
    if (index < 0 || index > this.current() + 1) return;
    if (index === this.selected()) return this.centerOn(index);
    this.motion.set(jump ? 'fade' : index < this.selected() ? 'previous' : 'next');
    this.ledger.selectPeriod(this.key(index));
  }

  jumpToCurrent() {
    this.select(this.current(), true);
    this.focusTab(this.current());
  }

  private focusTab(index: number) {
    const strip = this.strip().nativeElement;
    // The target may be outside the previously rendered window.
    this.center.set(index);
    afterNextRender({
      write: () => strip.querySelector<HTMLButtonElement>('#period-' + this.key(index))?.focus({ preventScroll: true }),
    }, { injector: this.injector });
  }

  navigate(event: KeyboardEvent, index: number) {
    if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') return;
    event.preventDefault();
    const next = index + (event.key === 'ArrowLeft' ? -1 : 1);
    if (next < 0 || next > this.current() + 1) return;
    this.centerOn(next);
    this.focusTab(next);
  }
}
