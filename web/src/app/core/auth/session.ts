import { HttpErrorResponse, HttpInterceptorFn } from '@angular/common/http';
import { DestroyRef, Injectable, inject, signal } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { catchError, firstValueFrom, from, switchMap, throwError } from 'rxjs';
import { ApiClient, Session } from '../api/client';
import { en } from '../../shared/english';

const accountKey = 'our-money.account';

@Injectable({ providedIn: 'root' })
export class SessionStore {
  private readonly router = inject(Router);
  private readonly api = inject(ApiClient);
  private readonly session = signal<Session | null>(null);
  private pending?: Promise<boolean>;
  readonly expired = signal(false);
  readonly logoutFailed = signal(false);

  constructor() {
    sessionStorage.removeItem('our-money.session');
    const changed = (event: StorageEvent) => {
      if (event.key === accountKey && this.token && event.newValue !== this.session()?.userId) this.end(false);
    };
    window.addEventListener('storage', changed);
    inject(DestroyRef).onDestroy(() => window.removeEventListener('storage', changed));
  }

  get userId() { return this.session()?.userId; }
  get token() { return this.session()?.accessToken; }
  get email() { return this.session()?.email; }

  start(session: Session) {
    this.expired.set(false);
    this.logoutFailed.set(false);
    localStorage.setItem(accountKey, session.userId);
    this.session.set(session);
  }

  restore() {
    return this.token ? true : this.renew();
  }

  renew(): Promise<boolean> {
    const account = localStorage.getItem(accountKey);
    if (!account || (this.userId && this.userId !== account)) return Promise.resolve(false);
    if (this.pending) return this.pending;
    const refresh = async () => {
      if (localStorage.getItem(accountKey) !== account) return false;
      try {
        const session = await firstValueFrom(this.api.refresh());
        // Never replay an in-flight write as another account.
        if (session.userId !== account || localStorage.getItem(accountKey) !== account) return false;
        this.start(session);
        return true;
      } catch (error) {
        if (error instanceof HttpErrorResponse && error.status === 401) {
          if (localStorage.getItem(accountKey) === account) localStorage.removeItem(accountKey);
          this.expired.set(true);
          return false;
        }
        throw error;
      }
    };
    // The cookie is shared between tabs and each rotation is single-use.
    this.pending = (navigator.locks?.request('our-money.refresh', refresh) ?? refresh())
      .finally(() => { this.pending = undefined; });
    return this.pending;
  }

  async signOut(expired = false) {
    localStorage.removeItem(accountKey);
    this.logoutFailed.set(false);
    this.end(expired);
    try {
      await this.pending?.catch(() => false);
      await firstValueFrom(this.api.logout());
    } catch {
      if (!this.token && !expired) this.logoutFailed.set(true);
    }
  }

  private end(expired: boolean) {
    sessionStorage.removeItem('our-money.selection');
    sessionStorage.removeItem('our-money.month');
    sessionStorage.removeItem('our-money.last-wallet');
    this.session.set(null);
    this.expired.set(expired);
    void this.router.navigateByUrl('/login', { replaceUrl: true });
  }
}

const guard = (protectedRoute: boolean): CanActivateFn => async () => {
  const store = inject(SessionStore);
  const router = inject(Router);
  let active = false;
  try {
    active = await store.restore();
  } catch {
    // Keep the account marker so a later reload can retry.
  }
  return active === protectedRoute || router.parseUrl(active ? '/transactions' : '/login');
};
export const signedIn = guard(true);
export const signedOut = guard(false);

export const bearer: HttpInterceptorFn = (request, next) => {
  if (!request.url.startsWith('/api/v1/') || request.url.startsWith('/api/v1/auth/')) return next(request);
  const session = inject(SessionStore);
  const token = session.token;
  const account = session.userId;
  if (!token) return next(request);
  const send = (value: string) => next(request.clone({ setHeaders: { Authorization: 'Bearer ' + value } }));
  return send(token).pipe(catchError((error: HttpErrorResponse) => {
    if (error.status !== 401 || session.userId !== account) return throwError(() => error);
    const renewed = token === session.token ? session.renew() : Promise.resolve(true);
    return from(renewed).pipe(
      switchMap(ok => ok && session.userId === account && session.token ? send(session.token) : throwError(() => error)),
      catchError((retry: HttpErrorResponse) => {
        if (retry.status === 401 && session.userId === account) void session.signOut(true);
        return throwError(() => retry);
      }),
    );
  }));
};

export function errorMessage(error: unknown): string {
  if (error instanceof HttpErrorResponse) {
    if ([0, 502, 503, 504].includes(error.status)) return en.unavailable;
    if (error.status === 429) return en.tooMany;
    if (error.status === 400) return en.invalid;
    if (error.status === 404) return en.missing;
  }
  return en.failed;
}
