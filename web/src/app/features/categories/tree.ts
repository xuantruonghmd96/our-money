import type { Category } from '../../core/api/client';

export function appliesTo(category: Category, walletId: string) {
  return category.walletIds === null || category.walletIds.includes(walletId);
}

// Order before filtering by wallet. A child can be available even when its parent isn't.
export function categoryTree(categories: Category[], type: Category['type']) {
  const rows = categories.filter(c => c.type === type);
  const children = new Map<string, Category[]>();
  for (const row of rows) {
    if (!row.parentId) continue;
    const group = children.get(row.parentId) ?? [];
    group.push(row);
    children.set(row.parentId, group);
  }
  const roots = rows.filter(c => !c.parentId);
  const flatten = (root: Category) => [root, ...children.get(root.id) ?? []];
  return [
    roots.filter(c => !c.systemKey).flatMap(flatten),
    roots.filter(c => c.systemKey).flatMap(flatten),
  ].filter(group => group.length);
}
