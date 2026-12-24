import {
  Component, ElementRef, Injector, afterNextRender, afterRenderEffect, computed, inject, linkedSignal, signal, viewChild,
} from '@angular/core';
import { Ledger } from '../core/ledger';
import { CalendarUnit, periodIndex, periodStart } from './dates';
import { PeriodPicker } from './period-picker';
import { en } from './english';
import { Icon } from './icon';

@Component({
  selector: 'app-period-tabs',
  imports: [Icon, PeriodPicker],
  templateUrl: './period-tabs.html',
  styleUrl: './period-tabs.css',
  host: { '(window:resize)': 'centerOn(center())' },
})
export class PeriodTabs {
  private readonly ledger = inject(Ledger);
  private readonly injector = inject(Injector);
  private readonly strip = viewChild.required<ElementRef<HTMLDivElement>>('strip');
  readonly t = en;
  private readonly picker = viewChild.required(PeriodPicker);
  private readonly week = computed(() => this.ledger.view().settings.weekStartsOn);
  readonly unit = computed(() => {
    const unit = this.ledger.period().unit;
    return unit === 'all' || unit === 'custom' ? null : unit;
  });
  readonly current = computed(() => {
    const unit = this.unit();
    return unit ? periodIndex(unit, this.ledger.today(), this.week()) : 0;
  });
  readonly selected = computed(() => {
    const period = this.ledger.period();
    if (period.unit === 'all' || period.unit === 'custom') return 0;
    if (this.ledger.future()) return this.current() + 1;
    return period.anchor ? periodIndex(period.unit, period.anchor, this.week()) : this.current();
  });
  // A day strip going back to year one would exceed browser layout limits.
  // Keep the nearby scroll window bounded and shift it in blocks as the user navigates.
  readonly first = computed(() => Math.max(0, Math.floor(this.selected() / 12000) * 12000 - 12000));
  readonly last = computed(() => this.unit() ? this.current() + 1 : 0);
  readonly end = computed(() => Math.min(this.last(), this.first() + 36000));
  readonly jumpLabel = computed(() => en.jump(en.current[this.unit() ?? 'month']));
  readonly center = linkedSignal(this.selected);
  readonly motion = signal<'previous' | 'next' | 'fade' | null>(null);
  readonly swiping = signal(false);
  private dragStart?: { left: number; width: number };

  private label(unit: CalendarUnit, index: number) {
    const offset = index - this.current();
    if (offset === 1) return en.future;
    if (offset === 0) return en.current[unit];
    if (offset === -1) return en.previous[unit];
    const [year, month, day] = periodStart(unit, index, this.week()).split('-');
    if (unit === 'year') return year;
    if (unit === 'quarter') return en.quarter(Math.ceil(Number(month) / 3), year);
    return (unit === 'month' ? '' : day + '/') + month + '/' + year;
  }

  readonly tabs = computed(() => {
    const unit = this.unit();
    const period = this.ledger.period();
    if (!unit) return [{ index: 0, label: period.unit === 'custom' ?
      period.from.split('-').reverse().join('/') + ' – ' + period.through.split('-').reverse().join('/') : en.periods.all }];
    const start = Math.max(this.first(), this.center() - 6);
    const end = Math.min(this.end(), this.center() + 6);
    const indexes = Array.from({ length: end - start + 1 }, (_, i) => start + i);
    if (this.selected() < start) indexes.unshift(this.selected());
    if (this.selected() > end) indexes.push(this.selected());
    return indexes.map(index => ({ index, label: this.label(unit, index) }));
  });

  open(trigger: HTMLButtonElement) {
    this.stopTracking();
    this.swiping.set(false);
    this.motion.set(null);
    this.picker().open(trigger);
  }

  constructor() {
    afterRenderEffect({
      earlyRead: () => (this.selected() - this.first()) * this.tabWidth(),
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
    this.strip().nativeElement.scrollLeft = (index - this.first()) * this.tabWidth();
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
    const middle = this.first() + Math.round(strip.scrollLeft / this.tabWidth());
    this.center.set(Math.max(this.first(), Math.min(middle, this.end())));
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
    if (index < 0 || index > this.last()) return;
    if (index === this.selected()) return this.centerOn(index);
    const unit = this.unit();
    if (!unit) return;
    this.swiping.set(source === 'swipe');
    this.motion.set(source === 'jump' ? 'fade' : index < this.selected() ? 'previous' : 'next');
    const anchor = index > this.current() ? 'future' : index === this.current() ? undefined : periodStart(unit, index, this.week());
    this.ledger.selectPeriod({ unit, anchor });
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
      write: () => strip.querySelector<HTMLButtonElement>('#period-' + index)?.focus({ preventScroll: true }),
    }, { injector: this.injector });
  }

  navigate(event: KeyboardEvent, index: number) {
    if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') return;
    event.preventDefault();
    const next = index + (event.key === 'ArrowLeft' ? -1 : 1);
    if (next < this.first() || next > this.end()) return;
    this.centerOn(next);
    this.focusTab(next);
  }
}
