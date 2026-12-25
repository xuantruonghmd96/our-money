import { Location } from '@angular/common';
import { Component, computed, inject, signal, viewChild } from '@angular/core';
import { rxResource, toSignal } from '@angular/core/rxjs-interop';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { firstValueFrom, map, of } from 'rxjs';
import { ApiClient, Category, MoneyEvent, ParticipantChoice, Transaction, TransactionImpact, TransactionRequest } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { Ledger } from '../../core/ledger';
import { CatalogIcon } from '../../shared/catalog-icon';
import { Avatar } from '../../shared/avatar';
import { calendarDay, instantFor, moveDay } from '../../shared/dates';
import { categoryName, en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { money, toMinor, walletMinor } from '../../shared/money';
import { eventDates } from '../events/event-dates';
import { ParticipantPicker } from '../participants/participant-picker';
import { CategoryForm } from '../categories/category-form';
import { CategoryTree } from '../categories/category-tree';
import { appliesTo, categoryBranches } from '../categories/tree';
import { Sheet } from '../../shared/sheet';

@Component({
  selector: 'app-editor',
  imports: [ParticipantPicker, CategoryForm, CategoryTree, CatalogIcon, Avatar, Icon, RouterLink, ReactiveFormsModule, Sheet],
  templateUrl: './editor.html',
  styleUrl: './editor.css',
})
export class Editor {
  readonly t = en;
  readonly ledger = inject(Ledger);
  private readonly api = inject(ApiClient);
  private readonly router = inject(Router);
  private readonly fb = inject(NonNullableFormBuilder);
  private readonly categorySheet = viewChild.required<Sheet>('categorySheet');
  private readonly categoryTree = viewChild(CategoryTree);
  private readonly route = inject(ActivatedRoute).snapshot;
  private readonly confirm = viewChild.required<Sheet>('confirm');
  readonly id = this.route.paramMap.get('id');
  readonly transfer = this.route.data['action'] === 'transfer';
  readonly adjust = this.route.data['action'] === 'adjust';
  readonly manual = !this.transfer && !this.adjust;
  readonly deleting = signal(false);
  readonly impact = signal<TransactionImpact | null>(null);
  readonly pairedWallet = computed(() => {
    const impact = this.impact();
    return impact && impact.pairedAmountMinor !== null ? this.ledger.view().walletById.get(impact.walletIds[1]) : undefined;
  });
  readonly feeWallet = computed(() => this.ledger.view().walletById.get(this.impact()?.feeWalletId ?? ''));
  readonly pairedAmount = this.fb.control('');
  readonly participant = signal<ParticipantChoice | null | undefined>(undefined);
  readonly event = signal<Pick<MoneyEvent, 'id' | 'name'> | null | undefined>(undefined);
  readonly eventDates = eventDates;
  readonly showEvents = signal(false);
  readonly events = rxResource({
    params: () => this.showEvents() || undefined,
    stream: () => this.api.listEvents(),
  });
  readonly money = money;
  private readonly page = inject(EditorPage);
  readonly cancelLink = this.page.cancelLink;
  readonly fromDebt = !!this.page.person;
  readonly original = this.page.draft.value()!.original;
  readonly originalAmount = this.original ? money(this.original.amountMinor, this.original.currency, true) : '';
  readonly name = categoryName;
  readonly direction = signal<Category['type']>(this.original?.type ?? 'expense');
  readonly selected = signal(this.ledger.view().categoryById.get(this.original?.categoryId ?? ''));
  readonly created = signal<Category[]>([]);
  readonly categoryOptions = computed(() => {
    const created = this.created();
    const rows = [...created, ...this.ledger.view().categories.filter(c => !created.some(row => row.id === c.id))];
    return categoryBranches(rows, this.direction(), c =>
      (!!this.original || !c.hiddenFromCreation) && (appliesTo(c, this.walletId()) ||
        (this.original?.categoryId === c.id && this.original.walletId === this.walletId())));
  });
  readonly choices = computed(() => this.categoryOptions()
    .flatMap(({ parent, selectable, children }) => selectable ? [parent, ...children] : children));
  readonly busy = signal(false);
  readonly error = signal('');
  readonly submitted = signal(false);
  private readonly initialWallet = this.ledger.view().activeWallets.find(w => w.id === this.route.queryParamMap.get('wallet')) ??
    this.ledger.view().wallet ??
    this.ledger.view().activeWallets.find(w => w.id === sessionStorage.getItem('our-money.last-wallet')) ??
    this.ledger.view().activeWallets[0];

  readonly form = this.fb.group({
    walletId: this.original?.walletId ?? this.initialWallet?.id ?? '',
    amount: [this.original ? money(this.original.amountMinor, this.original.currency) : '', Validators.required],
    note: this.adjust ? en.adjustment : this.original?.note ?? '',
    received: '', fee: '', addFee: false,
    date: [this.original?.localDate ?? (!this.fromDebt && this.ledger.future() ? moveDay(this.ledger.today(), 1) : this.ledger.today()), Validators.required],
    excluded: this.adjust || this.transfer || this.original?.includeInReports === false,
  });
  readonly fields = this.form.controls;
  readonly walletId = toSignal(this.fields.walletId.valueChanges, { initialValue: this.fields.walletId.value });
  readonly date = toSignal(this.fields.date.valueChanges, { initialValue: this.fields.date.value });
  readonly wallet = computed(() => this.ledger.view().walletById.get(this.walletId()));
  readonly destinationId = signal('');
  readonly destination = computed(() => this.ledger.view().walletById.get(this.destinationId()));
  readonly choosingDestination = signal(false);
  readonly cross = computed(() => !!this.destination() && this.destination()?.currency !== this.wallet()?.currency);
  readonly balance = rxResource({
    params: () => this.adjust && this.walletId() && this.date() ? { id: this.walletId(), date: this.date() } : undefined,
    stream: ({ params }) => this.api.getWallet(params.id, { asOf: params.date }),
  });

  constructor() {
    if (this.fromDebt && !this.original) {
      this.changeType('debt');
      const category = this.choices().find(c => c.id === this.route.queryParamMap.get('category'));
      this.selected.set(category);
      this.participant.set(this.page.draft.value()!.participant);
      const wallet = this.initialWallet;
      const state = inject(Location).getState() as { outstandingMinor?: unknown } | null;
      const outstandingMinor = state?.outstandingMinor;
      const systemKey = category?.systemKey;
      if ((systemKey === 'debt.repay' || systemKey === 'debt.collect') &&
          wallet && wallet.id === this.route.queryParamMap.get('wallet') &&
          typeof outstandingMinor === 'bigint' && outstandingMinor > 0n) {
        this.fields.amount.setValue(money(outstandingMinor, wallet.currency));
      }
    }
    if (this.adjust) this.fields.excluded.disable();
    if (this.original?.eventId && this.original.eventName)
      this.event.set({ id: this.original.eventId, name: this.original.eventName });
    if (this.original?.participantId && this.original.participantName)
      this.participant.set({ id: this.original.participantId, name: this.original.participantName });
    if (this.transfer) this.setDestination(this.ledger.view().activeWallets.find(w => w.id !== this.walletId())?.id ?? '');
  }

  setDestination(id: string) {
    this.destinationId.set(id);
    this.fields.received.reset();
    if (!this.fields.note.dirty) this.fields.note.setValue(id ? en.transferTo(this.destination()!.name) : '');
  }

  get difference() {
    if (!this.balance.hasValue() || this.amount === null) return null;
    return this.amount - this.balance.value().balanceMinor;
  }

  get received() { return toMinor(this.fields.received.value, this.destination()?.currency ?? 'VND'); }
  get fee() { return toMinor(this.fields.fee.value, this.wallet()?.currency ?? 'VND'); }

  readonly dateLabel = computed(() => {
    if (!this.date()) return en.date;
    const weekday = calendarDay(this.date()).toLocaleDateString('en', { weekday: 'short' });
    return (this.date() === this.ledger.today() ? en.today + ', ' : '') +
      weekday + ' ' + this.date().split('-').reverse().join('/');
  });

  changeType(type: Category['type']) {
    if (this.direction() !== type) {
      this.direction.set(type);
      this.defaultFlag(type);
      const category = this.manual && !this.original && type === 'debt'
        ? this.choices().find(c => c.systemKey === 'debt.lend')
        : undefined;
      this.selected.set(category);
    }
  }

  private defaultFlag(type: Category['type'], categoryId?: string) {
    if (this.fields.excluded.dirty || this.original?.reportFlagOverridden) return;
    this.fields.excluded.setValue(this.original && this.original.categoryId === categoryId
      ? !this.original.includeInReports : type === 'debt');
  }

  changeDate(step: number) {
    const date = moveDay(this.date() || this.ledger.today(), step);
    if (/^\d{4}-/.test(date) && !date.startsWith('0000')) this.fields.date.setValue(date);
  }

  get amount() {
    const currency = this.wallet()?.currency ?? 'VND';
    return this.adjust ? walletMinor(this.fields.amount.value, currency, true) : toMinor(this.fields.amount.value, currency);
  }

  formatAmount(field: 'amount' | 'fee' | 'received' = 'amount') {
    const amount = this[field];
    const wallet = field === 'received' ? this.destination() : this.wallet();
    if (amount !== null && wallet) this.fields[field].setValue(money(amount, wallet.currency));
  }

  changeWallet(id: string) {
    if (this.choosingDestination()) return this.setDestination(id);
    if (this.transfer && this.destinationId() === id) this.setDestination(this.walletId());
    this.fields.walletId.setValue(id);
    if (!this.choices().some(c => c.id === this.selected()?.id)) this.selected.set(undefined);
  }

  createdCategory(category: Category | null) {
    if (!category || category.type === 'debt') return;
    this.created.update(items => [category, ...items]);
    if (appliesTo(category, this.walletId())) {
      this.direction.set(category.type);
      this.defaultFlag(category.type, category.id);
      this.selected.set(category);
    } else {
      this.openCategoryPicker();
    }
  }

  openCategoryPicker() {
    this.categoryTree()?.reset();
    this.categorySheet().open();
  }

  select(category: Category) {
    this.defaultFlag(category.type, category.id);
    this.selected.set(category);
    this.categorySheet().close();
  }

  async preview(deleting: boolean) {
    if (!this.id || this.busy()) return;
    this.busy.set(true);
    this.error.set('');
    try {
      const impact = await firstValueFrom(this.api.getTransactionImpact(this.id, { deleting }));
      if (!!this.original?.pairedTransactionId !== (impact.pairedAmountMinor !== null) ||
          impact.walletIds.some(id => !this.ledger.view().walletById.has(id))) {
        this.error.set(en.pairChanged);
        return;
      }
      this.deleting.set(deleting);
      this.impact.set(impact);
      if (impact.pairedAmountMinor !== null && this.pairedWallet())
        this.pairedAmount.reset(money(impact.pairedAmountMinor, this.pairedWallet()!.currency));
      this.confirm().open();
    } catch (error) {
      this.error.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }

  async save(applyToPair?: boolean) {
    this.submitted.set(true);
    const amountMinor = this.amount;
    const category = this.selected();
    if (this.form.invalid || amountMinor === null || this.busy()) return;
    if (this.adjust && !this.difference) return;
    if (this.transfer && (!this.destination() || (this.cross() && !this.received) ||
        (this.fields.addFee.value && !this.fee))) return;
    if (this.manual && !category) return;
    if (this.original?.pairedTransactionId && applyToPair === undefined) return this.preview(false);

    const { walletId, note, date, excluded, addFee } = this.form.getRawValue();
    const timing = {
      localDate: date,
      occurredAt: this.original?.localDate === date ? this.original.occurredAt : instantFor(date, this.original?.occurredAt),
    };
    const includeInReports = this.fields.excluded.dirty ? !excluded : undefined;
    this.busy.set(true);
    this.error.set('');
    try {
      if (this.adjust) {
        await firstValueFrom(this.api.adjustBalance(walletId, { ...timing, newBalanceMinor: amountMinor }));
      } else if (this.transfer) {
        await firstValueFrom(this.api.createTransfer({
          ...timing, fromWalletId: walletId, toWalletId: this.destinationId(), amountMinor, includeInReports,
          receivedAmountMinor: this.cross() ? this.received! : undefined, feeMinor: addFee ? this.fee! : undefined,
          note: this.fields.note.dirty ? note.trim() : null,
        }));
      } else {
        const pair = this.pairedWallet();
        const body: TransactionRequest = {
          ...timing, walletId, categoryId: category!.id, amountMinor, note: note.trim() || null, includeInReports,
          eventId: this.event() === null ? null : this.event()?.id,
          participantId: this.participant() === null ? null : this.participant()?.id, applyToPair,
        };
        if (applyToPair && pair && pair.currency !== this.wallet()?.currency) {
          const other = toMinor(this.pairedAmount.value, pair.currency);
          if (!other) {
            this.pairedAmount.setErrors({ invalid: true });
            return;
          }
          if (amountMinor !== this.original?.amountMinor || this.pairedAmount.dirty) body.pairedAmountMinor = other;
        }
        if (applyToPair !== undefined) this.confirm().close();
        await firstValueFrom(this.id ? this.api.updateTransaction(this.id, body) : this.api.createTransaction(body));
      }
      sessionStorage.setItem('our-money.last-wallet', walletId);
      const { wallet, currency } = this.ledger.view();
      if (this.fromDebt) {
        await this.router.navigate(this.id ? ['/debt'] : this.cancelLink, { replaceUrl: true });
        return;
      }
      if (wallet && wallet.id !== walletId) this.ledger.select(walletId);
      else if (!wallet && this.wallet()!.currency !== currency) this.ledger.select(this.wallet()!.currency);
      await this.router.navigateByUrl('/transactions', { replaceUrl: true });
    } catch (error) {
      this.error.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }

  async remove(applyToPair?: boolean) {
    if (!this.id || this.busy()) return;
    this.confirm().close();
    this.busy.set(true);
    try {
      await firstValueFrom(this.api.deleteTransaction(this.id, { applyToPair }));
      await this.router.navigateByUrl(this.fromDebt ? '/debt' : '/transactions', { replaceUrl: true });
    } catch (error) {
      this.error.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }
}

interface Draft {
  original?: Transaction;
  participant?: ParticipantChoice;
}

// Debt history can open an entry outside the current wallet or period. Resolve
// it before constructing the form so background refreshes never reset edits.
@Component({
  selector: 'app-editor-page',
  imports: [Editor, RouterLink, Icon],
  template: `
    @if (draft.error() || (draft.hasValue() && !draft.value())) {
      <main class="page">
        <header class="top"><a class="icon" [routerLink]="cancelLink" [attr.aria-label]="t.back"><app-icon name="back" /></a></header>
        <section class="empty">
          <p role="alert">{{ draft.error() ? message(draft.error()) : t.missing }}</p>
          <button class="link" (click)="draft.reload()">{{ t.retry }}</button>
        </section>
      </main>
    } @else if (draft.hasValue()) { <app-editor /> }
    @else { <p class="empty" role="status">{{ t.loading }}</p> }
  `,
})
export class EditorPage {
  private readonly route = inject(ActivatedRoute).snapshot;
  private readonly ledger = inject(Ledger);
  private readonly api = inject(ApiClient);
  readonly t = en;
  readonly message = errorMessage;
  readonly person = this.route.queryParamMap.get('person');
  readonly cancelLink = this.person ? ['/debt', this.person] : ['/transactions'];
  readonly draft = rxResource<Draft | null, unknown>({
    stream: () => {
      const id = this.route.paramMap.get('id');
      if (id) {
        const original = this.ledger.view().transactions.find(t => t.id === id);
        return original ? of({ original }) : this.api.getTransaction(id).pipe(map(original => ({ original })));
      }
      if (this.person && this.person !== 'someone') {
        return this.api.listTransactionParticipants().pipe(map(people => {
          const participant = people.find(p => p.id === this.person);
          return participant ? { participant } : null;
        }));
      }
      return of({});
    },
  });
}
