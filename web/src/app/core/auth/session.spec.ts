import { provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { Router } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { ApiClient, Session } from '../api/client';
import { bearer, SessionStore } from './session';

describe('browser session', () => {
  const navigateByUrl = vi.fn();
  const ticket: Session = { userId: 'user', email: 'a@example.com', tokenType: 'Bearer', accessToken: 'old', expiresIn: 900 };
  const unauthorized = { status: 401, statusText: 'Unauthorized' };
  let http: HttpTestingController;
  let api: ApiClient;
  let store: SessionStore;

  beforeEach(() => {
    navigateByUrl.mockClear();
    TestBed.configureTestingModule({ providers: [
      { provide: Router, useValue: { navigateByUrl } },
      provideHttpClient(withInterceptors([bearer])), provideHttpClientTesting(),
    ] });
    http = TestBed.inject(HttpTestingController);
    api = TestBed.inject(ApiClient);
    store = TestBed.inject(SessionStore);
  });

  afterEach(() => {
    http.verify();
    sessionStorage.clear();
    localStorage.clear();
  });

  it('restores from the HttpOnly cookie without storing credentials in browser storage', async () => {
    localStorage.setItem('our-money.account', ticket.userId);
    const restore = store.restore();
    http.expectOne('/api/v1/auth/refresh').flush(JSON.stringify(ticket));
    expect(await restore).toBe(true);
    expect(store.token).toBe('old');
    expect(sessionStorage.length).toBe(0);
    expect(localStorage.length).toBe(1);
    expect(localStorage.getItem('our-money.account')).toBe(ticket.userId);
  });

  it('shares one refresh for concurrent 401s and retries each request once', async () => {
    store.start(ticket);
    const reads = Promise.all([firstValueFrom(api.listWallets({})), firstValueFrom(api.listCategories({}))]);
    http.expectOne('/api/v1/wallets').flush('', unauthorized);
    http.expectOne('/api/v1/categories').flush('', unauthorized);
    http.expectOne('/api/v1/auth/refresh').flush(JSON.stringify({ ...ticket, accessToken: 'new' }));
    await new Promise(resolve => setTimeout(resolve));
    for (const path of ['wallets', 'categories']) {
      const retry = http.expectOne('/api/v1/' + path);
      expect(retry.request.headers.get('Authorization')).toBe('Bearer new');
      retry.flush('[]');
    }
    expect(await reads).toEqual([[], []]);
  });

  it('never retries an old request using a different signed-in account', async () => {
    store.start(ticket);
    const action = firstValueFrom(api.deleteWallet('wallet'));
    const write = http.expectOne('/api/v1/wallets/wallet');
    store.start({ ...ticket, userId: 'second', accessToken: 'second-token' });
    write.flush('', unauthorized);
    await expect(action).rejects.toMatchObject({ status: 401 });
    http.expectNone('/api/v1/wallets/wallet');
    expect(store.token).toBe('second-token');
  });

  it('clears local access and warns when server logout cannot be confirmed', async () => {
    store.start(ticket);
    const logout = store.signOut();
    await Promise.resolve();
    http.expectOne('/api/v1/auth/logout').error(new ProgressEvent('error'));
    await logout;
    expect(store.token).toBeUndefined();
    expect(localStorage.length).toBe(0);
    expect(store.logoutFailed()).toBe(true);
  });

  it('clears the wallet state when renewal is rejected', async () => {
    store.start(ticket);
    sessionStorage.setItem('our-money.selection', 'VND');
    sessionStorage.setItem('our-money.month', '2025-12');
    sessionStorage.setItem('our-money.last-wallet', 'wallet');
    const read = firstValueFrom(api.listWallets({}));
    http.expectOne('/api/v1/wallets').flush('', unauthorized);
    http.expectOne('/api/v1/auth/refresh').flush('', unauthorized);
    await expect(read).rejects.toMatchObject({ status: 401 });
    http.expectOne('/api/v1/auth/logout').flush(null);
    expect(store.expired()).toBe(true);
    expect(store.token).toBeUndefined();
    expect(sessionStorage.length).toBe(0);
    expect(localStorage.length).toBe(0);
    expect(navigateByUrl).toHaveBeenCalledWith('/login', { replaceUrl: true });
  });
});
