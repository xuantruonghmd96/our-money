import type { Transaction } from '../../core/api/client';
import { calendarDay } from '../../shared/dates';

export function debtHistory(entries: Transaction[], participantId: string | null, currency: string) {
  return entries.filter(entry => entry.type === 'debt' && entry.currency === currency &&
    (entry.participantName === null ? null : entry.participantId) === participantId);
}

export function shortDate(date: string) {
  return calendarDay(date).toLocaleDateString('en-GB', { day: 'numeric', month: 'short' });
}
