import { Component, computed, input } from '@angular/core';
import catalog from '../../../../shared/icons/catalog.json';

export const iconByKey = new Map(catalog.map(icon => [icon.key, icon]));

const wordmarks = new Set(['970421.png', '970444.png', '971032.png', 'shopeepay.png', 'vnpay.png']);

@Component({
  selector: 'app-catalog-icon',
  host: { 'aria-hidden': 'true' },
  template: `
    @let item = entry();
    <img class="avatar" [class.small]="small()" [class.badge]="badge()" [class.illustration]="!!item.color"
      [class.wordmark]="wordmarks.has(item.file)" [src]="'/icons/' + item.file" loading="lazy" alt=""
      [style.background-color]="item.color ? 'var(--avatar-' + item.color + ')' : 'var(--logo-surface)'" />
  `,
  styles: `
    :host { display: inline-flex; flex: none; vertical-align: middle; }
    .avatar { object-fit: contain; }
    .avatar:not(.illustration) { outline: 1px solid var(--divider-strong); outline-offset: -1px; }
    .illustration, .wordmark { padding: 5px; }
    .small.illustration, .small.wordmark { padding: 4px; }
    .avatar.badge { width: 20px; height: 20px; padding: 1px; border: 1px solid var(--logo-surface); outline: none; }
  `,
})
export class CatalogIcon {
  readonly wordmarks = wordmarks;
  readonly icon = input.required<string | null>();
  readonly small = input(false);
  readonly badge = input(false);
  readonly entry = computed(() => iconByKey.get(this.icon() ?? '') ?? iconByKey.get('basic.wallet')!);
}
