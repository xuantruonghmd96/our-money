import { Component, DestroyRef, ElementRef, afterRenderEffect, inject, input, model, output, signal, viewChild } from '@angular/core';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { Ledger } from '../core/ledger';
import { AddWallet } from '../features/wallets/add-wallet';
import { CatalogIcon } from './catalog-icon';
import { en } from './english';
import { Icon } from './icon';
import { money } from './money';
import { Sheet } from './sheet';

@Component({
  selector: 'app-period-header',
  imports: [CatalogIcon, Icon, AddWallet, Sheet, RouterLink],
  templateUrl: './period-header.html',
  styleUrl: './period-header.css',
})
export class PeriodHeader {
  private readonly router = inject(Router);
  readonly ledger = inject(Ledger);
  readonly t = en;
  readonly money = money;
  readonly report = input(false);
  readonly pickPeriod = output<void>();
  readonly filter = model('');
  private readonly route = inject(ActivatedRoute);
  private readonly query = viewChild<ElementRef<HTMLInputElement>>('query');
  readonly search = signal(this.route.snapshot.queryParamMap.has('search'));
  readonly action = signal<'transfer' | 'adjust-balance'>('transfer');

  constructor() {
    afterRenderEffect(() => this.query()?.nativeElement.focus());

    // The pinned area includes the tabs and can grow when the wallet or period label wraps.
    const header = inject(ElementRef<HTMLElement>).nativeElement.closest('header')!;
    const resize = new ResizeObserver(([entry]) => {
      header.parentElement?.style.setProperty('--period-header-height', entry.borderBoxSize[0].blockSize + 'px');
    });
    resize.observe(header);
    inject(DestroyRef).onDestroy(() => resize.disconnect());
  }

  clearSearch() {
    this.search.set(false);
    this.filter.set('');
    if (this.route.snapshot.queryParamMap.has('search')) {
      void this.router.navigateByUrl('/transactions', { replaceUrl: true });
    }
  }

  startSearch() {
    if (this.report()) void this.router.navigate(['/transactions'], { queryParams: { search: true } });
    else this.search.set(true);
  }
}
