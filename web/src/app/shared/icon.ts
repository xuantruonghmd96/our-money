import { Component, input } from '@angular/core';

const paths = {
  settings: 'M4 7h10M18 7h2M4 17h2M10 17h10M14 7a2 2 0 1 0 4 0a2 2 0 1 0-4 0M6 17a2 2 0 1 0 4 0a2 2 0 1 0-4 0',
  budget: 'M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M7.5 12a4.5 4.5 0 1 0 9 0a4.5 4.5 0 1 0-9 0',
  debt: 'M17 7H7M10 4L7 7l3 3M7 17h10M14 14l3 3-3 3',
  group: 'M16 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM8 12a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM2 20c0-3 3-5 6-5s6 2 6 5M14 15c4 0 7 1 7 5',
  folder: 'M4 7h6l2 2h8v10H4z',
  event: 'M5 8h14q2 0 2 2v8q0 2-2 2H5q-2 0-2-2v-8q0-2 2-2M9 8V5h6v3',
  moon: 'M21 12.5A9 9 0 1 1 11.5 3 7 7 0 0 0 21 12.5z',
  language: 'M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18',
  currency: 'M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M14.5 9.5h-3a1.5 1.5 0 0 0 0 3h1a1.5 1.5 0 0 1 0 3h-3M12 7.5v9',
  edit: 'M4 20h4L19 9l-4-4L4 16zM13 7l4 4',
  transfer: 'M4 8h14M14 4l4 4-4 4M20 16H6M10 12l-4 4 4 4',
  wallet: 'M3 7h16a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7ZM3 7l12-3v3M21 11h-5a2.5 2.5 0 0 0 0 5h5M16 13.5h.1',
  bank: 'M2 9h20L12 3 2 9ZM5 12v6m5-6v6m4-6v6m5-6v6M3 21h18',
  cash: 'M2 5h20v14H2zM8 12a4 4 0 1 0 8 0 4 4 0 1 0-8 0M5 12h.1M19 12h.1',
  list: 'M4 6h16M4 12h16M4 18h10', plus: 'M12 5v14M5 12h14',
  back: 'M20 12H4m7-7-7 7 7 7', left: 'M15 6l-6 6 6 6', right: 'M9 6l6 6-6 6', down: 'M6 9l6 6 6-6',
  close: 'M6 6l12 12M18 6 6 18', check: 'M4 12l5 5L20 6',
  jump: 'M6 5l8 7-8 7zM18 5v14',
  pie: 'M10 3a9 9 0 1 0 11 11H10V3ZM14 2v8h8a9 9 0 0 0-8-8Z',
  user: 'M8 8a4 4 0 1 0 8 0 4 4 0 1 0-8 0M4 21c0-4 4-6 8-6s8 2 8 6',
  mail: 'M4 5h16q2 0 2 2v10q0 2-2 2H4q-2 0-2-2V7q0-2 2-2ZM3 7l9 6 9-6',
  lock: 'M6 10h12q2 0 2 2v7q0 2-2 2H6q-2 0-2-2v-7q0-2 2-2Zm1 0V7a5 5 0 0 1 10 0v3m-5 5v2',
  eye: 'M2 12Q12-3 22 12 12 27 2 12ZM9 12a3 3 0 1 0 6 0 3 3 0 1 0-6 0',
  hidden: 'M3 3l18 18M9 5q7-1 13 7l-3 4M5 7l-3 5q6 9 14 6m-7-7a3 3 0 0 0 4 4',
  logout: 'M10 4H4v16h6M10 12h12M17 7l5 5-5 5',
  food: 'M5 3v7M11 3v7M8 3v18M5 10h6M18 3c-4 3-4 8-3 10h3m0-10v18',
  health: 'M12 20s-9-5-9-11a5 5 0 0 1 9-3 5 5 0 0 1 9 3c0 6-9 11-9 11Z',
  house: 'M2 11 12 3l10 8M5 9v12h5v-7h4v7h5V9',
  income: 'M12 20V4m-6 6 6-6 6 6', expense: 'M12 4v16m-6-6 6 6 6-6',
  sent: 'M5 19 19 5M7 5h12v12', received: 'M19 5 5 19M17 19H5V7',
  profit: 'M2 17l7-8 5 5 8-10m-7 0h7v7',
  bag: 'M5 8h14l2 13H3L5 8Zm4 1V6a3 3 0 1 1 6 0v3',
  merge: 'M5 4v3c0 4 7 3 7 8v5M19 4v3c0 4-7 3-7 8M8 16l4 4 4-4',
  tree: 'M5 4v13h5M5 7h5M10 4h10v6H10zM10 14h10v6H10z',
  reorder: 'M8 20V4m-4 4 4-4 4 4m4-4v16m-4-4 4 4 4-4',
  grip: 'M9 5h.01M15 5h.01M9 12h.01M15 12h.01M9 19h.01M15 19h.01',
  tag: 'M3 3h9l10 10-9 9L3 12ZM7 7h.1',
  car: 'M4 11l2-6h12l2 6M3 11h18v7H3zM5 19v2m14-2v2M7 14h.1M17 14h.1',
  bolt: 'M14 2 4 14h7l-1 8 10-13h-7z',
  calendar: 'M5 5h14q2 0 2 2v12q0 2-2 2H5q-2 0-2-2V7q0-2 2-2ZM3 10h18M8 3v4M16 3v4',
  note: 'M4 7h16M4 12h10M4 17h16', more: 'M12 5h.01M12 12h.01M12 19h.01',
  search: 'M4 11a7 7 0 1 0 14 0 7 7 0 1 0-14 0M16 16l5 5',
  trash: 'M3 6h18M9 6V3h6v3M6 6l1 15h10l1-15m-8 4v7m4-7v7',
};
export type IconName = keyof typeof paths;

@Component({
  selector: 'app-icon',
  host: { 'aria-hidden': 'true' },
  template: `<svg [attr.width]="size()" [attr.height]="size()" viewBox="0 0 24 24" fill="none"
    stroke="currentColor" [attr.stroke-width]="name() === 'more' || name() === 'grip' ? 3.4 : 1.8" stroke-linecap="round" stroke-linejoin="round">
    <path [attr.d]="paths[name()]" /></svg>`,
})
export class Icon {
  readonly name = input.required<IconName>();
  readonly size = input(22);
  readonly paths = paths;
}
