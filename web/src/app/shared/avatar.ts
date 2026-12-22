import { Component, computed, input } from '@angular/core';
import type { Category } from '../core/api/client';
import { Icon, IconName } from './icon';

const motifs: [RegExp, IconName, string][] = [
  [/food|lunch|dinner|meal|coffee|grocer/i, 'food', 'orange'],
  [/health|clinic|medic/i, 'health', 'teal'],
  [/rent|home|house/i, 'house', 'red'],
  [/bill|power|utility/i, 'bolt', 'purple'],
  [/car|transport|fuel|taxi/i, 'car', 'blue'],
  [/shop|clothes/i, 'bag', 'purple'],
  [/sent_money/, 'sent', 'orange'], [/received_money/, 'received', 'teal'],
  [/profit/, 'profit', 'teal'], [/deposit/, 'income', 'blue'], [/withdraw/, 'expense', 'red'],
  [/other|lost/, 'more', 'gray'],
];

export function appearance(category: Category) {
  const label = category.systemKey ?? category.name ?? '';
  const match = motifs.find(([pattern]) => pattern.test(label));
  const colors = ['teal', 'orange', 'blue', 'purple', 'red', 'gray'];
  const index = Array.from(label).reduce((sum, char) => sum + char.charCodeAt(0), 0);
  return {
    icon: match?.[1] ?? (category.type === 'income' ? 'income' : 'tag'),
    color: 'var(--cat-' + (match?.[2] ?? colors[index % colors.length]) + ')',
  };
}

@Component({
  selector: 'app-avatar',
  imports: [Icon],
  template: `<span class="avatar" [class.small]="small()" [style.background]="style().color">
    <app-icon [name]="style().icon" [size]="small() ? 17 : 21" />
  </span>`,
})
export class Avatar {
  readonly category = input.required<Category>();
  readonly small = input(false);
  readonly style = computed(() => appearance(this.category()));
}
