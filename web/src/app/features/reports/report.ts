import { NgTemplateOutlet } from '@angular/common';
import { ChangeDetectorRef, Component, DestroyRef, ElementRef, Injector, afterNextRender, computed, inject, linkedSignal, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import type { Category, CategoryType } from '../../core/api/client';
import { Ledger } from '../../core/ledger';
import { appearance, Avatar } from '../../shared/avatar';
import { en, categoryName } from '../../shared/english';
import { PeriodSwipe } from '../../shared/period-swipe';
import { PeriodTabs } from '../../shared/period-tabs';
import { money } from '../../shared/money';
import { calendarDay } from '../../shared/dates';
import { PeriodHeader } from '../../shared/period-header';
import { Icon } from '../../shared/icon';
import { activityGroups, activityTrend, categoryBreakdown, donutCallouts, signedAmount } from './report-data';

interface Drilldown {
  id: string;
  mode: 'children' | 'trend';
  source: 'row' | 'slice';
}

@Component({
  selector: 'app-report',
  imports: [Avatar, Icon, NgTemplateOutlet, PeriodHeader, RouterLink, PeriodTabs, PeriodSwipe],
  templateUrl: './report.html',
  styleUrls: ['./report.css', './report-trend.css'],
})
export class Report {
  private readonly changeDetector = inject(ChangeDetectorRef);
  private readonly destroyRef = inject(DestroyRef);
  private readonly element = inject<ElementRef<HTMLElement>>(ElementRef);
  private readonly injector = inject(Injector);
  readonly directions: CategoryType[] = ['expense', 'income'];
  readonly t = en;
  readonly ledger = inject(Ledger);
  readonly money = money;
  readonly name = (category?: Category) => category ? categoryName(category) : this.t.category;
  readonly signedAmount = signedAmount;
  readonly type = signal<CategoryType>('expense');
  private readonly path = linkedSignal({ source: () => this.ledger.view(), computation: (): Drilldown[] => [] });
  readonly current = computed(() => this.path().at(-1));
  readonly selection = computed(() => this.ledger.view().categoryById.get(this.current()?.id ?? ''));
  readonly backName = computed(() => {
    const previous = this.path().at(-2);
    const category = previous && this.ledger.view().categoryById.get(previous.id);
    return this.t.backTo(category ? this.name(category) : this.type() === 'income' ? this.t.income : this.t.expense);
  });

  selectType(direction: CategoryType) {
    if (this.type() === direction) return;
    const update = () => { this.type.set(direction); this.path.set([]); };
    if (!document.startViewTransition || matchMedia('(prefers-reduced-motion: reduce)').matches) {
      update();
      return;
    }
    document.startViewTransition(() => {
      if (this.destroyRef.destroyed) return;
      update();
      this.changeDetector.detectChanges();
    });
  }

  selectCategory(id: string, source: Drilldown['source']) {
    const canOpenChildren = !this.current() && this.ledger.view().categories.some(category => category.parentId === id);
    this.path.update(path => [...path, { id, source, mode: canOpenChildren ? 'children' : 'trend' }]);
    this.focus('[data-category-heading]');
  }

  back() {
    const previous = this.current();
    if (!previous) return;
    this.path.update(path => path.slice(0, -1));
    this.focus(`[data-report-${previous.source}="${previous.id}"]`);
  }

  private focus(selector: string) {
    afterNextRender(() => this.element.nativeElement.querySelector<HTMLElement>(selector)?.focus(), { injector: this.injector });
  }

  readonly entries = computed(() => {
    const { report, transactions } = this.ledger.view();
    return transactions.filter(entry => entry.currency === report?.currency);
  });

  readonly activity = computed(() => {
    const entries = this.entries();
    const { wallet, report, range, period } = this.ledger.view();
    return {
      scope: [wallet?.id, report?.currency, period.unit, range.from, range.to].join('/'),
      debt: activityGroups(entries.filter(entry => entry.type === 'debt'), entry => entry.participantName ? entry.participantId : null),
      other: activityGroups(entries.filter(entry => entry.type !== 'debt' && !entry.includeInReports), entry => entry.categoryId),
    };
  });

  readonly chart = computed(() => {
    const { report, categoryById } = this.ledger.view();
    const current = this.current();
    if (!report || current?.mode === 'trend') return null;
    const rows = report.categories.filter(row => row.type === this.type());
    const graph = categoryBreakdown(rows, categoryById, current?.id);
    const slices = graph.rows.map(slice => {
      const category = categoryById.get(slice.categoryId)!;
      return { ...slice, category, name: current?.id === category.id ? this.t.directEntries : this.name(category),
        color: appearance(category).color };
    });
    const { rotation, callouts } = donutCallouts(graph.rows);
    const labels = callouts.map(label => ({ ...label, slice: slices.find(slice => slice.categoryId === label.id)! }));
    return { total: money(graph.total, report.currency), slices, rotation, labels };
  });

  readonly trend = computed(() => {
    const { report, period, range, settings } = this.ledger.view();
    const current = this.current();
    if (!report || current?.mode !== 'trend') return null;
    const entries = this.entries().filter(entry => entry.includeInReports && entry.categoryId === current.id);
    return activityTrend(entries, period, range, report.currency, settings.weekStartsOn, this.ledger.future());
  });

  readonly trendTotal = computed(() => {
    const id = this.current()?.id;
    return this.ledger.view().report?.categories.find(row => row.categoryId === id)?.amountMinor ?? 0n;
  });

  readonly selectedBar = linkedSignal({ source: this.trend, computation: trend => trend?.highest ?? 0 });

  selectBar(index: number, range: HTMLInputElement) {
    this.selectedBar.set(index);
    range.focus({ preventScroll: true });
  }

  activityDate(date: string) {
    return calendarDay(date).toLocaleDateString('en', { day: 'numeric', month: 'short' });
  }
}
