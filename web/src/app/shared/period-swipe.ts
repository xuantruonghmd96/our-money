import { Directive, input } from '@angular/core';
import type { PeriodTabs } from './period-tabs';

@Directive({
  selector: '[appPeriodSwipe]',
  host: {
    '(pointerdown)': 'start($event)',
    '(pointerup)': 'finish($event)',
    '(pointercancel)': 'origin = undefined',
    '[attr.data-motion]': 'appPeriodSwipe().motion()',
  },
})
export class PeriodSwipe {
  readonly appPeriodSwipe = input.required<PeriodTabs>();
  protected origin?: PointerEvent;

  protected start(event: PointerEvent) {
    // A second finger cancels the gesture. Leave pinch zoom and vertical pans to the browser.
    this.origin = event.pointerType === 'touch' && event.isPrimary ? event : undefined;
  }

  protected finish(event: PointerEvent) {
    const start = this.origin;
    this.origin = undefined;
    if (!start || start.pointerId !== event.pointerId) return;

    const dx = event.clientX - start.clientX;
    const dy = event.clientY - start.clientY;
    if (Math.abs(dx) < 48 || Math.abs(dx) < 1.5 * Math.abs(dy)) return;

    const tabs = this.appPeriodSwipe();
    tabs.select(tabs.selected() + (dx < 0 ? 1 : -1));
  }
}
