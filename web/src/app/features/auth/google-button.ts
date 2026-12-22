import { Component, ElementRef, OnDestroy, OnInit, inject, input, output } from '@angular/core';

interface GoogleIdentity {
  initialize(options: { client_id: string; callback: (result: { credential: string }) => void }): void;
  renderButton(element: HTMLElement, options: { theme: string; size: string; text: string }): void;
}

declare global {
  interface Window { google?: { accounts: { id: GoogleIdentity } } }
}

let loading: Promise<GoogleIdentity> | undefined;
function loadGoogle() {
  return loading ??= new Promise<GoogleIdentity>((resolve, reject) => {
    const script = document.createElement('script');
    script.src = 'https://accounts.google.com/gsi/client';
    script.onload = () => window.google ? resolve(window.google.accounts.id) : reject();
    script.onerror = () => reject();
    document.head.append(script);
  }).catch(error => {
    loading = undefined;
    throw error;
  });
}

@Component({ selector: 'app-google-button', template: '' })
export class GoogleButton implements OnInit, OnDestroy {
  readonly clientId = input.required<string>();
  readonly credential = output<string>();
  readonly unavailable = output<void>();
  private readonly host = inject(ElementRef<HTMLElement>);
  private destroyed = false;

  async ngOnInit() {
    try {
      const id = await loadGoogle();
      if (this.destroyed) return;
      id.initialize({
        client_id: this.clientId(),
        callback: result => { if (!this.destroyed) this.credential.emit(result.credential); },
      });
      id.renderButton(this.host.nativeElement, { theme: 'outline', size: 'large', text: 'continue_with' });
    } catch {
      if (!this.destroyed) this.unavailable.emit();
    }
  }

  ngOnDestroy() { this.destroyed = true; }
}
