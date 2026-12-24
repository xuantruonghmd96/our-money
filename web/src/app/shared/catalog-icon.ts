import { Component, computed, input } from '@angular/core';
import catalog from '../../../../shared/icons/catalog.json';

export const iconByKey = new Map(catalog.map(icon => [icon.key, icon]));

const wordmarks = new Set(['970421.png', '970444.png', '971032.png', 'shopeepay.png', 'vnpay.png']);

@Component({
  selector: 'app-catalog-icon',
  host: { 'aria-hidden': 'true' },
  template: `
    @let item = entry();
    @let src = '/icons/' + item.file;
    @if (item.color; as color) {
      <span class="avatar illustration" [class.small]="small()" [class.badge]="badge()"
        [style.background-color]="background() ?? 'var(--avatar-' + color + ')'">
        <img [src]="src" loading="lazy" alt="" />
      </span>
    } @else {
      <img class="avatar logo" [class.small]="small()" [class.badge]="badge()" [class.wordmark]="wordmarks.has(item.file)"
        [style.background-color]="background()" [src]="src" loading="lazy" alt="" />
    }
  `,
  styles: `
    :host { display: inline-flex; flex: none; vertical-align: middle; }
    .logo { object-fit: contain; background: var(--logo-surface); outline: 1px solid var(--divider-strong); outline-offset: -1px; }
    .illustration, .wordmark { padding: 5px; }
    .small.illustration, .small.wordmark { padding: 4px; }
    .illustration { overflow: hidden; }
    .illustration img {
      display: block; width: 100%; height: 100%; object-fit: contain;
      filter: drop-shadow(0 .5px .7px var(--avatar-outline)) drop-shadow(0 -.5px .7px var(--avatar-outline));
    }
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
