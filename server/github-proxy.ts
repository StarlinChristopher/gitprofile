type CachedGithubResponse = {
  expiresAt: number;
  body: string;
  status: number;
  contentType: string;
  rateLimitHeaders: Record<string, string>;
};

type GithubResponse = Omit<CachedGithubResponse, 'expiresAt'>;

const responseCache = new Map<string, CachedGithubResponse>();
const inFlightRequests = new Map<string, Promise<GithubResponse>>();
const cacheTtlMs = 60_000;
const cacheMaxEntries = 500;
const githubApiBase = 'https://api.github.com';

export const clearGithubCache = (): void => responseCache.clear();

export const fetchGithubCached = async (
  requestPath: string,
  options: {
    token?: string;
    fetcher?: typeof fetch;
    now?: () => number;
  } = {},
): Promise<GithubResponse & { cache: 'HIT' | 'MISS' }> => {
  const now = options.now ?? Date.now;
  const cached = responseCache.get(requestPath);
  if (cached && cached.expiresAt > now()) return { ...cached, cache: 'HIT' };
  if (cached) responseCache.delete(requestPath);

  const pendingRequest = inFlightRequests.get(requestPath);
  if (pendingRequest) {
    return { ...(await pendingRequest), cache: 'MISS' };
  }

  const request = (options.fetcher ?? fetch)(`${githubApiBase}${requestPath}`, {
    headers: {
      Accept: 'application/vnd.github+json',
      'User-Agent': 'GitProfile-local-development',
      'X-GitHub-Api-Version': '2022-11-28',
      ...(options.token ? { Authorization: `Bearer ${options.token}` } : {}),
    },
    signal: AbortSignal.timeout(10_000),
  }).then(async (upstream): Promise<GithubResponse> => ({
    body: await upstream.text(),
    status: upstream.status,
    contentType: upstream.headers.get('content-type') ?? 'application/json',
    rateLimitHeaders: Object.fromEntries(
      [
        'x-ratelimit-limit',
        'x-ratelimit-remaining',
        'x-ratelimit-reset',
        'x-ratelimit-resource',
        'retry-after',
      ]
        .map((name) => [name, upstream.headers.get(name)] as const)
        .filter((entry): entry is readonly [string, string] => !!entry[1]),
    ),
  }));
  inFlightRequests.set(requestPath, request);

  try {
    const result = await request;
    if (result.status >= 200 && result.status < 300) {
      if (responseCache.size >= cacheMaxEntries) {
        const oldestKey = responseCache.keys().next().value;
        if (oldestKey) responseCache.delete(oldestKey);
      }
      responseCache.set(requestPath, {
        ...result,
        expiresAt: now() + cacheTtlMs,
      });
    }
    return { ...result, cache: 'MISS' };
  } finally {
    if (inFlightRequests.get(requestPath) === request) {
      inFlightRequests.delete(requestPath);
    }
  }
};
