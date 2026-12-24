import { ChangeDetectorRef, Component, DestroyRef, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { CategoryType } from '../../core/api/client';
import { Ledger } from '../../core/ledger';
import { appearance, Avatar } from '../../shared/avatar';
import { en, categoryName } from '../../shared/english';
import { PeriodSwipe } from '../../shared/period-swipe';
import { PeriodTabs } from '../../shared/period-tabs';
import { breakdown, money } from '../../shared/money';
import { PeriodHeader } from '../../shared/period-header';
import { Icon } from '../../shared/icon';
import { Summary } from '../../shared/summary';

@Component({
  selector: 'app-report',
  imports: [Avatar, Icon, PeriodHeader, RouterLink, PeriodTabs, PeriodSwipe, Summary],
  templateUrl: './report.html',
  styles: `
    .debt { min-height: 64px; }
    .chart { display: flow-root; }
    .ring { position: relative; display: grid; place-items: center; width: 180px; height: 180px; margin: 6px auto 8px; }
    svg { position: absolute; inset: 0; transform: rotate(-90deg); }
    .ring b { text-align: center; font-size: 20px; line-height: 1.15; font-variant-numeric: tabular-nums;
      letter-spacing: -.5px; max-width: 114px; overflow-wrap: anywhere; }
    .ring b.long { font-size: 15px; }
    .row { gap: 14px; }
    .zero { padding: 28px 20px 40px; text-align: center; }
  `,
})
export class Report {
  private readonly changeDetector = inject(ChangeDetectorRef);
  private readonly destroyRef = inject(DestroyRef);
  readonly directions: CategoryType[] = ['expense', 'income'];
  readonly t = en;
  readonly ledger = inject(Ledger);
  readonly money = money;
  readonly name = categoryName;
  readonly type = signal<CategoryType>('expense');

  selectType(direction: CategoryType) {
    if (this.type() === direction) return;
    if (!document.startViewTransition || matchMedia('(prefers-reduced-motion: reduce)').matches) {
      this.type.set(direction);
      return;
    }
    document.startViewTransition(() => {
      if (this.destroyRef.destroyed) return;
      this.type.set(direction);
      this.changeDetector.detectChanges();
    });
  }

  readonly chart = computed(() => {
    const { report, categoryById } = this.ledger.view();
    if (!report) return null;
    const total = this.type() === 'income' ? report.inflowMinor : report.outflowMinor;
    const rows = report.categories.filter(c => c.type === this.type());
    const slices = breakdown(rows, total).map(slice => {
      const category = categoryById.get(slice.categoryId)!;
      return { ...slice, category, color: appearance(category).color };
    });
    return { total: money(total, report.currency), slices };
  });
}
