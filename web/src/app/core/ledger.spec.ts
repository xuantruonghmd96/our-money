import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { ApplicationRef } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { Ledger } from './ledger';

describe('monthly ledger', () => {
  beforeEach(() => {
    sessionStorage.clear();
    TestBed.configureTestingModule({ providers: [Ledger, provideHttpClient(), provideHttpClientTesting()] });
  });

  afterEach(() => {
    TestBed.inject(HttpTestingController).verify();
    sessionStorage.clear();
  });

  it('keeps the wallet filter and cancels both stale requests when the selection changes', async () => {
    const ledger = TestBed.inject(Ledger);
    const http = TestBed.inject(HttpTestingController);
    const reads = (month: string) => ({
      entries: http.expectOne('/api/v1/transactions?month=' + month + '&walletId=cash'),
      report: http.expectOne('/api/v1/reports/monthly?month=' + month + '&walletId=cash&currency=VND'),
    });
    ledger.today.set('2026-01-31');
    ledger.select('cash');
    TestBed.tick();
    http.expectOne('/api/v1/wallets').flush('[{"id":"cash","currency":"VND","balanceMinor":900}]');
    http.expectOne('/api/v1/categories').flush('[]');
    const current = reads('2026-01');
    current.entries.flush('[]');
    current.report.flush('{"month":"2026-01"}');
    await TestBed.inject(ApplicationRef).whenStable();

    ledger.selectMonth('2025-12');
    TestBed.tick();
    const stale = reads('2025-12');
    expect(ledger.loadingMonth()).toBe(true);
    ledger.selectMonth('2025-11');
    TestBed.tick();
    expect(stale.entries.cancelled).toBe(true);
    expect(stale.report.cancelled).toBe(true);
    const latest = reads('2025-11');
    latest.entries.flush('[{"localDate":"2025-11-05"}]');
    expect(ledger.loadingMonth()).toBe(true);
    latest.report.flush('{"month":"2025-11"}');
    expect(ledger.loadingMonth()).toBe(false);
    expect(ledger.view().report?.month).toBe('2025-11');
    expect(ledger.view().transactions[0].localDate).toBe('2025-11-05');
    expect(ledger.view().balance).toBe(900n);
  });
});
