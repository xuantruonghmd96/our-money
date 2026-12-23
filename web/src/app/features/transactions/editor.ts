import { Component, computed, inject, signal, viewChild } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { ApiClient, Category, CategoryType, TransactionRequest } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { Ledger } from '../../core/ledger';
import { CatalogIcon } from '../../shared/catalog-icon';
import { Avatar } from '../../shared/avatar';
import { calendarDay, instantFor, moveDay } from '../../shared/dates';
import { categoryName, en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { money, toMinor } from '../../shared/money';
import { Sheet } from '../../shared/sheet';

@Component({
  selector: 'app-editor',
  imports: [CatalogIcon, Avatar, Icon, RouterLink, ReactiveFormsModule, Sheet],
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
  readonly id = inject(ActivatedRoute).snapshot.paramMap.get('id');
  readonly original = this.ledger.view().transactions.find(t => t.id === this.id);
  readonly originalAmount = this.original ? money(this.original.amountMinor, this.original.currency, true) : '';
  readonly name = categoryName;
  readonly direction = signal<CategoryType>(this.original?.type ?? 'expense');
  readonly selected = signal(this.ledger.view().categoryById.get(this.original?.categoryId ?? ''));
  readonly created = signal<Category[]>([]);
  readonly choices = computed(() =>
    [...this.created(), ...this.ledger.view().categories].filter(c => c.type === this.direction()));
  readonly busy = signal(false);
  readonly error = signal('');
  readonly submitted = signal(false);
  readonly adding = signal(false);
  readonly categoryError = signal('');
  readonly categoryName = this.fb.control('', [Validators.required, Validators.pattern(/\S/)]);
  readonly categoryForm = this.fb.group({ name: this.categoryName });

  private readonly initialWallet = this.ledger.view().wallet ??
    this.ledger.view().activeWallets.find(w => w.id === sessionStorage.getItem('our-money.last-wallet')) ??
    this.ledger.view().activeWallets[0];

  readonly form = this.fb.group({
    walletId: this.original?.walletId ?? this.initialWallet?.id ?? '',
    amount: [this.original ? money(this.original.amountMinor, this.original.currency) : '', Validators.required],
    note: this.original?.note ?? '',
    date: [this.original?.localDate ?? (this.ledger.future() ? this.ledger.range().from : this.ledger.today()), Validators.required],
    excluded: this.original?.includeInReports === false,
  });
  readonly fields = this.form.controls;
  readonly walletId = toSignal(this.fields.walletId.valueChanges, { initialValue: this.fields.walletId.value });
  readonly date = toSignal(this.fields.date.valueChanges, { initialValue: this.fields.date.value });
  readonly wallet = computed(() => this.ledger.view().walletById.get(this.walletId()));
  readonly dateLabel = computed(() => {
    if (!this.date()) return en.date;
    const weekday = calendarDay(this.date()).toLocaleDateString('en', { weekday: 'short' });
    return (this.date() === this.ledger.today() ? en.today + ', ' : '') +
      weekday + ' ' + this.date().split('-').reverse().join('/');
  });

  changeType(type: CategoryType) {
    if (this.direction() !== type) {
      this.direction.set(type);
      this.selected.set(undefined);
    }
  }

  changeDate(step: number) {
    const date = moveDay(this.date() || this.ledger.today(), step);
    if (/^\d{4}-/.test(date) && !date.startsWith('0000')) this.fields.date.setValue(date);
  }

  get amount() { return toMinor(this.fields.amount.value, this.wallet()?.currency ?? 'VND'); }

  formatAmount() {
    const amount = this.amount;
    if (amount && this.wallet()) this.fields.amount.setValue(money(amount, this.wallet()!.currency));
  }

  showCategories() {
    this.adding.set(false);
    this.categoryName.reset();
    this.categoryError.set('');
    this.categorySheet().open();
  }

  select(category: Category) {
    this.selected.set(category);
    this.categorySheet().close();
  }

  async createCategory() {
    this.categoryName.markAsTouched();
    if (this.categoryName.invalid || this.busy()) return;
    this.busy.set(true);
    try {
      const category = await firstValueFrom(this.api.createCategory({
        name: this.categoryName.value.trim(), type: this.direction(),
      }));
      this.created.update(items => [category, ...items]);
      this.select(category);
    } catch (error) {
      this.categoryError.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }

  async save() {
    this.submitted.set(true);
    const amountMinor = this.amount;
    const category = this.selected();
    if (this.form.invalid || !category || !amountMinor || this.busy()) return;
    const { walletId, note, date, excluded } = this.form.getRawValue();
    const body: TransactionRequest = {
      walletId, categoryId: category.id, amountMinor, localDate: date, note: note.trim() || null,
      occurredAt: this.original?.localDate === date ? this.original.occurredAt : instantFor(date, this.original?.occurredAt),
      includeInReports: !excluded,
    };
    this.busy.set(true);
    this.error.set('');
    try {
      await firstValueFrom(this.id ? this.api.updateTransaction(this.id, body) : this.api.createTransaction(body));
      sessionStorage.setItem('our-money.last-wallet', walletId);
      const { wallet, currency } = this.ledger.view();
      if (wallet && wallet.id !== walletId) this.ledger.select(walletId);
      else if (!wallet && this.wallet()!.currency !== currency) this.ledger.select(this.wallet()!.currency);
      await this.router.navigateByUrl('/transactions', { replaceUrl: true });
    } catch (error) {
      this.error.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }

  async remove() {
    if (!this.id || this.busy()) return;
    this.busy.set(true);
    try {
      await firstValueFrom(this.api.deleteTransaction(this.id));
      await this.router.navigateByUrl('/transactions', { replaceUrl: true });
    } catch (error) {
      this.error.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }
}
