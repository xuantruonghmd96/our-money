import { Component, input } from '@angular/core';
import { Report } from '../core/api/client';
import { money } from './money';
import { en } from './english';
import { Icon } from './icon';

@Component({
  selector: 'app-summary',
  imports: [Icon],
  template: `
    @let data = report();
    <span class="totals muted">
      <span>{{ t.inflow }}</span><b class="in">{{ money(data.inflowMinor, data.currency) }}</b>
      <span>{{ t.outflow }}</span><b class="out">{{ money(data.outflowMinor, data.currency) }}</b>
    </span>
    <span class="net">
      @if (link()) { <span class="inline">{{ t.viewReport }}<app-icon name="right" [size]="16" /></span> }
      @else if (!data.omittedCurrencies.length) { <span class="muted currency">{{ t.totalsIn }} {{ data.currency }}</span> }
      <b><span class="sr">{{ t.net }}</span>{{ money(data.netMinor, data.currency, false, true) }}</b>
    </span>
    @if (data.omittedCurrencies.length || showCurrency()) {
      <span class="sub">{{ t.totalsIn }} {{ data.currency }}
        @if (data.omittedCurrencies.length) { · {{ t.omitted }} {{ data.omittedCurrencies.join(', ') }} }
      </span>
    }
  `,
  styles: `
    :host { display: block; padding: 10px 20px; font-size: 15px; font-variant-numeric: tabular-nums; }
    .totals { display: grid; grid-template-columns: 1fr minmax(0, auto); gap: 6px 12px; }
    b { text-align: right; overflow-wrap: anywhere; }
    .net { margin-top: 8px; display: flex; justify-content: space-between; align-items: end; gap: 8px; }
    .net b { border-top: 1px solid var(--divider-strong); padding-top: 8px; min-width: min(160px, 50%); margin-left: auto; }
    .inline { flex: none; font-size: 14px; font-weight: 600; color: var(--accent); gap: 2px; }
    .currency { font-size: 14px; }
    .sub { margin-top: 8px; }
  `,
})
export class Summary {
  readonly report = input.required<Report>();
  readonly link = input(false);
  readonly showCurrency = input(false);
  readonly money = money;
  readonly t = en;
}
