import { Component, computed, input } from '@angular/core';
import catalog from '../../../../shared/icons/catalog.json';

export const iconByKey = new Map(catalog.map(icon => [icon.key, icon]));

const wordmarks = new Set(['970421.png', '970444.png', '971032.png', 'shopeepay.png', 'vnpay.png']);

@Component({
  selector: 'app-catalog-icon',
  host: { 'aria-hidden': 'true' },
  template: `
    @let item = entry();
    <img class="avatar" [class.illustration]="item.color" [class.logo]="!item.color"
      [class.small]="small()" [class.badge]="badge()" [class.wordmark]="wordmarks.has(item.file)"
      [style.background-color]="item.color ? null : background()" [src]="'/icons/' + item.file" loading="lazy" alt="" />
  `,
  styles: `
    :host { display: inline-flex; flex: none; vertical-align: middle; }
    .logo { object-fit: contain; background: var(--logo-surface); outline: 1px solid var(--divider-strong); outline-offset: -1px; }
    .illustration { object-fit: contain; background: transparent; }
    .wordmark { padding: 5px; }
    .small.wordmark { padding: 4px; }
    .avatar.badge { width: 20px; height: 20px; padding: 1px; border: 1px solid var(--logo-surface); outline: none; }
  `,
})
export class CatalogIcon {
  readonly wordmarks = wordmarks;
  readonly icon = input.required<string | null>();
  readonly background = input<string>();
  readonly small = input(false);
  readonly badge = input(false);
  readonly entry = computed(() => iconByKey.get(this.icon() ?? '') ?? iconByKey.get('basic.wallet')!);
}
