import { Component, ElementRef, inject, output, signal, viewChild } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { firstValueFrom } from 'rxjs';
import { ApiClient, Wallet } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { CatalogIcon } from '../../shared/catalog-icon';
import { localDate } from '../../shared/dates';
import { en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { money, walletMinor } from '../../shared/money';
import { Sheet } from '../../shared/sheet';
import { IconPicker } from './icon-picker';

@Component({
  selector: 'app-add-wallet',
  imports: [CatalogIcon, Icon, IconPicker, Sheet, ReactiveFormsModule],
  templateUrl: './add-wallet.html',
  styleUrls: ['../../shared/edit-dialog.css', './add-wallet.css'],
})
export class AddWallet {
  private readonly api = inject(ApiClient);
  private readonly dialog = viewChild.required<ElementRef<HTMLDialogElement>>('dialog');
  readonly changed = output<void>();
  readonly t = en;
  readonly currencies = Intl.supportedValuesOf('currency');
  readonly names = new Intl.DisplayNames('en', { type: 'currency' });
  readonly error = signal('');
  readonly busy = signal(false);
  readonly opened = signal(false);
  readonly original = signal<Wallet | null>(null);
  readonly credit = signal(false);
  readonly icon = signal<string | null>(null);
  readonly form = inject(NonNullableFormBuilder).group({
    name: ['', [Validators.required, Validators.pattern(/\S/)]], currency: 'VND',
    opening: '', limit: '', archived: false, excludeFromTotal: false,
  });
  readonly fields = this.form.controls;

  get displayIcon() { return this.icon() ?? (this.credit() ? 'basic.card' : 'basic.wallet'); }

  open(wallet: Wallet | null = null) {
    if (this.busy()) return;
    this.opened.set(true);
    this.original.set(wallet);
    this.credit.set(wallet?.type === 'credit');
    this.icon.set(wallet?.icon ?? null);
    this.error.set('');
    this.form.reset({
      name: wallet?.name ?? '', currency: wallet?.currency ?? 'VND', archived: wallet?.isArchived ?? false,
      excludeFromTotal: wallet?.excludeFromTotal ?? false,
      limit: wallet?.creditLimitMinor == null ? '' : money(wallet.creditLimitMinor, wallet.currency),
    });
    this.dialog().nativeElement.showModal();
  }

  setType(credit: boolean) {
    if (credit === this.credit()) return;
    this.credit.set(credit);
    this.fields.opening.reset();
    this.error.set('');
  }

  format(field: 'limit' | 'opening') {
    const control = this.fields[field];
    const value = walletMinor(control.value, this.fields.currency.value, field === 'opening' && !this.credit());
    if (value !== null) control.setValue(money(value, this.fields.currency.value));
  }

  async submit() {
    this.form.markAllAsTouched();
    if (this.form.invalid || this.busy()) return;
    const wallet = this.original();
    const { name, currency, opening, limit, archived, excludeFromTotal } = this.form.getRawValue();
    const creditLimitMinor = this.credit() && limit.trim() ? walletMinor(limit, currency) : null;
    if (this.credit() && limit.trim() && creditLimitMinor === null) return this.error.set(en.invalidLimit);
    const amount = opening.trim() ? walletMinor(opening, currency, !this.credit()) : 0n;
    if (amount === null) return this.error.set(this.credit() ? en.invalidOwed : en.invalidBalance);
    const details = { name, icon: this.icon(), creditLimitMinor, excludeFromTotal };
    await this.write(() => wallet
      ? firstValueFrom(this.api.updateWallet(wallet.id, { ...details, isArchived: archived }))
      : firstValueFrom(this.api.createWallet({
          ...details, currency, type: this.credit() ? 'credit' : 'regular',
          openingBalanceMinor: this.credit() ? -amount : amount, localDate: localDate(),
        })));
  }

  remove(wallet: Wallet) {
    return this.write(() => firstValueFrom(this.api.deleteWallet(wallet.id)));
  }

  private async write(action: () => Promise<unknown>) {
    if (this.busy()) return;
    this.busy.set(true);
    this.error.set('');
    try {
      await action();
      this.dialog().nativeElement.close();
      this.changed.emit();
    } catch (error) {
      this.error.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }
}
