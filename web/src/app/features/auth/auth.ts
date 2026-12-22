import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { NonNullableFormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { ApiClient, AuthOptions, Session } from '../../core/api/client';
import { SessionStore, errorMessage } from '../../core/auth/session';
import { en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { GoogleButton } from './google-button';

const pages = {
  login: { title: en.welcome, intro: en.loginIntro, action: en.login },
  signup: { title: en.hello, intro: en.signupIntro, action: en.sendVerification },
  'forgot-password': { title: en.forgot, intro: en.resetIntro, action: en.sendReset },
  'reset-password': { title: en.reset, intro: en.choosePassword, action: en.reset },
  'verify-email': { title: en.setPassword, intro: '', action: en.finishSignup },
  'resend-verification': { title: en.verify, intro: en.resendIntro, action: en.resend },
};

@Component({
  selector: 'app-auth',
  imports: [ReactiveFormsModule, RouterLink, Icon, GoogleButton],
  templateUrl: './auth.html',
  styleUrl: './auth.css',
})
export class AuthPage {
  readonly t = en;
  private readonly route = inject(ActivatedRoute);
  readonly mode = this.route.routeConfig!.path as keyof typeof pages;
  readonly page = pages[this.mode];
  readonly login = this.mode === 'login';
  readonly signup = this.mode === 'signup';
  readonly credentials = this.login || this.signup;
  readonly needsEmail = this.mode !== 'verify-email' && this.mode !== 'reset-password';
  readonly needsPassword = this.login || !this.needsEmail;
  readonly verifiedEmail = signal('');
  readonly session = inject(SessionStore);
  private readonly api = inject(ApiClient);
  private readonly router = inject(Router);
  private fields = new URLSearchParams();
  readonly proof = signal<string | undefined>(undefined);
  readonly options = signal<AuthOptions | undefined>(undefined);
  readonly busy = signal(false);
  readonly reveal = signal(false);
  readonly error = signal('');
  readonly notice = signal<'pending' | 'unconfirmed' | 'sent' | 'resetSent' | 'changed' | 'googleProof' | null>(null);
  readonly offerResend = signal(false);
  readonly form = inject(NonNullableFormBuilder).group({
    email: ['', [Validators.required, Validators.email, Validators.maxLength(254)]],
    password: ['', [Validators.required, control => {
      const length = Array.from(control.value as string).length;
      return length > 128 || (!this.login && length < 6) ? { length: true } : null;
    }]],
  });

  constructor() {
    if (!this.needsEmail) this.form.controls.email.disable();
    if (!this.needsPassword) this.form.controls.password.disable();
    this.route.fragment.pipe(takeUntilDestroyed()).subscribe(fragment => {
      if (!fragment) {
        if (this.mode === 'verify-email') this.error.set(en.invalidLink);
        return;
      }
      // Angular decodes the fragment before URLSearchParams interprets plus signs as spaces.
      this.fields = new URLSearchParams(fragment.replaceAll('+', '%2B'));
      this.proof.set(this.fields.get('proof') ?? undefined);
      this.notice.set(null);
      this.error.set('');
      history.replaceState(history.state, '', location.pathname);
      if (this.mode === 'verify-email') void this.preview(this.fields);
    });
    if (this.credentials) {
      this.api.authOptions().subscribe({
        next: options => this.options.set(options),
        error: error => this.error.set(errorMessage(error)),
      });
    }
  }

  private async preview(fields: URLSearchParams) {
    this.verifiedEmail.set('');
    this.form.controls.password.reset();
    this.reveal.set(false);
    const token = fields.get('token');
    if (!token) {
      this.error.set(en.invalidLink);
      return;
    }
    try {
      const { email } = await firstValueFrom(this.api.previewVerification({ token }));
      if (this.fields === fields) this.verifiedEmail.set(email);
    } catch (error) {
      if (this.fields !== fields) return;
      const status = error instanceof HttpErrorResponse ? error.status : 0;
      this.error.set(status === 400 ? en.invalidLink : status === 403 ? en.registrationClosed : errorMessage(error));
    }
  }

  private async enter(session: Session) {
    this.session.start(session);
    await this.router.navigateByUrl('/transactions', { replaceUrl: true });
  }

  async submit(idToken?: string) {
    if (this.busy()) return;
    this.error.set('');
    this.offerResend.set(false);
    const { email, password } = this.form.getRawValue();
    this.form.controls.email.setValue(email.trim());
    if (!idToken) {
      this.form.markAllAsTouched();
      if (this.form.invalid) return;
    }
    this.busy.set(true);
    const credentials = this.form.getRawValue();
    const link = { userId: this.fields.get('userId') ?? '', token: this.fields.get('token') ?? '' };
    try {
      if (idToken) {
        await this.enter(await firstValueFrom(this.api.google({ idToken, emailProof: this.proof() })));
        return;
      }
      switch (this.mode) {
        case 'login':
          await this.enter(await firstValueFrom(this.api.logIn(credentials)));
          break;
        case 'signup':
          await firstValueFrom(this.api.signUp({ email: credentials.email }));
          this.notice.set('pending');
          break;
        case 'verify-email':
          await this.enter(await firstValueFrom(this.api.verifyEmail({ token: link.token, password })));
          break;
        case 'resend-verification':
          await firstValueFrom(this.api.resendVerification({ email: credentials.email }));
          this.notice.set('sent');
          break;
        case 'forgot-password':
          await firstValueFrom(this.api.forgotPassword({ email: credentials.email }));
          this.notice.set('resetSent');
          break;
        case 'reset-password':
          await firstValueFrom(this.api.resetPassword({ ...link, password }));
          this.notice.set('changed');
          break;
      }
    } catch (error) {
      const status = error instanceof HttpErrorResponse ? error.status : 0;
      if (status === 403 && this.login && !idToken) this.notice.set('unconfirmed');
      else if (status === 403) this.error.set(en.registrationClosed);
      else if (status === 428) this.notice.set('googleProof');
      else if (status === 409) {
        this.offerResend.set(!!idToken);
        this.error.set(idToken ? en.googleConflict : en.taken);
      }
      else if (status === 401) this.error.set(idToken ? en.googleFailed : en.credentials);
      else if (status === 400 && !this.needsEmail) {
        this.verifiedEmail.set('');
        this.error.set(en.invalidLink);
      }
      else this.error.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }
}
