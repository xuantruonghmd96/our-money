import { DOCUMENT, NgTemplateOutlet } from '@angular/common';
import { afterNextRender, Component, computed, DestroyRef, ElementRef, inject, Injector, input, output, signal } from '@angular/core';
import type { Category } from '../../core/api/client';
import { Avatar } from '../../shared/avatar';
import { categoryName, en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { canDropCategory, CategoryBranch, CategoryDrop } from './tree';

@Component({
  selector: 'app-category-tree',
  imports: [Avatar, Icon, NgTemplateOutlet],
  templateUrl: './category-tree.html',
  styleUrl: './category-tree.css',
})
export class CategoryTree {
  readonly branches = input.required<CategoryBranch[]>();
  readonly picker = input(false);
  readonly selectedId = input<string>();
  readonly reordering = input(false);
  readonly disabled = input(false);
  readonly choose = output<Category>();
  readonly move = output<CategoryDrop>();
  readonly t = en;
  readonly name = categoryName;
  readonly previewLimit = 3;
  readonly open = signal(new Set<string>());
  readonly picked = signal<string | null>(null);
  private readonly hovered = signal<CategoryDrop | null>(null);
  private readonly document = inject(DOCUMENT);
  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef).nativeElement;
  private readonly injector = inject(Injector);
  private readonly rows = computed(() => this.branches().flatMap(branch => [branch.parent, ...branch.children]));
  private pointer?: { id: number; source: string; x: number; y: number; active: boolean };
  private scrollFrame = 0;
  private suppressClick = false;

  constructor() {
    inject(DestroyRef).onDestroy(() => this.cancelPointer());
  }

  toggle(id: string, event: Event) {
    const open = new Set(this.open());
    const expanded = !open.delete(id);
    if (expanded) open.add(id);
    this.open.set(open);
    if (expanded) {
      const list = (event.currentTarget as HTMLElement).closest('.children');
      afterNextRender(() => list?.querySelector<HTMLButtonElement>(`li:nth-child(${this.previewLimit + 1}) button`)?.focus(),
        { injector: this.injector });
    }
  }

  reset() {
    this.open.set(new Set());
    this.clearSelection();
  }

  clearSelection() {
    this.picked.set(null);
    this.cancelPointer();
  }

  moving(id: string) { return this.picked() === id || (this.hovered()?.source === id); }
  dropPosition(id: string) { return this.hovered()?.target === id ? this.hovered()?.position : undefined; }

  startPointer(event: PointerEvent, source: string) {
    if (!event.isPrimary || event.button !== 0 || this.disabled()) return;
    this.suppressClick = false;
    this.pointer = { id: event.pointerId, source, x: event.clientX, y: event.clientY, active: false };
    (event.currentTarget as HTMLElement).setPointerCapture(event.pointerId);
  }

  trackPointer(event: PointerEvent) {
    const pointer = this.pointer;
    if (!pointer || pointer.id !== event.pointerId) return;
    if (!pointer.active && Math.hypot(event.clientX - pointer.x, event.clientY - pointer.y) < 6) return;
    pointer.active = true;
    pointer.x = event.clientX;
    pointer.y = event.clientY;
    this.picked.set(null);
    this.hovered.set(this.dropAt(pointer.source, pointer.x, pointer.y));
    if (!this.scrollFrame) this.scrollFrame = requestAnimationFrame(this.scrollWhileDragging);
  }

  releasePointer(event: PointerEvent) {
    const pointer = this.pointer;
    if (!pointer || pointer.id !== event.pointerId) return;
    const drop = pointer.active && this.dropAt(pointer.source, event.clientX, event.clientY);
    this.suppressClick = pointer.active;
    this.cancelPointer();
    if (drop) this.commit(drop);
  }

  cancelPointer() {
    this.pointer = undefined;
    this.hovered.set(null);
    cancelAnimationFrame(this.scrollFrame);
    this.scrollFrame = 0;
  }

  chooseHandle(target: string) {
    if (this.suppressClick) {
      this.suppressClick = false;
      return;
    }
    const source = this.picked();
    if (!source || source === target) {
      this.picked.set(source ? null : target);
      return;
    }
    const rows = this.rows();
    const inside = { source, target, position: 'inside' as const };
    const anchor = rows.find(row => row.id === target);
    if (anchor && !anchor.parentId && rows.find(row => row.id === source)?.parentId !== null && canDropCategory(rows, inside)) {
      this.commit(inside);
      return;
    }
    const position = rows.findIndex(row => row.id === source) < rows.findIndex(row => row.id === target) ? 'after' : 'before';
    const drop: CategoryDrop = { source, target, position };
    if (canDropCategory(rows, drop)) this.commit(drop);
  }

  chooseInsertion(event: MouseEvent) {
    const source = this.picked();
    if (!source || (event.target as Element).closest('.handle')) return;
    const drop = this.dropAt(source, event.clientX, event.clientY);
    if (drop) this.commit(drop);
  }

  onHandleKey(event: KeyboardEvent, source: string) {
    const rows = this.rows();
    const item = rows.find(row => row.id === source);
    if (!item) return;
    const siblings = rows.filter(row => row.parentId === item.parentId);
    const index = siblings.indexOf(item);
    const down = event.key === 'ArrowDown';
    let drop: CategoryDrop | undefined;
    if (down || event.key === 'ArrowUp') {
      const target = siblings[index + (down ? 1 : -1)];
      if (target) drop = { source, target: target.id, position: down ? 'after' : 'before' };
    } else if (event.key === 'ArrowLeft' && item.parentId) {
      drop = { source, target: item.parentId, position: 'after' };
    } else if (event.key === 'ArrowRight' && !item.parentId && index > 0) {
      drop = { source, target: siblings[index - 1].id, position: 'inside' };
    } else {
      return;
    }
    event.preventDefault();
    if (drop && canDropCategory(rows, drop)) this.commit(drop);
  }

  private commit(drop: CategoryDrop) {
    this.picked.set(null);
    this.move.emit(drop);
    afterNextRender(() => {
      this.host.querySelector<HTMLButtonElement>(`li[data-category="${drop.source}"] > .category-entry .handle`)?.focus({ preventScroll: true });
    }, { injector: this.injector });
  }

  private dropAt(source: string, x: number, y: number): CategoryDrop | null {
    const row = this.document.elementFromPoint(x, y)?.closest<HTMLElement>('li[data-category]');
    const target = row?.dataset['category'];
    if (!row || !target || !this.host.contains(row) || source === target) return null;
    const entry = row.firstElementChild?.getBoundingClientRect();
    if (!entry) return null;
    const fraction = (y - entry.top) / entry.height;
    const inside = { source, target, position: 'inside' as const };
    const rows = this.rows();
    if (fraction > .25 && fraction < .75 && canDropCategory(rows, inside)) return inside;
    const drop: CategoryDrop = { source, target, position: fraction < .5 ? 'before' : 'after' };
    return canDropCategory(rows, drop) ? drop : null;
  }

  private readonly scrollWhileDragging = () => {
    const pointer = this.pointer;
    if (!pointer?.active) return;
    const view = this.document.defaultView;
    if (view) {
      const speed = pointer.y < 76 ? -12 : pointer.y > view.innerHeight - 48 ? 12 : 0;
      if (speed) {
        view.scrollBy(0, speed);
        this.hovered.set(this.dropAt(pointer.source, pointer.x, pointer.y));
      }
    }
    this.scrollFrame = requestAnimationFrame(this.scrollWhileDragging);
  };
}
