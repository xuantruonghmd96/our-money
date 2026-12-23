import { Component, computed, input } from '@angular/core';
import { Participant, ParticipantChoice } from '../../core/api/client';
import { CatalogIcon } from '../../shared/catalog-icon';

const colors = ['blue', 'purple', 'teal', 'red', 'gray'];

@Component({
  selector: 'app-person-avatar',
  imports: [CatalogIcon],
  host: { 'aria-hidden': 'true' },
  template: `
    @if (avatar(); as key) { <app-catalog-icon [icon]="key" /> }
    @else { <span class="avatar" [style.background-color]="color()">{{ initial() }}</span> }
  `,
  styles: ':host { display: inline-flex; flex: none; font-weight: 600; } .avatar { color: var(--logo-surface); }',
})
export class PersonAvatar {
  readonly person = input.required<ParticipantChoice | Participant>();
  readonly avatar = computed(() => {
    const person = this.person();
    return 'avatar' in person ? person.avatar : null;
  });
  readonly initial = computed(() => Array.from(this.person().name)[0]?.toUpperCase());
  readonly color = computed(() => 'var(--cat-' + colors[parseInt(this.person().id.slice(-2), 16) % colors.length] + ')');
}
