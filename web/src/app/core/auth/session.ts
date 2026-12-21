import { HttpErrorResponse, HttpInterceptorFn } from '@angular/common/http';
import { DestroyRef, Injectable, inject, signal } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { tap } from 'rxjs';
import type { Session } from '../api/client';
import { en } from '../../shared/english';

const key = 'our-money.session';
interface Ticket { token: string; until: number; email: string }

@Injectable({ providedIn: 'root' })
export class SessionStore {
  private readonly router = inject(Router);
  private readonly ticket = signal<Ticket | null>(null);
  private timer?: ReturnType<typeof setTimeout>;
  readonly expired = signal(false);

  constructor() {
    inject(DestroyRef).onDestroy(() => clearTimeout(this.timer));
    const saved = sessionStorage.getItem(key);
    if (saved) {
      try {
        const ticket: Ticket = JSON.parse(saved);
        if (ticket.token && ticket.until > Date.now()) this.activate(ticket);
        else this.clear(true);
      } catch {
        this.clear(true);
      }
    }
  }

  get token() { return this.ticket()?.token; }
  get email() { return this.ticket()?.email; }

  start(session: Session, email: string) {
    this.expired.set(false);
    this.activate({ email, token: session.accessToken, until: Date.now() + session.expiresIn * 1000 });
  }

  signOut(expired = false) {
    this.clear(expired);
    void this.router.navigateByUrl('/login', { replaceUrl: true });
  }

  private activate(ticket: Ticket) {
    clearTimeout(this.timer);
    this.ticket.set(ticket);
    sessionStorage.setItem(key, JSON.stringify(ticket));
    this.timer = setTimeout(() => this.signOut(true), ticket.until - Date.now());
  }

  private clear(expired: boolean) {
    clearTimeout(this.timer);
    sessionStorage.removeItem(key);
    sessionStorage.removeItem('our-money.selection');
    sessionStorage.removeItem('our-money.month');
    sessionStorage.removeItem('our-money.last-wallet');
    this.ticket.set(null);
    this.expired.set(expired);
  }
}

export const signedIn: CanActivateFn = () =>
  !!inject(SessionStore).token || inject(Router).parseUrl('/login');
export const signedOut: CanActivateFn = () =>
  !inject(SessionStore).token || inject(Router).parseUrl('/transactions');

export const bearer: HttpInterceptorFn = (request, next) => {
  if (!request.url.startsWith('/api/v1/') || request.url.startsWith('/api/v1/auth/')) return next(request);
  const session = inject(SessionStore);
  const token = session.token;
  if (!token) return next(request);
  return next(request.clone({ setHeaders: { Authorization: 'Bearer ' + token } })).pipe(tap({
    error: (error: HttpErrorResponse) => {
      if (error.status === 401 && token === session.token) session.signOut(true);
    },
  }));
};

export function errorMessage(error: unknown): string {
  if (error instanceof HttpErrorResponse) {
    if (error.status === 0 || error.status === 502 || error.status === 504) return en.unavailable;
    if (error.status === 400) return en.invalid;
    if (error.status === 404) return en.missing;
  }
  return en.failed;
}
