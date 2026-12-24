import { DestroyRef, Injectable, inject, signal } from '@angular/core';

const themeKey = 'our-money.theme';
const modes = ['system', 'light', 'dark'] as const;

@Injectable({ providedIn: 'root' })
export class Theme {
  private readonly system = window.matchMedia?.('(prefers-color-scheme: dark)');
  readonly modes = modes;
  readonly preference = signal(modes.find(mode => mode === localStorage.getItem(themeKey)) ?? 'system');

  constructor() {
    const apply = () => this.apply();
    this.apply();
    this.system?.addEventListener('change', apply);
    inject(DestroyRef).onDestroy(() => this.system?.removeEventListener('change', apply));
  }

  select(mode: string) {
    const choice = modes.find(value => value === mode);
    if (!choice) return;
    this.preference.set(choice);
    localStorage.setItem(themeKey, choice);
    this.apply();
  }

  private apply() {
    const mode = this.preference();
    document.documentElement.dataset['theme'] = mode === 'system' ? (this.system?.matches ? 'dark' : 'light') : mode;
  }
}
