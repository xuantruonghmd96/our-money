import type { Category } from '../../core/api/client';
import { appearance } from '../../shared/avatar';
import { appliesTo, categoryTree } from './tree';

describe('categories', () => {
  const root: Category = {
    hiddenFromCreation: false, id: 'root', type: 'expense', name: 'Food', systemKey: null, parentId: null, walletIds: ['bank'], icon: 'basic.wallet',
  };
  const child = { ...root, id: 'child', parentId: root.id, walletIds: null };
  const system = { ...root, id: 'system', name: null, systemKey: 'expense.other', icon: null, walletIds: null };
  const rows = [system, child, { ...root, id: 'income', type: 'income' as const }, root];

  it('places children directly after their root even for a shared parent', () => {
    const extra = { ...child, id: 'extra', parentId: system.id };
    expect(categoryTree([...rows, extra], 'expense')).toEqual([[root, child], [system, extra]]);
  });

  it('keeps independently assigned children visible in the transaction picker', () => {
    const options = categoryTree(rows, 'expense').flat().filter(c => appliesTo(c, 'cash'));
    expect(options).toEqual([child, system]);
  });

  it('lists debt categories in the order Lend, Collect, Borrow, Repay', () => {
    const debt = ['borrow', 'collect', 'lend', 'repay'].map((key): Category => ({
      ...system, id: key, type: 'debt', systemKey: `debt.${key}`,
    }));

    expect(categoryTree([...rows, ...debt], 'debt').flat().map(c => c.id))
      .toEqual(['lend', 'collect', 'borrow', 'repay']);
  });

  it('uses a saved icon ahead of a name-based illustration', () => {
    expect(appearance(root).icon).toBe('basic.wallet');
    expect(appearance(system).icon).toBe('expense.other');
  });
});
