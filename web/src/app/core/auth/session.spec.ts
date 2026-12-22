import { TestBed } from '@angular/core/testing';
import { Router } from '@angular/router';
import { SessionStore } from './session';

describe('tab session', () => {
  const navigateByUrl = vi.fn();

  beforeEach(() => {
    vi.useFakeTimers();
    sessionStorage.clear();
    navigateByUrl.mockClear();
    TestBed.configureTestingModule({ providers: [{ provide: Router, useValue: { navigateByUrl } }] });
  });
  afterEach(() => {
    vi.useRealTimers();
    sessionStorage.clear();
  });

  it('clears credentials and wallet state when the server-provided lifetime ends', () => {
    const store = TestBed.inject(SessionStore);
    store.start({ userId: 'user', tokenType: 'Bearer', accessToken: 'example', expiresIn: 900 }, 'a@example.com');
    sessionStorage.setItem('our-money.selection', 'VND');
    sessionStorage.setItem('our-money.month', '2025-12');
    sessionStorage.setItem('our-money.last-wallet', 'wallet');
    vi.advanceTimersByTime(899999);
    expect(store.token).toBe('example');
    vi.advanceTimersByTime(1);
    expect(store.expired()).toBe(true);
    expect(store.token).toBeUndefined();
    expect(sessionStorage.length).toBe(0);
    expect(navigateByUrl).toHaveBeenCalledWith('/login', { replaceUrl: true });
  });

  it('does not extend a stored ticket on reload', () => {
    sessionStorage.setItem('our-money.session', JSON.stringify({ token: 'example', until: Date.now() + 1000 }));
    const store = TestBed.inject(SessionStore);
    expect(store.token).toBe('example');
    vi.advanceTimersByTime(1000);
    expect(store.token).toBeUndefined();
  });
});
