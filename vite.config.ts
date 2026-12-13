import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { VitePWA } from 'vite-plugin-pwa';
import glsl from 'vite-plugin-glsl';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import CONFIG from './gitprofile.config.ts';

const appBase = process.env.VITE_BASE || CONFIG.base || '/';
const appConfig = { ...CONFIG, base: appBase };
const useGithubProxy = process.env.VITE_GITHUB_API_PROXY === 'true';

const htmlMeta = (value: string): string =>
  value
    .replaceAll('&', '&amp;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

const htmlMetadataPlugin = {
  name: 'gitprofile-html-metadata',
  transformIndexHtml(input: unknown) {
    const html =
      typeof input === 'string'
        ? input
        : input &&
            typeof input === 'object' &&
            'html' in input &&
            typeof input.html === 'string'
          ? input.html
          : null;
    if (html === null) return;

    const analytics = CONFIG.googleAnalytics.id
      ? `<!-- Global site tag (gtag.js) - Google Analytics -->
<script async src="https://www.googletagmanager.com/gtag/js?id=${encodeURIComponent(CONFIG.googleAnalytics.id)}"></script>
<script>
  window.dataLayer = window.dataLayer || [];
  function gtag(){dataLayer.push(arguments);}
  gtag('js', new Date());
  gtag('config', ${JSON.stringify(CONFIG.googleAnalytics.id)});
</script>`
      : '';
    const replacements: Record<string, string> = {
      __META_TITLE__: htmlMeta(CONFIG.seo.title),
      __META_DESCRIPTION__: htmlMeta(CONFIG.seo.description),
      __META_IMAGE_URL__: htmlMeta(CONFIG.seo.imageURL),
      __GOOGLE_ANALYTICS_SCRIPT__: analytics,
    };

    return Object.entries(replacements).reduce(
      (result, [placeholder, replacement]) =>
        result.replaceAll(placeholder, replacement),
      html,
    );
  },
};

const certDir = join(process.cwd(), '.local-cert');
const certPath = join(certDir, 'localhost.pem');
const keyPath = join(certDir, 'localhost-key.pem');
const useHttps =
  process.env.VITE_HTTPS === 'true' ||
  (existsSync(certPath) && existsSync(keyPath));

const httpsOptions = useHttps
  ? {
      key: readFileSync(keyPath),
      cert: readFileSync(certPath),
    }
  : undefined;

// https://vitejs.dev/config/
export default defineConfig({
  base: appBase,
  server: {
    host: '127.0.0.1',
    port: Number(process.env.VITE_PORT) || 5173,
    strictPort: true,
    https: httpsOptions,
    proxy: {
      '/api/reddit': {
        target: 'http://127.0.0.1:8000',
        changeOrigin: true,
      },
      '/api/chat': {
        target: 'http://127.0.0.1:8000',
        changeOrigin: true,
      },
      '/api/github': {
        target: 'http://127.0.0.1:8000',
        changeOrigin: true,
      },
    },
  },
  plugins: [
    react(),
    glsl(),
    htmlMetadataPlugin,
    ...(CONFIG.enablePWA
      ? [
          VitePWA({
            registerType: 'autoUpdate',
            workbox: {
              navigateFallback: undefined,
            },
            includeAssets: ['logo.png'],
            manifest: {
              name: 'Portfolio',
              short_name: 'Portfolio',
              description: 'Personal Portfolio',
              icons: [
                {
                  src: 'logo.png',
                  sizes: '64x64 32x32 24x24 16x16 192x192 512x512',
                  type: 'image/png',
                },
              ],
            },
          }),
        ]
      : []),
  ],
  define: {
    CONFIG: JSON.stringify(appConfig),
    __GITHUB_API_PROXY__: JSON.stringify(useGithubProxy),
  },
});
