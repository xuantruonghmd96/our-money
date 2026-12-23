import { Component, ElementRef, input, viewChild } from '@angular/core';
import { en } from './english';
import { Icon } from './icon';

@Component({
  selector: 'app-sheet',
  imports: [Icon],
  template: `
    <dialog #dialog [attr.aria-label]="title()" (pointerdown)="dismiss($event)">
      <section>
        <header class="top">
          <h2>{{ title() }}</h2>
          <button type="button" class="icon" (click)="close()" [attr.aria-label]="closeLabel"><app-icon name="close" /></button>
        </header>
        <ng-content />
      </section>
    </dialog>
  `,
  styles: `
    dialog { width: min(100%, 480px); max-width: none; max-height: 85dvh; padding: 0; border: 0;
      background: var(--surface); color: var(--text); border-radius: 20px 20px 0 0; margin: auto auto 0; }
    :host-context([data-theme=image]) dialog { background: var(--scrim), var(--dialog-base); }
    dialog::backdrop { background: color-mix(in srgb, var(--text) 33%, transparent); }
    section { padding-bottom: max(20px, env(safe-area-inset-bottom)); }
    header { position: sticky; top: 0; z-index: 1; padding-left: 20px; border-bottom: 1px solid var(--divider); }
    @media (min-width: 540px) { dialog { margin: auto; border-radius: 20px; } }
  `,
})
export class Sheet {
  readonly title = input.required<string>();
  readonly closeLabel = en.close;
  private readonly dialog = viewChild.required<ElementRef<HTMLDialogElement>>('dialog');

  open() { this.dialog().nativeElement.showModal(); }
  close() { this.dialog().nativeElement.close(); }
  dismiss(event: PointerEvent) {
    if (event.target === this.dialog().nativeElement) this.close();
  }
}
