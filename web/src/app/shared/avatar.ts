import { Component, computed, input } from '@angular/core';
import { CatalogIcon, iconByKey } from './catalog-icon';
import type { Category } from '../core/api/client';

// Custom categories use free illustrations until the category editor supplies a saved key.
const motifs: [RegExp, string][] = [
  [/coffee/i, 'expense.entertainment.coffee'],
  [/food|lunch|dinner|meal|grocer/i, 'expense.food_and_drink'],
  [/health|clinic|medic/i, 'expense.health'],
  [/rent|home|house/i, 'expense.bills_and_utilities.house_rental'],
  [/bill|power|utility/i, 'expense.bills_and_utilities.electricity'],
  [/car|transport|fuel|taxi/i, 'expense.transport'],
  [/shop|clothes/i, 'expense.shopping'],
];

export function appearance(category: Category) {
  const match = motifs.find(([pattern]) => pattern.test(category.name ?? ''));
  const icon = category.systemKey ?? category.icon ?? match?.[1] ?? (category.type === 'income' ? 'income.other' : 'expense.other');
  const colors = ['teal', 'orange', 'blue', 'purple', 'red', 'gray'];
  const index = Array.from(category.name ?? '').reduce((sum, char) => sum + char.charCodeAt(0), 0);
  const color = category.systemKey || category.icon || match ? iconByKey.get(icon)?.color : colors[index % colors.length];
  return { icon, color: 'var(--cat-' + (color ?? 'gray') + ')' };
}

@Component({
  selector: 'app-avatar',
  imports: [CatalogIcon],
  template: `<app-catalog-icon [icon]="style().icon" [small]="small()" />`,
})
export class Avatar {
  readonly category = input.required<Category>();
  readonly small = input(false);
  readonly style = computed(() => appearance(this.category()));
}
