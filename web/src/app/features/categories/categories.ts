import { Component, computed, inject, signal, viewChild } from '@angular/core';
import { RouterLink } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { ApiClient, Category } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { Ledger } from '../../core/ledger';
import { en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { CategoryForm } from './category-form';
import { CategoryTree } from './category-tree';
import { categoryArrangement, categoryBranches, CategoryDrop, categoryTypes, moveCategory } from './tree';

@Component({
  selector: 'app-categories',
  imports: [CategoryForm, CategoryTree, Icon, RouterLink],
  template: `
    <main class="page">
      <header class="top list-header">
        <a class="icon" routerLink="/account" [attr.aria-label]="t.back"><app-icon name="back" /></a>
        <h1>{{ t.categories }}</h1>
        @if (type() !== 'debt' && !draft()) {
          <button class="icon add" [attr.aria-label]="t.addCategory" (click)="editor.open(type())"><app-icon name="plus" [size]="24" /></button>
        }
      </header>
      <section class="card">
        <div role="group" class="segments" [attr.aria-label]="t.categoryType">
          @for (key of types; track key) {
            <button [attr.aria-pressed]="type() === key" [disabled]="saving()" (click)="selectType(key)">{{ t[key] }}</button>
          }
        </div>
      </section>
      <section class="card">
        @if (draft()) {
          <div class="order-controls">
            <strong>{{ t.reorderCategories }}</strong>
            <p>{{ t.categoryOrderHelp }}</p>
            @if (type() !== 'debt') { <p>{{ t.categoryParentHelp }}</p> }
            <div class="order-actions">
              <button type="button" class="link" [disabled]="saving()" (click)="stop()">{{ t.cancel }}</button>
              <button type="button" class="link done" [disabled]="saving()" (click)="save()">{{ saving() ? t.saving : t.categoryOrderDone }}</button>
            </div>
          </div>
        } @else {
          <button type="button" class="row link reorder" [disabled]="!branches().length" (click)="start()">
            <app-icon name="reorder" [size]="20" />{{ t.reorderCategories }}
          </button>
        }
        @if (error()) { <p class="error order-controls" role="alert">{{ error() }}</p> }
      </section>
      @if (branches().length) {
        <section class="card">
          <app-category-tree [branches]="branches()" [reordering]="draft() !== null" [disabled]="saving()"
            (choose)="editor.open($event.type, $event)" (move)="move($event)" />
        </section>
      }
    </main>
    <app-category-form #editor (changed)="refresh($event)" />
  `,
  styles: `
    .segments { margin-block: 8px; }
    .reorder { justify-content: flex-start; gap: 8px; min-height: 48px; }
    .order-controls { padding: 12px 16px 8px 20px; }
    .order-controls p { margin-top: 4px; color: var(--muted); font-size: 13px; }
    .order-actions { display: flex; justify-content: flex-end; gap: 8px; margin-top: 8px; }
    .order-actions button { min-height: 48px; padding-inline: 16px; }
    .done { border-radius: 12px; background: var(--selected); color: var(--on-selected); }
  `,
})
export class Categories {
  readonly ledger = inject(Ledger);
  private readonly api = inject(ApiClient);
  private readonly tree = viewChild(CategoryTree);
  readonly t = en;
  readonly types = categoryTypes;
  readonly type = signal<Category['type']>('expense');
  readonly draft = signal<Category[] | null>(null);
  readonly saving = signal(false);
  readonly error = signal('');
  readonly branches = computed(() => categoryBranches(this.draft() ?? this.ledger.view().categories, this.type()));
  private original: Category[] = [];

  selectType(type: Category['type']) {
    this.type.set(type);
    this.tree()?.reset();
  }

  start() {
    this.original = this.ledger.view().categories;
    this.draft.set(this.original);
  }

  stop() {
    this.draft.set(null);
    this.tree()?.reset();
    this.error.set('');
  }

  move(drop: CategoryDrop) {
    this.draft.update(rows => rows && moveCategory(rows, drop));
  }

  async save() {
    const draft = this.draft();
    if (!draft || this.saving()) return;
    const request = categoryArrangement(this.original, draft);
    if (!request.orderedIds.length) {
      this.stop();
      return;
    }
    this.saving.set(true);
    this.error.set('');
    try {
      await firstValueFrom(this.api.arrangeCategories(request));
      this.ledger.data.update(state => state && ({
        ...state, categories: draft, categoryById: new Map(draft.map(category => [category.id, category])),
      }));
      this.stop();
      this.ledger.refresh();
    } catch (error) {
      this.error.set(errorMessage(error));
    } finally {
      this.saving.set(false);
    }
  }

  refresh(category: Category | null) {
    if (category) this.selectType(category.type);
    this.ledger.refresh();
  }
}
