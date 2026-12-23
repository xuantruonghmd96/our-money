import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { of } from 'rxjs';
import { ApiClient } from '../../core/api/client';
import { Ledger } from '../../core/ledger';
import { eventDates } from './event-dates';
import { Events } from './events';

describe('Events', () => {
  it('allows optional and same-day dates and rejects blank names or reversed dates', () => {
    TestBed.configureTestingModule({ providers: [
      provideRouter([]), { provide: ApiClient, useValue: { listEvents: () => of([]) } },
      { provide: Ledger, useValue: {} },
    ] });
    const { form } = TestBed.createComponent(Events).componentInstance;
    form.patchValue({ name: ' ' });
    expect(form.invalid).toBe(true);
    form.patchValue({ name: 'Trip' });
    expect(form.valid).toBe(true);
    form.patchValue({ startDate: '2026-11-05' });
    expect(form.valid).toBe(true);
    form.patchValue({ endDate: '2026-11-04' });
    expect(form.hasError('range')).toBe(true);
    form.patchValue({ endDate: '2026-11-05' });
    expect(form.valid).toBe(true);
  });

  it('renders local dates without shifting days or repeating a one-day range', () => {
    expect(eventDates({ startDate: null, endDate: null })).toBe('');
    expect(eventDates({ startDate: '2026-11-05', endDate: '2026-11-05' })).toBe('5 Nov 2026');
    expect(eventDates({ startDate: null, endDate: '2026-11-05' })).toBe('To 5 Nov 2026');
  });
});
