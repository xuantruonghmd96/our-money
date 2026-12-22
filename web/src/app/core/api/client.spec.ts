import { provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { ApiClient } from './client';
import { SessionStore, bearer } from '../auth/session';

describe('OpenAPI client', () => {
  let api: ApiClient;
  let http: HttpTestingController;

  beforeEach(() => {
    sessionStorage.clear();
    localStorage.clear();
    TestBed.configureTestingModule({
      providers: [provideRouter([]), provideHttpClient(withInterceptors([bearer])), provideHttpClientTesting()],
    });
    api = TestBed.inject(ApiClient);
    http = TestBed.inject(HttpTestingController);
  });

  afterEach(() => {
    http.verify();
    sessionStorage.clear();
    localStorage.clear();
  });

  it('reads empty-wallet aggregates and large balances exactly', async () => {
    const results = firstValueFrom(api.listWallets({ asOf: '2026-12-21' }));
    http.expectOne('/api/v1/wallets?asOf=2026-12-21').flush('[{"balanceMinor":0.0,"projectedBalanceMinor":9223372036854775808}]');
    expect((await results)[0]).toEqual({ balanceMinor: 0n, projectedBalanceMinor: 9223372036854775808n });
  });

  it('rejects fractional minor units', async () => {
    const results = firstValueFrom(api.listWallets({}));
    http.expectOne('/api/v1/wallets').flush('[{"balanceMinor":3.1}]');
    await expect(results).rejects.toThrow();
  });

  it('sends a JSON integer and only attaches credentials to protected calls', async () => {
    const session = TestBed.inject(SessionStore);
    session.start({ accessToken: 'example', userId: '1', expiresIn: 900, tokenType: 'Bearer', email: 'a@example.com' });
    const saved = firstValueFrom(api.createTransaction({
      walletId: 'abc', categoryId: 'xyz', amountMinor: 9223372036854775807n,
      localDate: '2026-12-31', occurredAt: '2026-12-31T00:00:00Z',
    }));
    const write = http.expectOne('/api/v1/transactions');
    expect(write.request.headers.get('Authorization')).toBe('Bearer example');
    expect(write.request.body).toContain('"amountMinor":9223372036854775807');
    write.flush('{}');
    await saved;
    const signedIn = firstValueFrom(api.logIn({ email: 'a@example.com', password: 'example' }));
    const login = http.expectOne('/api/v1/auth/login');
    expect(login.request.headers.has('Authorization')).toBe(false);
    login.flush('{}');
    await signedIn;
  });
});
