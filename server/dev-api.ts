import express from 'express';

const app = express();
const port = Number(process.env.API_PORT ?? 4174);
const githubApiBase = 'https://api.github.com';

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
  if (typeof query !== 'string' || !query.startsWith('user:')) {
    response
      .status(400)
      .json({ message: 'Only user repository searches are allowed.' });
    return;
  }

  const url = new URL('/search/repositories', githubApiBase);
  url.searchParams.set('q', query);
  for (const key of ['sort', 'per_page', 'type']) {
    const value = request.query[key];
    if (typeof value === 'string') {
      url.searchParams.set(key, value);
    }
  }

  await proxyGet(`${url.pathname}${url.search}`, response);
});

async function proxyGet(
  path: string,
  response: express.Response,
): Promise<void> {
  try {
    const upstream = await fetch(`${githubApiBase}${path}`, {
      headers: {
        Accept: 'application/vnd.github+json',
        'User-Agent': 'GitProfile-local-development',
      },
      signal: AbortSignal.timeout(10_000),
    });
    response.status(upstream.status);
    const contentType = upstream.headers.get('content-type');
    if (contentType) {
      response.setHeader('content-type', contentType);
    }
    response.send(await upstream.text());
  } catch {
    response.status(502).json({ message: 'GitHub API request failed.' });
  }
}

app.listen(port, '127.0.0.1', () => {
  console.log(`Local GitHub API proxy listening on http://127.0.0.1:${port}`);
});
