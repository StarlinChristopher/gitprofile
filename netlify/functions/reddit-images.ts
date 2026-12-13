import type { Config } from '@netlify/functions';
import CONFIG from '../../gitprofile.config';
import { withWebPolicyEnforcement } from '../../server/access-enforcement';
import { getRedditImages } from '../../server/reddit-images';

const config: Config = {
  path: '/api/reddit/images',
};

export default async (request: Request) =>
  withWebPolicyEnforcement(request, () =>
    getRedditImages(request, CONFIG.redditGallery.subreddit),
  );

export { config };
