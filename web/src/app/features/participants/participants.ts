import { Component, inject, signal, viewChild } from '@angular/core';
import { rxResource } from '@angular/core/rxjs-interop';
import { FormControl, ReactiveFormsModule, Validators } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { ApiClient, Participant } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { ReferenceDelete } from '../../shared/reference-delete';
import { Sheet } from '../../shared/sheet';
import { PersonAvatar } from './person-avatar';

@Component({
  selector: 'app-participants',
  imports: [Icon, PersonAvatar, ReactiveFormsModule, ReferenceDelete, RouterLink, Sheet],
  template: `
    <main class="page">
      <header class="top">
        <a class="icon" routerLink="/account" [attr.aria-label]="t.back"><app-icon name="back" /></a>
        <h1>{{ t.participants }}</h1>
      </header>
      <section class="card">
        @if (people.error()) {
          <div class="empty"><p role="alert">{{ message(people.error()) }}</p><button class="link" (click)="people.reload()">{{ t.retry }}</button></div>
        } @else if (people.isLoading()) { <p class="empty" role="status">{{ t.loading }}</p> }
        @else {
          @for (person of people.value(); track person.id) {
            <button class="row label" (click)="open(person)">
              <app-person-avatar [person]="person" /><span class="grow">{{ person.name }}</span>
            </button>
          } @empty { <p class="empty muted">{{ t.noParticipants }}</p> }
        }
      </section>
    </main>
    <app-sheet [title]="t.renameParticipant">
      @if (original(); as person) {
        <form class="stack" (submit)="$event.preventDefault(); save(person)">
          <label class="field">{{ t.participantName }}<input class="control" [formControl]="name" required /></label>
          @if (name.touched && name.invalid) { <p class="error" role="alert">{{ t.nameRequired }}</p> }
          @if (error()) { <p class="error" role="alert">{{ error() }}</p> }
          <button class="primary" [disabled]="busy()">{{ busy() ? t.saving : t.save }}</button>
          <button class="link out" type="button" [disabled]="busy()" (click)="confirm.preview(person)">{{ t.deleteParticipant }}</button>
        </form>
      }
    </app-sheet>
    <app-reference-delete #confirm kind="participant" (deleted)="refresh()" />
  `,
  styles: `
    .row { min-height: 64px; }
    :host-context([data-theme=image]) .page { background: var(--scrim), var(--dialog-base); }
  `,
})
export class Participants {
  private readonly api = inject(ApiClient);
  private readonly editor = viewChild.required(Sheet);
  readonly people = rxResource({ stream: () => this.api.listParticipants() });
  readonly message = errorMessage;
  readonly t = en;
  readonly original = signal<Participant | null>(null);
  readonly name = new FormControl('', { nonNullable: true, validators: [Validators.required, Validators.pattern(/\S/)] });
  readonly busy = signal(false);
  readonly error = signal('');

  open(person: Participant) {
    if (this.busy()) return;
    this.original.set(person);
    this.name.reset(person.name);
    this.error.set('');
    this.editor().open();
  }

  async save(person: Participant) {
    this.name.markAsTouched();
    if (this.name.invalid || this.busy()) return;
    this.error.set('');
    this.busy.set(true);
    try {
      await firstValueFrom(this.api.updateParticipant(person.id, { name: this.name.value.trim() }));
      this.refresh();
    } catch (error) {
      this.error.set(errorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }

  refresh() {
    this.editor().close();
    this.people.reload();
  }
}
