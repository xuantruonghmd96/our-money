import { Directive, ElementRef, inject, input } from '@angular/core';
import type { PeriodTabs } from './period-tabs';

@Directive({
  selector: '[appPeriodSwipe]',
  host: {
    '(pointerdown)': 'start($event)',
    '(pointermove)': 'move($event)',
    '(pointerup)': 'finish($event)',
    '(pointercancel)': 'cancel()',
    '[attr.data-motion]': 'appPeriodSwipe().motion()',
    '[class.swipe]': 'appPeriodSwipe().swiping()',
    '[class.scoped]': '!!panel.startViewTransition',
  },
})
export class PeriodSwipe {
  protected readonly panel = inject(ElementRef<HTMLElement>).nativeElement as
    HTMLElement & { startViewTransition?: Document['startViewTransition'] };
  readonly appPeriodSwipe = input.required<PeriodTabs>();
  private origin?: PointerEvent;
  private width = 0;
  private offset = 0;
  private transition?: ViewTransition;

  protected start(event: PointerEvent) {
    // A second finger cancels the gesture. Leave pinch zoom and vertical pans to the browser.
    if (!this.appPeriodSwipe().unit() || event.pointerType !== 'touch' || !event.isPrimary) return this.cancel();
    this.transition?.skipTransition();
    this.transition = undefined;
    this.panel.classList.remove('returning');
    this.origin = event;
    this.width = this.panel.clientWidth;
  }

  protected move(event: PointerEvent) {
    const start = this.origin;
    if (!start || start.pointerId !== event.pointerId) return;
    const dx = event.clientX - start.clientX;
    const dy = event.clientY - start.clientY;
    if (!this.offset && (Math.abs(dx) < 6 || Math.abs(dx) < 1.5 * Math.abs(dy))) return;

    const tabs = this.appPeriodSwipe();
    const previous = tabs.selected() > 0 ? this.width : 0;
    const next = tabs.selected() <= tabs.current() ? this.width : 0;
    this.offset = Math.max(-next, Math.min(previous, dx));
    tabs.drag(this.offset / this.width);
    this.panel.classList.add('dragging');
    this.panel.style.setProperty('--drag-x', this.offset + 'px');
  }

  protected cancel() {
    this.origin = undefined;
    if (this.offset) this.panel.classList.add('returning');
    this.reset();
    this.appPeriodSwipe().cancelDrag();
  }

  private reset() {
    this.offset = 0;
    this.panel.classList.remove('dragging');
    this.panel.style.removeProperty('--drag-x');
  }

  protected finish(event: PointerEvent) {
    const start = this.origin;
    if (!start || start.pointerId !== event.pointerId) return;
    const dx = event.clientX - start.clientX;
    const dy = event.clientY - start.clientY;
    if (Math.abs(dx) < 48 || Math.abs(dx) < 1.5 * Math.abs(dy)) return this.cancel();

    const tabs = this.appPeriodSwipe();
    const index = tabs.selected() + (dx < 0 ? 1 : -1);
    if (index < 0 || index > tabs.last()) return this.cancel();
    this.origin = undefined;

    // Continue from the finger's last position, moving only the remaining distance.
    const remaining = (dx < 0 ? this.width : -this.width) + this.offset;
    this.panel.style.setProperty('--slide-from', remaining + 'px');
    const select = () => {
      this.reset();
      tabs.select(index, 'swipe');
    };
    if (this.panel.startViewTransition && !matchMedia('(prefers-reduced-motion: reduce)').matches) {
      this.transition = this.panel.startViewTransition(select);
      // A new touch can interrupt the snapshot before the browser has painted it.
      this.transition.ready.catch(error => {
        if (error.name !== 'AbortError') throw error;
      });
    } else {
      select();
    }
  }
}
