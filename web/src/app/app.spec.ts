import { TestBed } from '@angular/core/testing';
import { App } from './app';

describe('App', () => {
  it('mounts the root component', async () => {
    const fixture = TestBed.createComponent(App);
    await fixture.whenStable();

    expect(fixture.componentInstance).toBeInstanceOf(App);
  });
});
