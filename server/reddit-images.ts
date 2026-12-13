import RedditImageFetcher from 'reddit-image-fetcher';

type RedditPost = {
  id?: unknown;
  title?: unknown;
  image?: unknown;
  subreddit?: unknown;
  NSFW?: unknown;
  spoiler?: unknown;
};

type RedditFetch = (options: {
  type: 'custom';
  subreddit: string[];
  total: number;
  allowNSFW: false;
}) => Promise<RedditPost[]>;

const fetchPosts: RedditFetch = (options) => RedditImageFetcher.fetch(options);

export const getRedditImages = async (
  request: Request,
  allowedSubreddit: string,
  fetcher: RedditFetch = fetchPosts,
): Promise<Response> => {
  const url = new URL(request.url);
  const subreddit = url.searchParams.get('subreddit');
  const limit = Number(url.searchParams.get('limit') ?? 6);

  if (
    request.method !== 'GET' ||
    subreddit !== allowedSubreddit ||
    !/^[A-Za-z0-9_]{2,21}$/.test(allowedSubreddit) ||
    !Number.isInteger(limit) ||
    limit < 1 ||
    limit > 12
  ) {
    return Response.json(
      { message: 'Invalid subreddit or image limit.' },
      { status: 400 },
    );
  }

  try {
    const posts = await fetcher({
      type: 'custom',
      subreddit: [allowedSubreddit],
      total: limit,
      allowNSFW: false,
    });
    const images = posts
      .filter(
        (post) =>
          typeof post.id === 'string' &&
          /^[A-Za-z0-9]+$/.test(post.id) &&
          typeof post.title === 'string' &&
          typeof post.image === 'string' &&
          /^https:\/\/i\.redd\.it\//.test(post.image) &&
          post.NSFW !== true &&
          post.spoiler !== true,
      )
      .map((post) => ({
        id: post.id as string,
        title: (post.title as string).slice(0, 200),
        image: post.image as string,
        postLink: `https://redd.it/${post.id as string}`,
        subreddit: allowedSubreddit,
      }));

    return Response.json(images, {
      headers: { 'Cache-Control': 'private, max-age=300' },
    });
  } catch {
    return Response.json(
      { message: 'Reddit images are unavailable.' },
      { status: 502 },
    );
  }
};
