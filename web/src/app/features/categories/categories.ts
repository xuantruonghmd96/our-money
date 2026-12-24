import { Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { Category } from '../../core/api/client';
import { Ledger } from '../../core/ledger';
import { Avatar } from '../../shared/avatar';
import { categoryName, en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { CategoryForm } from './category-form';
import { categoryTree } from './tree';

@Component({
  selector: 'app-categories',
  imports: [Avatar, CategoryForm, Icon, RouterLink],
  template: `
    <main class="page">
      <header class="top list-header">
        <a class="icon" routerLink="/account" [attr.aria-label]="t.back"><app-icon name="back" /></a>
        <h1>{{ t.categories }}</h1>
        @if (type() !== 'debt') {
          <button class="icon add" [attr.aria-label]="t.addCategory" (click)="editor.open(type())"><app-icon name="plus" [size]="24" /></button>
        }
      </header>
      <section class="card">
        <div role="group" class="segments" [attr.aria-label]="t.categoryType">
          @for (key of types; track key) {
            <button [attr.aria-pressed]="type() === key" (click)="type.set(key)">{{ t[key] }}</button>
          }
        </div>
      </section>
      @for (group of groups(); track $index) {
        <section class="card">
          @for (c of group; track c.id) {
            <button class="row label" [class.child]="c.parentId" (click)="editor.open(c.type, c)">
              <app-avatar [category]="c" [small]="!!c.parentId" /><span class="grow">{{ name(c) }}</span>
              @if (c.hiddenFromCreation) {
                <span class="sr">{{ t.hiddenCategory }}</span><app-icon name="hidden" class="muted" [size]="18" />
              }
              @if (c.systemKey) {
                <span class="sr">{{ t.systemCategory }}</span><app-icon name="right" class="muted" [size]="18" />
              }
            </button>
          }
        </section>
      }
    </main>
    <app-category-form #editor (changed)="refresh($event)" />
  `,
  styles: `
    .segments { margin-block: 8px; }
    .row.child { padding-left: 44px; }
  `,
})
export class Categories {
  readonly ledger = inject(Ledger);
  readonly t = en;
  readonly name = categoryName;
  readonly types = ['expense', 'income', 'debt'] as const;
  readonly type = signal<Category['type']>('expense');
  readonly groups = computed(() => categoryTree(this.ledger.view().categories, this.type()));

  refresh(category: Category | null) {
    if (category) this.type.set(category.type);
    this.ledger.refresh();
  }
}
