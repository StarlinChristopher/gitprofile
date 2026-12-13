import type { Config } from '@netlify/functions';
import { withWebPolicyEnforcement } from '../../server/access-enforcement';
import { fetchGithubCached } from '../../server/github-proxy';

const config: Config = {
  path: '/api/github/*',
};

const githubResponse = async (request: Request): Promise<Response> => {
  const url = new URL(request.url);
  const apiPath = url.pathname.slice('/api/github'.length);
  let upstreamPath: string;

  const userMatch = /^\/users\/([A-Za-z0-9-]{1,39})$/.exec(apiPath);
  if (userMatch) {
    upstreamPath = `/users/${encodeURIComponent(userMatch[1])}`;
  } else if (apiPath === '/search/repositories') {
    const query = url.searchParams.get('q');
    if (!query || !query.startsWith('user:')) {
      return Response.json(
        { message: 'Only user repository searches are allowed.' },
        { status: 400 },
      );
    }
    const search = new URL('https://api.github.com/search/repositories');
    search.searchParams.set('q', query);
    for (const key of ['sort', 'per_page', 'type']) {
      const value = url.searchParams.get(key);
      if (value) search.searchParams.set(key, value);
    }
    upstreamPath = `${search.pathname}${search.search}`;
  } else {
    return Response.json({ message: 'Not found.' }, { status: 404 });
  }

  let result: Awaited<ReturnType<typeof fetchGithubCached>>;
  try {
    result = await fetchGithubCached(upstreamPath, {
      token: process.env.GITHUB_TOKEN,
    });
  } catch {
    return Response.json(
      { message: 'GitHub API request failed.' },
      { status: 502 },
    );
  }
  const headers = new Headers({
    'Cache-Control': 'private, max-age=60',
    'Content-Type': result.contentType,
    'X-GitProfile-Cache': result.cache,
  });
  for (const [name, value] of Object.entries(result.rateLimitHeaders)) {
    headers.set(name, value);
  }
  return new Response(result.body, { status: result.status, headers });
};

const handler = async (request: Request): Promise<Response> =>
  withWebPolicyEnforcement(request, () => githubResponse(request));

export default handler;
export { config };
