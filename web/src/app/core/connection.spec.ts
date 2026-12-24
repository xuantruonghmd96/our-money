import { provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { ApiClient } from './api/client';
import { Connection, trackConnection } from './connection';

describe('connection status', () => {
  afterEach(() => vi.useRealTimers());

  it('clears a slow request notice on completion or cancellation, including overlapping reads', () => {
    vi.useFakeTimers();
    TestBed.configureTestingModule({
      providers: [provideHttpClient(withInterceptors([trackConnection])), provideHttpClientTesting()],
    });
    const http = TestBed.inject(HttpTestingController);
    const api = TestBed.inject(ApiClient);
    const connection = TestBed.inject(Connection);
    const first = api.getDebtBalances().subscribe();
    api.getReportSettings().subscribe();
    vi.advanceTimersByTime(2999);
    expect(connection.slowRequests()).toBe(0);
    vi.advanceTimersByTime(1);
    expect(connection.slowRequests()).toBe(2);
    first.unsubscribe();
    expect(http.expectOne('/api/v1/reports/debts').cancelled).toBe(true);
    expect(connection.slowRequests()).toBe(1);
    http.expectOne('/api/v1/reports/settings').flush('{}');
    expect(connection.slowRequests()).toBe(0);
    http.verify();
  });
});
