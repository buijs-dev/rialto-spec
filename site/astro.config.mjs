import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';
import fondamenta from '@buijs-dev/fondamenta/starlight';
import { loadEnv } from 'vite';
import { existsSync } from 'node:fs';

// Where the site is served: https://rialto.buijs.dev/ (public/CNAME). SITE_URL and SITE_BASE, from the environment
// or .env (written by CI, see .github/workflows/pages.yml), override it, for example for a preview elsewhere.
const env = { ...loadEnv('production', process.cwd(), 'SITE_'), ...process.env };
const site = env.SITE_URL || 'https://rialto.buijs.dev';
const base = env.SITE_BASE || '/';
const hasProfiles = existsSync(new URL('../spec/profiles', import.meta.url));

export default defineConfig({
    site,
    base,
    trailingSlash: 'always',
    integrations: [
        starlight({
            title: 'Rialto',
            description: 'A contract-driven architecture for generated applications',
            // The shared style of the buijs-dev sites, in Rialto's colours.
            plugins: [fondamenta({ product: 'rialto' })],
            social: [{ icon: 'github', label: 'GitHub', href: 'https://github.com/buijs-dev/rialto-spec' }],
            editLink: { baseUrl: 'https://github.com/buijs-dev/rialto-spec/edit/develop/' },
            sidebar: [
                { slug: 'index' },
                {
                    label: 'Specification',
                    items: [
                        { slug: 'spec/overview' },
                        { slug: 'spec/contract' },
                        { slug: 'spec/core' },
                        // One profile per slice: the group appears with the first one.
                        ...(hasProfiles
                            ? [{ label: 'Profiles', items: [{ autogenerate: { directory: 'spec/profiles' } }] }]
                            : []),
                    ],
                },
                { label: 'Handbook', items: [{ slug: 'handbook/rest' }, { slug: 'handbook/mapping' }] },
                {
                    label: 'Examples',
                    // Shipment first: every document draws from it; the test contracts are mostly for implementations.
                    items: [{ slug: 'examples/shipment' }, { slug: 'examples/contracts' }],
                },
                {
                    // The guides are ordered as docs/tooling.md lists them (scripts/sync.mjs).
                    label: 'Tooling and guides',
                    items: [
                        { slug: 'docs/tooling' },
                        { slug: 'docs/annotations' },
                        { autogenerate: { directory: 'docs/guides' } },
                    ],
                },
                {
                    label: 'Project',
                    items: [{ slug: 'roadmap' }, { slug: 'governance' }, { slug: 'contributing' }, { slug: 'changelog' }],
                },
            ],
        }),
    ],
});
