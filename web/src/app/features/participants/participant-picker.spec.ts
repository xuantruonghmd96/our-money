import { TestBed } from '@angular/core/testing';
import { of } from 'rxjs';
import { vi } from 'vitest';
import { ApiClient } from '../../core/api/client';
import { ParticipantPicker } from './participant-picker';

describe('Participant picker', () => {
  const people = [{ id: '03', name: 'Minh' }, { id: '02', name: 'Lan' }, { id: '01', name: 'Mi Linh' }];
  const created = { id: '04', name: 'Hoa', avatar: null };
  const createParticipant = vi.fn(() => of(created));

  function setup() {
    createParticipant.mockClear();
    TestBed.configureTestingModule({ providers: [
      { provide: ApiClient, useValue: { createParticipant, listTransactionParticipants: () => of(people) } },
    ] });
    const fixture = TestBed.createComponent(ParticipantPicker);
    fixture.detectChanges();
    const dialog = fixture.nativeElement.querySelector('dialog');
    dialog.close = vi.fn();
    const picker = fixture.componentInstance;
    const selected = vi.fn();
    picker.choose.subscribe(selected);
    return { picker, selected };
  }

  it('filters without reordering, trims input and selects an exact match without creating another', async () => {
    const { picker, selected } = setup();
    await picker.load();
    picker.query.set(' MI ');
    expect(picker.matches()).toEqual([people[0], people[2]]);
    expect(picker.canAdd()).toBe(true);
    picker.query.set(' minh ');
    expect(picker.canAdd()).toBe(false);
    await picker.add();
    expect(selected).toHaveBeenCalledWith(people[0]);
    expect(createParticipant).not.toHaveBeenCalled();
  });

  it('creates and selects a new name only once', async () => {
    const { picker, selected } = setup();
    picker.query.set('  Hoa ');
    await Promise.all([picker.add(), picker.add()]);
    expect(createParticipant).toHaveBeenCalledExactlyOnceWith({ name: 'Hoa' });
    expect(selected).toHaveBeenCalledWith(created);
  });

  it('leaves the draft unchanged on cancellation or denied contact access', async () => {
    const { picker, selected } = setup();
    const select = vi.fn().mockResolvedValueOnce([]).mockRejectedValueOnce(new DOMException('', 'NotAllowedError'));
    Object.defineProperty(picker, 'contacts', { value: { select } });
    picker.query.set('Draft');
    await picker.add(true);
    expect(picker.error()).toBe('');
    await picker.add(true);
    expect(picker.error()).toBeTruthy();
    expect(picker.query()).toBe('Draft');
    expect(createParticipant).not.toHaveBeenCalled();
    expect(selected).not.toHaveBeenCalled();
  });
});
