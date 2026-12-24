import { readFileSync, writeFileSync } from 'node:fs';
import { parse } from 'yaml';

const spec = parse(readFileSync(new URL('../../shared/openapi/our-money.yaml', import.meta.url), 'utf8'));
const output = new URL('../src/app/core/api/client.ts', import.meta.url);
const resolve = item => item.$ref ? item.$ref.split('/').slice(1).reduce((node, key) => node[key], spec) : item;

function type(schema, key = '') {
  if (schema.$ref) return schema.$ref.split('/').at(-1);
  if (schema.allOf) return schema.allOf.map(s => type(s)).join(' & ');
  if (schema.nullable && !schema.enum?.includes(null)) return type({ ...schema, nullable: false }, key) + ' | null';
  if (schema.enum) return schema.enum.map(value => JSON.stringify(value)).join(' | ');
  if (schema.oneOf) return schema.oneOf.map(s => type(s)).join(' | ');
  switch (schema.type) {
    case 'integer': return key.endsWith('Minor') ? 'bigint' : 'number';
    case 'boolean':
    case 'string': return schema.type;
    case 'array': return 'Array<' + type(schema.items) + '>';
    case 'object': {
      if (schema.additionalProperties) return 'Record<string, ' + type(schema.additionalProperties) + '>';
      const fields = Object.entries(schema.properties).map(([name, field]) =>
        '  ' + name + (schema.required?.includes(name) ? '' : '?') + ': ' + type(field, name) + ';');
      return ['{', ...fields, '}'].join('\n');
    }
    default: throw Error('Unsupported OpenAPI schema: ' + JSON.stringify(schema));
  }
}

const models = Object.entries(spec.components.schemas).map(([name, schema]) =>
  'export type ' + name + ' = ' + type(schema) + ';');

const methods = [];
for (const [path, { parameters = [], ...operations }] of Object.entries(spec.paths)) {
  for (const [verb, op] of Object.entries(operations)) {
    const params = [...parameters, ...op.parameters ?? []].map(resolve);
    const args = params.filter(p => p.in === 'path').map(p => p.name + ': ' + type(p.schema));
    const headers = params.filter(p => p.in === 'header');
    const query = params.filter(p => p.in === 'query');
    if (headers.length) {
      const fields = headers.map(p => JSON.stringify(p.name) + (p.required ? '' : '?') + ': ' + type(p.schema));
      args.push('headers: { ' + fields.join('; ') + ' }');
    }
    if (query.length) {
      const fields = query.map(p => p.name + (p.required ? '' : '?') + ': ' + type(p.schema));
      args.push('query: { ' + fields.join('; ') + ' }');
    }
    if (op.requestBody) args.push('body: ' + type(op.requestBody.content['application/json'].schema));
    const success = Object.keys(op.responses).find(status => status.startsWith('2'));
    const content = resolve(op.responses[success]).content;
    const result = success === '204' ? 'void' : type((content['application/json'] ?? content['text/plain']).schema);
    const url = path.replace(/\{(\w+)\}/g, (_, key) => '${encodeURIComponent(' + key + ')}');
    const options = [headers.length ? 'headers' : '', query.length ? 'query' : '', op.requestBody ? 'body' : ''].filter(Boolean);
    const call = ["'" + verb.toUpperCase() + "'", '`' + url + '`', options.length ? '{ ' + options.join(', ') + ' }' : '{}'];
    methods.push('  ' + op.operationId + '(' + args.join(', ') + ') {\n    return this.transport.request<' +
      result + '>(' + call.join(', ') + ');\n  }');
  }
}

const source = [
  '// Generated from shared/openapi/our-money.yaml by npm run generate:api.',
  "import { Injectable, inject } from '@angular/core';",
  "import { Transport } from './transport';", '', ...models, '',
  "@Injectable({ providedIn: 'root' })", 'export class ApiClient {',
  '  private readonly transport = inject(Transport);', '', methods.join('\n\n'), '}', '',
].join('\n');
if (process.argv.includes('--check')) {
  if (readFileSync(output, 'utf8') !== source) throw Error('API contract changed. Run npm run generate:api.');
} else {
  writeFileSync(output, source);
}
