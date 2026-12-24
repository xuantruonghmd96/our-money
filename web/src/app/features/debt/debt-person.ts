import { Component, computed, inject } from '@angular/core';
import { rxResource } from '@angular/core/rxjs-interop';
import { ActivatedRoute, RouterLink } from '@angular/router';
import { forkJoin, map } from 'rxjs';
import { ApiClient } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { Ledger } from '../../core/ledger';
import { categoryName, en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { money } from '../../shared/money';
import { appliesTo } from '../categories/tree';
import { debtHistory, shortDate } from './history';

@Component({
  selector: 'app-debt-person',
  imports: [Icon, RouterLink],
  templateUrl: './debt-person.html',
  styles: `
    .summary { padding: 16px 20px; overflow-wrap: anywhere; }
    .balance { font-size: 36px; text-align: left; letter-spacing: -1px; margin-top: 2px; }
    .actions { display: flex; gap: 12px; margin-top: 16px; }
    .actions a { flex: 1; border: 1px solid var(--divider-strong); border-radius: 12px; font-size: 15px; }
    .actions a:first-child { color: var(--text); }
    .row { min-height: 64px; }
    .avatar { background: var(--cat-gray); color: var(--logo-surface); }
  `,
})
export class DebtPerson {
  readonly ledger = inject(Ledger);
  private readonly api = inject(ApiClient);
  readonly key = inject(ActivatedRoute).snapshot.paramMap.get('person')!;
  readonly t = en;
  readonly message = errorMessage;
  readonly money = money;
  readonly name = categoryName;
  readonly date = shortDate;
  readonly history = rxResource({
    stream: () => forkJoin({ debts: this.api.getDebtBalances(), entries: this.api.listTransactions({}) }).pipe(
      map(({ debts, entries }) => {
        const id = this.key === 'someone' ? null : this.key;
        const person = debts.people.find(p => p.participantId === id);
        if (!person) return null;
        const amount = person.balanceMinor;
        return {
          name: person.participantName ?? en.someone, amount, currency: debts.currency,
          entries: debtHistory(entries, id, debts.currency),
          keys: amount > 0n ? ['debt.lend', 'debt.collect'] : amount < 0n ?
            ['debt.borrow', 'debt.repay'] : ['debt.lend', 'debt.borrow'],
        };
      }),
    ),
  });
  readonly wallets = computed(() => this.ledger.view().activeWallets.filter(w => w.currency === this.history.value()?.currency));
  readonly actions = computed(() => this.history.value()?.keys.flatMap(key => {
    const category = this.ledger.view().categories.find(c => c.systemKey === key);
    if (!category || category.hiddenFromCreation) return [];
    const eligible = this.wallets().filter(w => appliesTo(category, w.id));
    const wallet = eligible.find(w => w.id === this.ledger.view().wallet?.id) ?? eligible[0];
    return wallet ? [{ category, wallet }] : [];
  }));
}
