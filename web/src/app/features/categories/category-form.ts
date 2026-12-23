import { Component, ElementRef, computed, inject, output, signal, viewChild } from '@angular/core';
import { FormControl, ReactiveFormsModule, Validators } from '@angular/forms';
import { firstValueFrom, Observable } from 'rxjs';
import { ApiClient, Category, CategoryImpact, CategoryType } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { Ledger } from '../../core/ledger';
import { appearance, Avatar } from '../../shared/avatar';
import { CatalogIcon } from '../../shared/catalog-icon';
import { categoryName, en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { Sheet } from '../../shared/sheet';
import { IconPicker } from '../wallets/icon-picker';
import { appliesTo, categoryTree } from './tree';

@Component({
  selector: 'app-category-form',
  imports: [Avatar, CatalogIcon, Icon, IconPicker, ReactiveFormsModule, Sheet],
  templateUrl: './category-form.html',
  styleUrls: ['../../shared/edit-dialog.css', './category-form.css'],
})
export class CategoryForm {
  private readonly api = inject(ApiClient);
  private readonly dialog = viewChild.required<ElementRef<HTMLDialogElement>>('dialog');
  readonly ledger = inject(Ledger);
  readonly changed = output<Category | null>();
  readonly t = en;
  readonly label = categoryName;
  readonly original = signal<Category | null>(null);
  readonly name = new FormControl('', { nonNullable: true, validators: [Validators.required, Validators.pattern(/\S/)] });
  readonly type = signal<Category['type']>('expense');
  readonly icon = signal<string | null>(null);
  readonly parent = signal<Category | null>(null);
  readonly all = signal(true);
  readonly hidden = signal(false);
  readonly selected = signal<string[]>([]);
  readonly impact = signal<CategoryImpact | null>(null);
  readonly target = signal<Category | null>(null);
  readonly busy = signal(false);
  readonly error = signal('');
  readonly opened = signal(false);
  readonly displayIcon = computed(() => {
    const original = this.original();
    return this.icon() ?? (original ? appearance(original).icon : this.type() + '.other');
  });
  readonly options = computed(() => categoryTree(this.ledger.view().categories, this.type())
    .flat().filter(c => c.id !== this.original()?.id));
  readonly roots = computed(() => this.options().filter(c => !c.parentId));
  readonly destinations = computed(() => this.options().filter(c =>
    this.impact()?.walletIds.every(id => appliesTo(c, id))));
  readonly affectedWallets = computed(() => {
    const { walletById } = this.ledger.view();
    const ids = this.target() ? this.impact()?.walletIds : this.original()?.walletIds;
    return ids?.map(id => walletById.get(id)?.name ?? en.deletedWallet).join(', ') ?? en.allWallets;
  });

  open(type: Category['type'], category: Category | null = null, walletId?: string) {
    if ((type === 'debt' && !category) || this.busy()) return;
    this.original.set(category);
    this.name.reset(category?.name ?? '');
    this.icon.set(category?.icon ?? null);
    this.type.set(type);
    this.parent.set(this.ledger.view().categoryById.get(category?.parentId ?? '') ?? null);
    this.all.set(!category?.walletIds);
    this.hidden.set(category?.hiddenFromCreation ?? false);
    this.selected.set(category?.walletIds ?? (walletId ? [walletId] : []));
    this.target.set(null);
    this.impact.set(null);
    this.error.set('');
    this.opened.set(true);
    this.dialog().nativeElement.showModal();
    if (category && type !== 'debt') void this.loadImpact(category);
  }

  async loadImpact(category: Category) {
    this.error.set('');
    try {
      const impact = await firstValueFrom(this.api.getCategoryImpact(category.id));
      if (this.original() === category) this.impact.set(impact);
    } catch (error) {
      if (this.original() === category) this.error.set(errorMessage(error));
    }
  }

  changeType(type: CategoryType) {
    if (this.type() !== type) this.parent.set(null);
    this.type.set(type);
  }

  toggle(id: string) {
    this.selected.update(ids => ids.includes(id) ? ids.filter(x => x !== id) : [...ids, id]);
  }

  save() {
    if (!this.all() && !this.selected().length) return this.error.set(en.chooseWallets);
    const category = this.original();
    const settings = { walletIds: this.all() ? null : this.selected(), hiddenFromCreation: this.hidden() };
    if (category?.systemKey) return this.write(this.api.updateCategory(category.id, settings));

    this.name.markAsTouched();
    const type = this.type();
    if (this.name.invalid || type === 'debt') return;
    const details = { ...settings, name: this.name.value.trim(), icon: this.icon(), parentId: this.parent()?.id ?? null };
    return this.write(category ? this.api.updateCategory(category.id, details)
      : this.api.createCategory({ ...details, type }));
  }

  confirm(category: Category) {
    const target = this.target();
    return this.write(target ? this.api.mergeCategory(category.id, { destinationId: target.id })
      : this.api.deleteCategory(category.id));
  }

  private async write(action: Observable<Category | void>) {
    if (this.busy()) return;
    this.busy.set(true);
    this.error.set('');
    try {
      const result = await firstValueFrom(action);
      this.dialog().nativeElement.close();
      this.changed.emit(result ?? null);
    } catch (error) {
      this.error.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }
}
