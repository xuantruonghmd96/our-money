import { HttpInterceptorFn } from '@angular/common/http';
import { DestroyRef, Injectable, inject, signal } from '@angular/core';
import { finalize } from 'rxjs';

@Injectable({ providedIn: 'root' })
export class Connection {
  readonly offline = signal(!navigator.onLine);
  readonly slowRequests = signal(0);

  constructor() {
    const update = () => this.offline.set(!navigator.onLine);
    window.addEventListener('online', update);
    window.addEventListener('offline', update);
    inject(DestroyRef).onDestroy(() => {
      window.removeEventListener('online', update);
      window.removeEventListener('offline', update);
    });
  }
}

export const trackConnection: HttpInterceptorFn = (request, next) => {
  const connection = inject(Connection);
  let slow = false;
  const timer = setTimeout(() => {
    slow = true;
    connection.slowRequests.update(count => count + 1);
  }, 3000);
  return next(request).pipe(finalize(() => {
    clearTimeout(timer);
    if (slow) connection.slowRequests.update(count => count - 1);
  }));
};
