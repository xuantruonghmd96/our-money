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
  readonly swiping = signal(false);
  private dragStart?: { left: number; width: number };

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
      write: left => {
        const smooth = this.swiping() && !matchMedia('(prefers-reduced-motion: reduce)').matches;
        this.strip().nativeElement.scrollTo({ left: left(), behavior: smooth ? 'smooth' : 'instant' });
      },
    });
  }

  private tabWidth() {
    // Preserve fractional pixels at browser zoom levels across thousands of months.
    return this.strip().nativeElement.getBoundingClientRect().width / 3;
  }

  centerOn(index: number) {
    this.stopTracking();
    this.strip().nativeElement.scrollLeft = index * this.tabWidth();
  }

  stopTracking() {
    this.strip().nativeElement.classList.remove('tracking');
    this.dragStart = undefined;
  }

  drag(progress: number) {
    const strip = this.strip().nativeElement;
    if (this.dragStart === undefined) {
      this.dragStart = { left: strip.scrollLeft, width: this.tabWidth() };
      // Disable snapping before the first scroll and keep the marker fixed through release.
      strip.classList.add('tracking');
    }
    // A full panel width corresponds to one period label.
    strip.scrollLeft = this.dragStart.left - progress * this.dragStart.width;
  }

  cancelDrag() {
    if (this.dragStart === undefined) return;
    const strip = this.strip().nativeElement;
    const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;
    // If the user was browsing other months, restore the marker on the actual selection.
    if (this.center() !== this.selected()) strip.classList.remove('tracking');
    strip.scrollTo({ left: this.dragStart.left, behavior: reduced ? 'instant' : 'smooth' });
    this.dragStart = undefined;
  }

  browse() {
    const strip = this.strip().nativeElement;
    // A panel drag should not change the rendered window or toggle the jump button.
    if (strip.classList.contains('tracking')) return;
    const middle = Math.round(strip.scrollLeft / this.tabWidth());
    this.center.set(Math.max(0, Math.min(middle, this.current() + 1)));
  }

  wheel(event: WheelEvent) {
    this.stopTracking();
    if (event.ctrlKey || event.shiftKey || event.deltaX || !event.deltaY) return;
    const strip = this.strip().nativeElement;
    const distance = event.deltaMode === WheelEvent.DOM_DELTA_PIXEL ? event.deltaY : Math.sign(event.deltaY) * this.tabWidth();
    event.preventDefault();
    strip.scrollLeft += distance;
  }

  select(index: number, source: 'tab' | 'jump' | 'swipe' = 'tab') {
    this.dragStart = undefined;
    this.strip().nativeElement.classList.toggle('tracking', source === 'swipe');
    if (index < 0 || index > this.current() + 1) return;
    if (index === this.selected()) return this.centerOn(index);
    this.swiping.set(source === 'swipe');
    this.motion.set(source === 'jump' ? 'fade' : index < this.selected() ? 'previous' : 'next');
    this.ledger.selectPeriod(this.key(index));
  }

  jumpToCurrent() {
    this.select(this.current(), 'jump');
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
