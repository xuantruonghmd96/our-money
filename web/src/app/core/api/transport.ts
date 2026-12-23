import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { isLosslessNumber, parse, stringify } from 'lossless-json';
import { map } from 'rxjs';

interface Options {
  query?: Record<string, string | boolean | undefined>;
  body?: unknown;
}

@Injectable({ providedIn: 'root' })
export class Transport {
  private readonly http = inject(HttpClient);

  request<T>(method: string, url: string, { query, body }: Options) {
    let params = new HttpParams();
    for (const [key, value] of Object.entries(query ?? {})) {
      if (value !== undefined) params = params.set(key, value);
    }
    // Intercept the raw JSON before a 64-bit integer can be rounded by JSON.parse.
    return this.http.request(method, url, {
      params, responseType: 'text',
      ...(body === undefined ? {} : { body: stringify(body), headers: { 'Content-Type': 'application/json' } }),
    }).pipe(map(text => {
      if (!text || url === '/health') return text as T;
      return parse(text, (key, value) => {
        if (!isLosslessNumber(value)) return value;
        // PostgreSQL's empty SUM can arrive as 0.0. Never truncate a fractional unit.
        return key.endsWith('Minor') ? BigInt(value.value.replace(/\.0+$/, '')) : Number(value.value);
      }) as T;
    }));
  }
}
