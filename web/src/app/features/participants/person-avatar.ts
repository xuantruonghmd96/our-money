import { Component, computed, input } from '@angular/core';
import { Participant, ParticipantChoice } from '../../core/api/client';
import { CatalogIcon, iconByKey } from '../../shared/catalog-icon';

const backgrounds = [
  'blue', 'purple', 'teal', 'red', 'orange',
  'crimson', 'burgundy', 'berry', 'rose', 'raspberry',
  'magenta', 'plum', 'orchid', 'grape', 'indigo',
  'navy', 'royal', 'cobalt', 'ocean', 'cyan',
  'lagoon', 'pine', 'emerald', 'forest', 'fern',
  'olive', 'ochre', 'amber', 'copper', 'rust',
];

@Component({
  selector: 'app-person-avatar',
  imports: [CatalogIcon],
  host: { 'aria-hidden': 'true' },
  template: `
    @if (avatar(); as key) { <app-catalog-icon [icon]="key" [background]="avatarBackground()" /> }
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
  readonly avatarBackground = computed(() => {
    const color = iconByKey.get(this.avatar() ?? '')?.color;
    return color === 'gray' || color === null ? 'var(--avatar-teal)' : undefined;
  });
  readonly initial = computed(() => Array.from(this.person().name)[0]?.toUpperCase());
  readonly color = computed(() => {
    const index = Number.parseInt(this.person().id.slice(-2), 16) || 0;
    return 'var(--participant-' + backgrounds[index % backgrounds.length] + ')';
  });
}
