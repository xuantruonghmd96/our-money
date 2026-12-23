import { Component, ElementRef, computed, inject, input, output, signal, viewChild } from '@angular/core';
import { firstValueFrom } from 'rxjs';
import { ApiClient, ParticipantChoice } from '../../core/api/client';
import { errorMessage } from '../../core/auth/session';
import { en } from '../../shared/english';
import { Icon } from '../../shared/icon';
import { PersonAvatar } from './person-avatar';

interface Contacts {
  select(properties: ['name'], options: { multiple: false }): Promise<{ name?: string[] }[]>;
}

function key(name: string) {
  return name.trim().normalize().toLowerCase();
}

@Component({
  selector: 'app-participant-picker',
  imports: [Icon, PersonAvatar],
  templateUrl: './participant-picker.html',
  styleUrl: '../../shared/edit-dialog.css',
  styles: `
    .row { min-height: 64px; }
    .search { min-height: 56px; padding-block: 6px; }
    .search input { height: 44px; }
    .avatar { background: var(--accent); }
    .action { color: var(--accent); font-weight: 600; }
    .page { padding-bottom: 20px; }
  `,
})
export class ParticipantPicker {
  private readonly api = inject(ApiClient);
  private readonly dialog = viewChild.required<ElementRef<HTMLDialogElement>>('dialog');
  readonly contacts = (navigator as Navigator & { contacts?: Contacts }).contacts;
  readonly selected = input<string>();
  readonly choose = output<ParticipantChoice | null>();
  readonly t = en;
  readonly people = signal<ParticipantChoice[]>([]);
  readonly query = signal('');
  readonly matches = computed(() => this.people().filter(p => key(p.name).includes(key(this.query()))));
  readonly canAdd = computed(() => !!key(this.query()) && !this.existing(this.query()));
  readonly loading = signal(false);
  readonly busy = signal(false);
  readonly loadError = signal('');
  readonly error = signal('');

  open() {
    if (this.busy()) return;
    this.query.set('');
    this.error.set('');
    this.dialog().nativeElement.showModal();
    void this.load();
  }

  async load() {
    if (this.loading()) return;
    this.loading.set(true);
    this.loadError.set('');
    try {
      this.people.set(await firstValueFrom(this.api.listTransactionParticipants()));
    } catch (error) {
      this.loadError.set(errorMessage(error));
    } finally {
      this.loading.set(false);
    }
  }

  private existing(name: string) {
    return this.people().find(person => key(person.name) === key(name));
  }

  select(person: ParticipantChoice | null) {
    this.choose.emit(person);
    this.dialog().nativeElement.close();
  }

  async add(fromContacts = false) {
    if (this.busy() || this.loading() || this.loadError()) return;
    this.busy.set(true);
    this.error.set('');
    try {
      let name = this.query().trim();
      if (fromContacts) {
        const selected = await this.contacts!.select(['name'], { multiple: false });
        if (!selected.length) return;
        name = selected[0].name?.[0]?.trim() ?? '';
        if (!name) return this.error.set(en.contactFailed);
      }
      if (!name) return;
      const existing = this.existing(name);
      this.select(existing ?? await firstValueFrom(this.api.createParticipant({ name })));
    } catch (error) {
      if (!(error instanceof DOMException && error.name === 'AbortError')) {
        this.error.set(error instanceof DOMException ? en.contactFailed : errorMessage(error));
      }
    } finally {
      this.busy.set(false);
    }
  }
}
