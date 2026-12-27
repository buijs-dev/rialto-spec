// Writes the Roadmap page from roadmap-slices.yaml in this repository and the roadmap.yaml of every repository it names.
// The roadmap.yaml of another repository is read from its develop branch on GitHub. ROADMAP_DIRS reads local checkouts
// instead: a list of directories, relative to the root of this repository, such as "..:../../fabrio".
// A file that is missing or wrong fails the build, so that the site never shows a roadmap that is incomplete.
// Run it after sync.mjs, which empties the directory of the pages.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { delimiter, dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parse } from 'yaml';

const siteDir = join(dirname(fileURLToPath(import.meta.url)), '..');
const root = join(siteDir, '..');
const localDirs = (process.env.ROADMAP_DIRS || '').split(delimiter).filter(Boolean).map((dir) => resolve(root, dir));
const github = 'https://github.com/buijs-dev';
const symbols = { done: '✅', 'in-progress': '🚧', planned: '⬜' };

const read = async (repository) => {
    if (repository === 'rialto-spec') return readFileSync(join(root, 'roadmap.yaml'), 'utf8');
    if (localDirs.length > 0) {
        const path = localDirs.map((dir) => join(dir, repository, 'roadmap.yaml')).find((file) => existsSync(file));
        if (!path) throw new Error(`${repository}: no roadmap.yaml in ROADMAP_DIRS`);
        return readFileSync(path, 'utf8');
    }
    const url = `https://raw.githubusercontent.com/buijs-dev/${repository}/develop/roadmap.yaml`;
    const response = await fetch(url, { signal: AbortSignal.timeout(30_000) });
    if (!response.ok) throw new Error(`${repository}: ${url} answered ${response.status}`);
    return response.text();
};

const { repositories, slices } = parse(readFileSync(join(root, 'roadmap-slices.yaml'), 'utf8'));
const ids = new Set(slices.map((slice) => slice.id));

const load = async (repository) => {
    const entries = parse(await read(repository))?.slices;
    if (!entries) throw new Error(`${repository}: roadmap.yaml has no slices`);
    for (const [id, entry] of Object.entries(entries)) {
        if (!ids.has(id)) throw new Error(`${repository}: slice "${id}" is not in roadmap-slices.yaml`);
        if (!Object.hasOwn(symbols, entry?.status)) {
            throw new Error(`${repository}: slice "${id}" has status "${entry?.status}", expected ${Object.keys(symbols).join(', ')}`);
        }
        if (!entry.summary) throw new Error(`${repository}: slice "${id}" has no summary`);
    }
    return [repository, entries];
};
const roadmap = new Map(await Promise.all(repositories.map(load)));

const title = (slice) => `${slice.id}. ${slice.name}`;
const anchor = (slice) => `slice-${slice.id}`;
const partsOf = (slice) => repositories
    .filter((repository) => roadmap.get(repository)[slice.id])
    .map((repository) => ({ repository, ...roadmap.get(repository)[slice.id] }));
const isDone = (slice) => partsOf(slice).every((part) => part.status === 'done');
const row = (cells) => `| ${cells.join(' | ')} |`;

const current = slices.find((slice) => !isDone(slice));
const builtOn = new Date().toLocaleDateString('en-GB', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' });

const page = [
    '---',
    'title: Roadmap',
    'description: What is done and what comes next, on the way to Rialto 1.0.0',
    `editUrl: ${github}/rialto-spec/edit/develop/roadmap-slices.yaml`,
    'tableOfContents: false',
    '---',
    '',
    'Rialto and Fabrio are built towards 1.0.0 in slices. A slice is one vertical piece: a part of the specification,',
    'with the tooling and the generators that implement it.',
    '',
    current ? `**Current slice:** [${title(current)}](#${anchor(current)})` : '**All slices are done.**',
    '',
    '## Status',
    '',
    row(['Slice', ...repositories.map((repository) => `[${repository}](${github}/${repository})`)]),
    row(['---', ...repositories.map(() => '---')]),
    ...slices.map((slice) => row([
        `[${title(slice)}](#${anchor(slice)})`,
        ...repositories.map((repository) => symbols[roadmap.get(repository)[slice.id]?.status] ?? '—'),
    ])),
    '',
    `${symbols.done} done, ${symbols['in-progress']} in progress, ${symbols.planned} planned, — the slice does not touch that repository.`,
    '',
    'The build tooling,',
    `[gradle-conventions](${github}/gradle-conventions) and [kotlin-style](${github}/kotlin-style), was finished in slice 0.`,
    '',
    '## Slices',
    '',
    ...slices.flatMap((slice) => [
        `<h3 id="${anchor(slice)}">${title(slice)}</h3>`,
        '',
        ...partsOf(slice).map((part) => `- **${part.repository}** (${part.status.replace('-', ' ')}): ${part.summary}`),
        '',
    ]),
    `Built on ${builtOn} from the \`roadmap.yaml\` of each repository.`,
    '',
].join('\n');

const out = join(siteDir, 'src', 'content', 'docs');
mkdirSync(out, { recursive: true });
writeFileSync(join(out, 'roadmap.md'), page);
console.log(`wrote the roadmap: ${slices.length} slices, ${repositories.length} repositories`);
