// Angular requires asset inputs inside its workspace. Keep a single source under shared/.
import { copyFileSync, existsSync, mkdirSync, readFileSync } from 'node:fs';
import { basename } from 'node:path';
import assert from 'node:assert/strict';

const source = new URL('../../shared/icons/', import.meta.url);
const target = new URL('../tmp/icons/', import.meta.url);
const catalog = JSON.parse(readFileSync(new URL('catalog.json', source), 'utf8'));
function copy(relative, name) {
  const from = new URL(relative, source);
  const to = new URL(name, target);
  // Avoid triggering a dev-server reload when tests prepare identical assets.
  if (!existsSync(to) || !readFileSync(from).equals(readFileSync(to))) copyFileSync(from, to);
}
const keys = new Set();
mkdirSync(target, { recursive: true });
for (const { key, file } of catalog) {
  assert(!keys.has(key), 'Duplicate icon ' + key);
  keys.add(key);
  assert.equal(file, basename(file));
  if (file.endsWith('.svg')) {
    const svg = readFileSync(new URL('assets/' + file, source), 'utf8');
    assert(new Set(svg.match(/#[a-f0-9]{3,6}/gi)).size >= 2, 'Expected a multicolor icon for ' + key);
  }
  copy('assets/' + file, file);
}
for (const name of ['Fluent-Emoji-LICENSE.txt', 'vnlogos-LICENSE.txt', 'vnlogos-TRADEMARKS.md']) {
  copy(name, name);
}
