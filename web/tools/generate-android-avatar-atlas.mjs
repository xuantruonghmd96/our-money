import { readFile, readdir, mkdir, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';

const iconDirectory = new URL('../../shared/icons/assets/', import.meta.url);
const outputDirectory = new URL('../../shared/icons/flutter/', import.meta.url);
const cell = 128;
const columns = 16;
const assets = [];

for (const name of (await readdir(iconDirectory)).sort()) {
  if (!name.endsWith('.svg')) continue;
  const source = await readFile(new URL(name, iconDirectory), 'utf8');
  if (source.includes('<feMorphology')) assets.push({ name, source });
}

const width = columns * cell;
const height = Math.ceil(assets.length / columns) * cell;
const browser = await chromium.launch();
try {
  const page = await browser.newPage({ viewport: { width, height } });
  const images = assets.map(({ source }) =>
    `<img src="data:image/svg+xml;base64,${Buffer.from(source).toString('base64')}" alt="">`).join('');
  await page.setContent(`<style>
    html, body { margin: 0; background: transparent }
    body { display: grid; grid-template-columns: repeat(${columns}, ${cell}px) }
    img { display: block; width: ${cell}px; height: ${cell}px }
  </style>${images}`);
  await page.locator('img').evaluateAll((nodes) => Promise.all(nodes.map((node) => node.decode())));
  await mkdir(outputDirectory, { recursive: true });
  await page.screenshot({ path: fileURLToPath(new URL('avatars.png', outputDirectory)), omitBackground: true });
  const coordinates = Object.fromEntries(assets.map(({ name }, index) => [
    name, [(index % columns) * cell, Math.floor(index / columns) * cell],
  ]));
  await writeFile(new URL('avatars.json', outputDirectory), JSON.stringify({ cell, coordinates }, null, 2) + '\n');
} finally {
  await browser.close();
}
