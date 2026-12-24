import { HttpClient, HttpHeaders, HttpParams } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { isLosslessNumber, parse, stringify } from 'lossless-json';
import { map } from 'rxjs';

interface Options {
  headers?: Record<string, string | number | undefined>;
  query?: Record<string, string | boolean | undefined>;
  body?: unknown;
}

@Injectable({ providedIn: 'root' })
export class Transport {
  private readonly http = inject(HttpClient);

  request<T>(method: string, url: string, { headers: requestedHeaders, query, body }: Options) {
    let headers = new HttpHeaders();
    for (const [name, value] of Object.entries(requestedHeaders ?? {})) {
      if (value !== undefined) headers = headers.set(name, String(value));
    }
    if (body !== undefined) headers = headers.set('Content-Type', 'application/json');
    let params = new HttpParams();
    for (const [key, value] of Object.entries(query ?? {})) {
      if (value !== undefined) params = params.set(key, value);
    }
    // Intercept the raw JSON before a 64-bit integer can be rounded by JSON.parse.
    return this.http.request(method, url, {
      headers, params, responseType: 'text',
      ...(body === undefined ? {} : { body: stringify(body) }),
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
