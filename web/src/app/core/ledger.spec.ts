import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { ApplicationRef } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { localMidnight } from '../shared/dates';
import { Ledger } from './ledger';

describe('period ledger', () => {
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
    const reads = (from: string, to?: string) => {
      const entries = http.expectOne(req => req.url === '/api/v1/transactions');
      const report = http.expectOne(req => req.url === '/api/v1/reports');
      for (const { request } of [entries, report]) {
        expect(request.params.get('from')).toBe(localMidnight(from));
        expect(request.params.get('to')).toBe(to ? localMidnight(to) : null);
        expect(request.params.get('walletId')).toBe('cash');
      }
      expect(report.request.params.get('currency')).toBe('VND');
      return { entries, report };
    };
    ledger.today.set('2026-01-15');
    ledger.select('cash');
    TestBed.tick();
    http.expectOne('/api/v1/wallets?asOf=2026-01-15').flush('[{"id":"cash","currency":"VND","balanceMinor":900,"projectedBalanceMinor":810}]');
    http.expectOne('/api/v1/categories?includeDebt=true').flush('[]');
    const current = reads('2026-01-01', '2026-01-16');
    current.entries.flush('[]');
    current.report.flush('{}');
    await TestBed.inject(ApplicationRef).whenStable();

    ledger.selectPeriod('2025-12');
    TestBed.tick();
    const stale = reads('2025-12-01', '2026-01-01');
    expect(ledger.loadingPeriod()).toBe(true);
    expect(ledger.view().range.period).toBe('2026-01');
    ledger.selectPeriod('future');
    TestBed.tick();
    expect(stale.entries.cancelled).toBe(true);
    expect(stale.report.cancelled).toBe(true);
    const latest = reads('2026-01-16');
    latest.entries.flush('[{"localDate":"2031-11-05"}]');
    expect(ledger.loadingPeriod()).toBe(true);
    latest.report.flush('{"netMinor":-90}');
    expect(ledger.loadingPeriod()).toBe(false);
    expect(ledger.view().range.period).toBe('future');
    expect(ledger.view().report?.netMinor).toBe(-90n);
    expect(ledger.view().transactions[0].localDate).toBe('2031-11-05');
    expect(ledger.balance()).toBe(810n);
    expect(ledger.view().totals.get('VND')).toBe(900n);
  });
});
