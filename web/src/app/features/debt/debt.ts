import { NgTemplateOutlet } from '@angular/common';
import { Component, computed, inject } from '@angular/core';
import { rxResource } from '@angular/core/rxjs-interop';
import { RouterLink } from '@angular/router';
import { ApiClient } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { Ledger } from '../../core/ledger';
import { categoryName, en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { money } from '../../shared/money';
import { PersonAvatar } from '../participants/person-avatar';
import { shortDate } from './history';

@Component({
  selector: 'app-debt',
  imports: [RouterLink, Icon, PersonAvatar, NgTemplateOutlet],
  templateUrl: './debt.html',
  styles: `
    .totals { padding: 12px 20px 14px; display: grid; grid-template-columns: 1fr minmax(0, auto);
      gap: 6px 12px; font-size: 15px; }
    .totals .amount { max-width: none; }
    .net { grid-column: 1 / -1; justify-self: end; margin-top: 2px; padding-top: 8px;
      border-top: 1px solid var(--divider-strong); min-width: min(170px, 100%); }
    .omitted { grid-column: 1 / -1; }
    a.row { min-height: 64px; }
    .avatar { background: var(--cat-gray); color: var(--logo-surface); }
    summary { cursor: pointer; }
    details[open] summary app-icon { transform: rotate(90deg); }
  `,
})
export class Debt {
  private readonly api = inject(ApiClient);
  readonly ledger = inject(Ledger);
  readonly t = en;
  readonly message = errorMessage;
  readonly money = money;
  readonly name = categoryName;
  readonly date = shortDate;
  readonly debts = rxResource({ stream: () => this.api.getDebtBalances() });
  readonly groups = computed(() => {
    const people = this.debts.value()?.people ?? [];
    return [
      { settled: false, people: people.filter(p => p.balanceMinor !== 0n) },
      { settled: true, people: people.filter(p => p.balanceMinor === 0n) },
    ];
  });
}
