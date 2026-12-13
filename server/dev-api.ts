import express from 'express';
import path from 'node:path';
import { postVllmChat } from './vllm-chat';
import { fileURLToPath } from 'node:url';
import { getRedditImages } from './reddit-images';
import { clearGithubCache, fetchGithubCached } from './github-proxy';
import { createExpressPolicyEnforcementPoint } from './access-enforcement';
import CONFIG from '../gitprofile.config';

const app = express();
const port = Number(process.env.API_PORT ?? 4174);
const host = process.env.API_HOST ?? '127.0.0.1';
const rootDir = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  '..',
);

app.get('/healthz', (_request, response) => {
  response.status(200).send('ok');
});

app.use('/api', createExpressPolicyEnforcementPoint());

app.post(
  '/api/chat',
  express.json({ limit: '32kb' }),
  async (request, response) => {
    const result = await postVllmChat(request.body);
    response.status(result.status);
    result.headers.forEach((value, key) => response.setHeader(key, value));
    response.send(await result.text());
  },
);

app.get('/api/reddit/images', async (request, response) => {
  const result = await getRedditImages(
    new Request(`http://localhost${request.originalUrl}`),
    CONFIG.redditGallery.subreddit,
  );
  response.status(result.status);
  result.headers.forEach((value, key) => response.setHeader(key, value));
  response.send(await result.text());
});

app.post('/api/github/cache/clear', (request, response) => {
  if (process.env.NODE_ENV === 'production') {
    response.status(404).json({ message: 'Not found.' });
    return;
  }
  clearGithubCache();
  response.status(200).json({ cleared: true });
});

app.get('/api/github/users/:username', async (request, response) => {
  const username = request.params.username;
  if (!/^[A-Za-z0-9-]{1,39}$/.test(username)) {
    response.status(400).json({ message: 'Invalid GitHub username.' });
    return;
  }

  await proxyGet(`/users/${encodeURIComponent(username)}`, response);
});

app.get('/api/github/search/repositories', async (request, response) => {
  const query = request.query.q;
  if (
    typeof query !== 'string' ||
    query.length > 256 ||
    (!query.startsWith('user:') && !query.startsWith('repo:'))
  ) {
    response.status(400).json({
      message: 'Only bounded user or repository searches are allowed.',
    });
    return;
  }

  const url = new URL('https://api.github.com/search/repositories');
  url.searchParams.set('q', query);
  for (const key of ['sort', 'per_page', 'type']) {
    const value = request.query[key];
    if (typeof value === 'string') {
      url.searchParams.set(key, value);
    }
  }

  await proxyGet(`${url.pathname}${url.search}`, response);
});

if (process.env.SERVE_STATIC === '1') {
  const distDir = path.join(rootDir, 'dist');
  app.use(express.static(distDir, { index: false, maxAge: '1h' }));
  app.get('*splat', (_request, response) => {
    response.sendFile(path.join(distDir, 'index.html'));
  });
}

async function proxyGet(
  requestPath: string,
  response: express.Response,
): Promise<void> {
  try {
    const result = await fetchGithubCached(requestPath, {
      token: process.env.GITHUB_TOKEN,
    });
    for (const [name, value] of Object.entries(result.rateLimitHeaders)) {
      response.setHeader(name, value);
    }
    response
      .setHeader('Cache-Control', 'private, max-age=60')
      .status(result.status)
      .setHeader('content-type', result.contentType)
      .setHeader('X-GitProfile-Cache', result.cache)
      .send(result.body);
  } catch {
    response.status(502).json({ message: 'GitHub API request failed.' });
  }
}

app.listen(port, host, () => {
  console.log(`Local GitHub API proxy listening on http://${host}:${port}`);
});
