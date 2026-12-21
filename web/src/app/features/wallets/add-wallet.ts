import { Component, inject, output, signal, viewChild } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { firstValueFrom } from 'rxjs';
import { ApiClient, Wallet } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { en } from '../../shared/english';
import { Sheet } from '../../shared/sheet';

@Component({
  selector: 'app-add-wallet',
  imports: [Sheet, ReactiveFormsModule],
  template: `
    <app-sheet [title]="t.addWallet">
      <form class="stack" [formGroup]="form" (ngSubmit)="submit()">
        <label class="field">{{ t.walletName }}
          <input class="control" formControlName="name" [placeholder]="t.walletHint" required />
        </label>
        @if (form.controls.name.touched && form.controls.name.invalid) {
          <span role="alert" class="error">{{ t.nameRequired }}</span>
        }
        <label class="field">{{ t.currency }}
          <select formControlName="currency" class="control">
            @for (currency of currencies; track currency) {
              <option [value]="currency">{{ currency }} · {{ names.of(currency) }}</option>
            }
          </select>
          <span class="sub">{{ t.fixedCurrency }}</span>
        </label>
        @if (error()) { <p role="alert" class="error">{{ error() }}</p> }
        <button type="submit" class="primary" [disabled]="busy()">{{ busy() ? t.saving : t.save }}</button>
      </form>
    </app-sheet>
  `,
})
export class AddWallet {
  private readonly api = inject(ApiClient);
  private readonly sheet = viewChild.required(Sheet);
  readonly created = output<Wallet>();
  readonly t = en;
  readonly currencies = Intl.supportedValuesOf('currency');
  readonly names = new Intl.DisplayNames('en', { type: 'currency' });
  readonly error = signal('');
  readonly busy = signal(false);
  readonly form = inject(NonNullableFormBuilder).group({
    name: ['', [Validators.required, Validators.pattern(/\S/)]], currency: 'VND',
  });

  open() {
    this.error.set('');
    this.form.reset();
    this.sheet().open();
  }

  async submit() {
    this.form.markAllAsTouched();
    if (this.form.invalid || this.busy()) return;
    this.busy.set(true);
    this.error.set('');
    try {
      const wallet = await firstValueFrom(this.api.createWallet(this.form.getRawValue()));
      this.sheet().close();
      this.created.emit(wallet);
    } catch (error) {
      this.error.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }
}
