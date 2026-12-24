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

  it('keeps a foreign wallet balance separate from the base currency for Future', async () => {
    const ledger = TestBed.inject(Ledger);
    const http = TestBed.inject(HttpTestingController);
    ledger.today.set('2026-01-15');
    ledger.select('card');
    ledger.selectPeriod({ unit: 'day', anchor: 'future' });
    TestBed.tick();
    http.expectOne('/api/v1/wallets?asOf=2026-01-15')
      .flush('[{"id":"card","currency":"USD","balanceMinor":0,"projectedBalanceMinor":-123}]');
    http.expectOne('/api/v1/categories?includeDebt=true').flush('[]');
    http.expectOne('/api/v1/reports/settings').flush('{"baseCurrency":"VND","weekStartsOn":1}');
    const entries = http.expectOne(req => req.url === '/api/v1/transactions');
    expect(entries.request.params.get('walletId')).toBe('card');
    expect(entries.request.params.get('from')).toBe(localMidnight('2026-01-16'));
    entries.flush('[{"currency":"USD","includeInReports":true,"amountMinor":123}]');
    const report = http.expectOne(req => req.url === '/api/v1/reports');
    expect(report.request.params.get('period')).toBe('future');
    expect(report.request.params.get('asOf')).toBe('2026-01-15');
    expect(report.request.params.get('walletId')).toBe('card');
    report.flush('{"currency":"VND","omittedCurrencies":["USD"],"netMinor":0}');
    await TestBed.inject(ApplicationRef).whenStable();
    expect(ledger.view().report).toMatchObject({ currency: 'VND', omittedCurrencies: ['USD'], netMinor: 0n });
    expect(ledger.view().currency).toBe('USD');
    expect(ledger.balance()).toBe(-123n);
  });

  it('keeps the wallet filter and cancels both stale requests when the selection changes', async () => {
    const ledger = TestBed.inject(Ledger);
    const http = TestBed.inject(HttpTestingController);
    const reads = (from: string, to?: string) => {
      const entries = http.expectOne(req => req.url === '/api/v1/transactions');
      const report = http.expectOne(req => req.url === '/api/v1/reports');
      expect(entries.request.params.get('from')).toBe(localMidnight(from));
      expect(entries.request.params.get('to')).toBe(to ? localMidnight(to) : null);
      for (const { request } of [entries, report]) expect(request.params.get('walletId')).toBe('cash');
      expect(report.request.params.get('currency')).toBeNull();
      if (to) {
        expect(report.request.params.get('period')).toBe('month');
        expect(report.request.params.get('asOf')).toBe('2026-01-15');
        expect(report.request.params.get('anchor')).toBe(from === '2026-01-01' ? '2026-01-15' : from);
      } else {
        expect(report.request.params.get('period')).toBe('future');
        expect(report.request.params.get('asOf')).toBe('2026-01-15');
        expect(report.request.params.get('from')).toBeNull();
        expect(report.request.params.get('to')).toBeNull();
      }
      return { entries, report };
    };
    ledger.today.set('2026-01-15');
    ledger.select('cash');
    TestBed.tick();
    http.expectOne('/api/v1/wallets?asOf=2026-01-15').flush('[{"id":"cash","currency":"VND","balanceMinor":900,"projectedBalanceMinor":810}]');
    http.expectOne('/api/v1/categories?includeDebt=true').flush('[]');
    http.expectOne('/api/v1/reports/settings').flush('{"baseCurrency":"VND","weekStartsOn":1}');
    const current = reads('2026-01-01', '2026-01-16');
    current.entries.flush('[]');
    current.report.flush('{}');
    await TestBed.inject(ApplicationRef).whenStable();

    ledger.selectPeriod({ unit: 'month', anchor: '2025-12-01' });
    TestBed.tick();
    const stale = reads('2025-12-01', '2026-01-01');
    expect(ledger.loadingPeriod()).toBe(true);
    expect(ledger.view().range.from).toBe('2026-01-01');
    ledger.selectPeriod({ unit: 'month', anchor: 'future' });
    TestBed.tick();
    expect(stale.entries.cancelled).toBe(true);
    expect(stale.report.cancelled).toBe(true);
    const latest = reads('2026-01-16');
    latest.entries.flush('[{"localDate":"2031-11-05"}]');
    expect(ledger.loadingPeriod()).toBe(true);
    latest.report.flush('{"netMinor":-90}');
    expect(ledger.loadingPeriod()).toBe(false);
    expect(ledger.view().range.from).toBe('2026-01-16');
    expect(ledger.view().report?.netMinor).toBe(-90n);
    expect(ledger.view().transactions[0].localDate).toBe('2031-11-05');
    expect(ledger.balance()).toBe(810n);
    expect(ledger.view().totals.get('VND')).toBe(900n);
  });
});
