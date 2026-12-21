import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, signal } from '@angular/core';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { ApiClient } from '../../core/api/client';
import { SessionStore, errorMessage } from '../../core/auth/session';
import { en } from '../../shared/english';
import { Icon } from '../../shared/icon';

@Component({
  selector: 'app-auth',
  imports: [ReactiveFormsModule, RouterLink, Icon],
  templateUrl: './auth.html',
  styleUrl: './auth.css',
})
export class AuthPage {
  readonly t = en;
  readonly signup = !!inject(ActivatedRoute).snapshot.data['signup'];
  readonly session = inject(SessionStore);
  private readonly api = inject(ApiClient);
  private readonly router = inject(Router);
  readonly busy = signal(false);
  readonly reveal = signal(false);
  readonly error = signal('');
  readonly form = inject(NonNullableFormBuilder).group({
    email: ['', [Validators.required, Validators.email, Validators.maxLength(254)]],
    password: ['', [Validators.required, control => {
      const length = Array.from(control.value as string).length;
      return length > 128 || (this.signup && length < 6) ? { length: true } : null;
    }]],
  });

  async submit() {
    if (this.busy()) return;
    this.form.controls.email.setValue(this.form.controls.email.value.trim());
    this.form.markAllAsTouched();
    this.error.set('');
    if (this.form.invalid) return;
    this.busy.set(true);
    const credentials = this.form.getRawValue();
    try {
      const session = await firstValueFrom(this.signup ? this.api.signUp(credentials) : this.api.logIn(credentials));
      this.session.start(session, credentials.email);
      await this.router.navigateByUrl('/transactions', { replaceUrl: true });
    } catch (error) {
      const status = error instanceof HttpErrorResponse ? error.status : 0;
      this.error.set(status === 409 ? en.taken : status === 401 ? en.credentials : errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }
}
