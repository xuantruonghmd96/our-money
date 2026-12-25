import type { Category, CategoryArrangementRequest } from '../../core/api/client';

const debtOrder = new Map([
  ['debt.lend', 0],
  ['debt.collect', 1],
  ['debt.borrow', 2],
  ['debt.repay', 3],
]);
export const categoryTypes = ['expense', 'income', 'debt'] as const;

export interface CategoryBranch {
  parent: Category;
  selectable: boolean;
  children: Category[];
}

export interface CategoryDrop {
  source: string;
  target: string;
  position: 'before' | 'after' | 'inside';
}

export function appliesTo(category: Category, walletId: string) {
  return category.walletIds === null || category.walletIds.includes(walletId);
}

export function categoryBranches(categories: Category[], type: Category['type'],
  eligible: (category: Category) => boolean = () => true): CategoryBranch[] {
  const rows = categories.filter(c => c.type === type);
  const children = new Map<string, Category[]>();
  for (const row of rows) {
    if (!row.parentId || !eligible(row)) continue;
    const group = children.get(row.parentId) ?? [];
    group.push(row);
    children.set(row.parentId, group);
  }

  const roots = rows.filter(c => !c.parentId);
  const system = roots.filter(c => c.systemKey);
  if (type === 'debt') {
    const rank = (category: Category) => debtOrder.get(category.systemKey ?? '') ?? debtOrder.size;
    system.sort((a, b) => rank(a) - rank(b));
  }
  const ordered = (a: Category, b: Category) =>
    (a.sortOrder ?? Number.MAX_SAFE_INTEGER) - (b.sortOrder ?? Number.MAX_SAFE_INTEGER);
  return [...roots.filter(c => !c.systemKey), ...system].sort(ordered)
    .map(parent => ({ parent, selectable: eligible(parent), children: (children.get(parent.id) ?? []).sort(ordered) }))
    .filter(branch => branch.selectable || branch.children.length > 0);
}

export function categoryTree(categories: Category[], type: Category['type']) {
  return categoryBranches(categories, type).map(({ parent, children }) => [parent, ...children]);
}

export function canDropCategory(rows: Category[], { source, target, position }: CategoryDrop) {
  if (source === target) return false;
  const item = rows.find(row => row.id === source);
  const anchor = rows.find(row => row.id === target);
  if (!item || !anchor || item.type !== anchor.type) return false;

  const destination = position === 'inside' ? anchor.id : anchor.parentId;
  if (position === 'inside' && anchor.parentId) return false;
  if (destination === item.parentId) return true;
  return !item.systemKey && item.type !== 'debt' && destination !== item.id && !rows.some(row => row.parentId === item.id);
}

export function moveCategory(rows: Category[], drop: CategoryDrop): Category[] {
  if (!canDropCategory(rows, drop)) return rows;
  const source = rows.find(row => row.id === drop.source)!;
  const target = rows.find(row => row.id === drop.target)!;
  const parentId = drop.position === 'inside' ? target.id : target.parentId;
  const ordered = categoryTree(rows, source.type).flat().filter(row => row.id !== source.id);
  const targetIndex = ordered.findIndex(row => row.id === target.id);
  let index = targetIndex;
  if (drop.position !== 'before') {
    index++;
    if (drop.position === 'inside' || !target.parentId) {
      while (ordered[index]?.parentId === target.id) index++;
    }
  }
  ordered.splice(index, 0, { ...source, parentId });
  return [...rows.filter(row => row.type !== source.type), ...ordered.map((row, sortOrder) => ({ ...row, sortOrder }))];
}

export function categoryArrangement(original: Category[], draft: Category[]): CategoryArrangementRequest {
  const orderedIds: string[] = [];
  const parents = new Map(original.map(row => [row.id, row.parentId]));
  const parentChanges = draft.filter(row => parents.get(row.id) !== row.parentId)
    .map(({ id, parentId }) => ({ categoryId: id, parentId }));

  for (const type of categoryTypes) {
    const before = categoryTree(original, type).flat();
    const after = categoryTree(draft, type).flat();
    if (after.some((row, i) => row.id !== before[i]?.id || row.parentId !== before[i]?.parentId))
      orderedIds.push(...after.map(row => row.id));
  }
  return { orderedIds, parentChanges };
}
