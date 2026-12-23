import { Component, computed, inject, input, output, signal, viewChild } from '@angular/core';
import { firstValueFrom } from 'rxjs';
import { ApiClient } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { CatalogIcon, iconByKey } from '../../shared/catalog-icon';
import { en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { Sheet } from '../../shared/sheet';

const packs = Object.entries(en.packs).map(([key, name]) => ({
  key, name, entries: [...iconByKey.values()].filter(item => item.pack === key),
}));

@Component({
  selector: 'app-icon-picker',
  imports: [Sheet, Icon, CatalogIcon],
  template: `
    <app-sheet [title]="t.chooseIcon">
      <div class="search">
        <input #search type="search" class="control" [placeholder]="t.searchIcons" [attr.aria-label]="t.searchIcons"
          [value]="query()" (input)="query.set(search.value)" />
      </div>
      @if (error()) {
        <div class="empty"><p role="alert">{{ error() }}</p><button class="link" (click)="load()">{{ t.retry }}</button></div>
      } @else if (available(); as keys) {
        @for (pack of results(); track pack.key) {
          @let locked = !keys.includes(pack.key);
          <details [open]="!!query() || pack.key === 'basic'">
            <summary>{{ pack.name }}
              @if (locked) { <span class="muted"><app-icon name="lock" [size]="16" /> {{ t.locked }}</span> }
            </summary>
            <div class="grid">
              @for (item of pack.entries; track item.key) {
                <button type="button" [attr.aria-label]="item.label" [disabled]="locked" [attr.aria-pressed]="selected() === item.key"
                  (click)="choose.emit(item.key); sheet().close()">
                  <app-catalog-icon [icon]="item.key" />{{ item.label }}
                </button>
              }
            </div>
          </details>
        } @empty { <p class="empty">{{ t.noIcons }}</p> }
      } @else { <p role="status" class="empty">{{ t.loading }}</p> }
    </app-sheet>
  `,
  styles: `
    .search { padding: 12px 16px; }
    summary { border-top: 1px solid var(--divider); padding: 16px 20px; cursor: pointer; font-weight: 500; }
    summary span { display: inline-flex; align-items: center; gap: 4px; margin-left: 6px; font-size: 13px; }
    .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(80px, 1fr)); gap: 4px; padding: 0 12px 12px; }
    .grid button { display: flex; flex-direction: column; align-items: center; gap: 6px; padding: 8px 4px;
      font-size: 13px; overflow-wrap: anywhere; border-radius: 12px; }
    button[aria-pressed=true]::after { content: "✓"; position: absolute; top: 2px; right: 6px; }
    button[aria-pressed=true] { position: relative; background: var(--selected); outline: 2px solid var(--accent); }
    button:disabled { opacity: 1; cursor: not-allowed; }
  `,
})
export class IconPicker {
  private readonly api = inject(ApiClient);
  readonly sheet = viewChild.required(Sheet);
  readonly selected = input<string | null>(null);
  readonly choose = output<string>();
  readonly t = en;
  readonly query = signal('');
  readonly error = signal('');
  readonly available = signal<string[] | null>(null);
  readonly results = computed(() => {
    const q = this.query().trim().toLowerCase();
    return packs.map(pack => ({
      ...pack, entries: pack.entries.filter(i => [i.key, i.label, pack.name].some(v => v.toLowerCase().includes(q))),
    })).filter(pack => pack.entries.length);
  });

  open() {
    this.query.set('');
    this.sheet().open();
    void this.load();
  }

  async load() {
    this.error.set('');
    this.available.set(null);
    try {
      this.available.set(await firstValueFrom(this.api.listIconPacks()));
    } catch (err) {
      this.error.set(errorMessage(err));
    }
  }
}
