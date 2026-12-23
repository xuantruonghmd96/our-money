import { MoneyEvent } from '../../core/api/client';
import { calendarDay } from '../../shared/dates';
import { en } from '../../shared/english';

const date = new Intl.DateTimeFormat('en-GB', { day: 'numeric', month: 'short', year: 'numeric' });

export function eventDates({ startDate, endDate }: Pick<MoneyEvent, 'startDate' | 'endDate'>) {
  if (startDate && endDate) return date.formatRange(calendarDay(startDate), calendarDay(endDate));
  if (startDate) return en.from + ' ' + date.format(calendarDay(startDate));
  if (endDate) return en.to + ' ' + date.format(calendarDay(endDate));
  return '';
}
