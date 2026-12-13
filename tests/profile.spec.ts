import { expect, test } from '@playwright/test';

test.beforeEach(async ({ page }) => {
  await page.route('**/api/reddit/images**', async (route) => {
    await route.fulfill({ json: [] });
  });
});

test('profile page shows the profile and project search', async ({ page }) => {
  await page.route('**/api/github/users/StarlinChristopher', async (route) => {
    await route.fulfill({
      json: {
        name: 'Starlin Christopher',
        avatar_url: '',
        bio: '',
        location: '',
        company: '',
        public_repos: 1,
      },
    });
  });
  await page.route('**/api/github/search/repositories**', async (route) => {
    await route.fulfill({
      json: {
        items: [
          {
            name: 'gitprofile',
            description: 'A GitHub profile portfolio',
            html_url: 'https://github.com/StarlinChristopher/gitprofile',
            language: 'TypeScript',
            stargazers_count: 0,
            forks_count: 0,
          },
        ],
      },
    });
  });

  await page.addInitScript(() => {
    window.CONFIG.assistant = {
      enabled: true,
      title: 'Portfolio assistant',
      model: 'test-model',
    };
  });
  await page.route('**/api/chat', async (route) => {
    await route.fulfill({
      json: { choices: [{ message: { content: 'I work with TypeScript.' } }] },
    });
  });
  await page.goto('/gitprofile/');

  await expect(
    page.getByRole('region', { name: 'AI assistant chat' }),
  ).toBeVisible();
  await page.getByLabel('Your message').fill('What do you work with?');
  await page.getByRole('button', { name: 'Send message' }).click();
  await expect(page.getByText('I work with TypeScript.')).toBeVisible();
  await expect(
    page.getByText('Starlin Christopher', { exact: true }).first(),
  ).toBeVisible();
  await expect(
    page.getByRole('searchbox', { name: 'Search repositories' }),
  ).toBeVisible();
  await expect(
    page.getByRole('region', { name: 'Local media gallery' }),
  ).toBeVisible();
  await expect(
    page.getByRole('img', { name: 'Headreel preview' }),
  ).toHaveAttribute('src', /headreel\.gif/);
  await expect(page.locator('.shader-gradient-fallback')).toBeAttached();
  // Headless Firefox/WebKit may expose WebGL contexts while the lazy shader
  // renderer still declines to mount; assert the guaranteed visual fallback.
});

test('profile page renders safe Reddit gallery images from the configured subreddit', async ({
  page,
}) => {
  await page.route('**/api/github/users/StarlinChristopher', async (route) => {
    await route.fulfill({
      json: {
        name: 'Starlin Christopher',
        avatar_url: '',
        bio: '',
        location: '',
        company: '',
        public_repos: 0,
      },
    });
  });
  await page.route('**/api/reddit/images**', async (route) => {
    await route.fulfill({
      json: [
        {
          id: 'gallery-image',
          title: 'A quiet mountain lake',
          image: 'https://i.redd.it/mountain-lake.jpg',
          postLink: 'https://redd.it/gallery-image',
          subreddit: 'wallpaper',
        },
      ],
    });
  });

  await page.goto('/gitprofile/');

  await expect(
    page.getByRole('region', { name: 'Reddit image gallery' }),
  ).toBeVisible();
  await expect(
    page.getByRole('img', { name: 'A quiet mountain lake' }),
  ).toHaveAttribute('src', 'https://i.redd.it/mountain-lake.jpg');
  await expect(
    page.getByRole('link', { name: 'A quiet mountain lake' }),
  ).toHaveAttribute('href', 'https://redd.it/gallery-image');
});

test('profile page shows a local error when the Reddit gallery is unavailable', async ({
  page,
}) => {
  await page.route('**/api/github/users/StarlinChristopher', async (route) => {
    await route.fulfill({
      json: {
        name: 'Starlin Christopher',
        avatar_url: '',
        bio: '',
        location: '',
        company: '',
        public_repos: 0,
      },
    });
  });
  await page.route('**/api/reddit/images**', async (route) => {
    await route.fulfill({ status: 502, json: { message: 'unavailable' } });
  });

  await page.goto('/gitprofile/');

  await expect(
    page.getByText('Reddit images are unavailable right now.'),
  ).toBeVisible();
  await expect(page.getByText('Starlin Christopher').first()).toBeVisible();
});

test('profile page shows loading placeholders until profile data loads', async ({
  page,
}) => {
  let releaseUserResponse!: () => void;
  const userResponsePending = new Promise<void>((resolve) => {
    releaseUserResponse = resolve;
  });

  await page.route('**/api/github/users/StarlinChristopher', async (route) => {
    await userResponsePending;
    await route.fulfill({
      json: {
        name: 'Starlin Christopher',
        avatar_url: '',
        bio: '',
        location: '',
        company: '',
        public_repos: 0,
      },
    });
  });

  await page.goto('/gitprofile/');
  await expect(
    page.getByText('Starlin Christopher', { exact: true }),
  ).toHaveCount(0);

  releaseUserResponse();

  await expect(
    page.getByText('Starlin Christopher', { exact: true }).first(),
  ).toBeVisible();
});

test('profile page displays the GitHub not-found error', async ({ page }) => {
  await page.route('**/api/github/users/StarlinChristopher', async (route) => {
    await route.fulfill({ status: 404, json: { message: 'Not Found' } });
  });

  await page.goto('/gitprofile/');

  await expect(page.getByRole('heading', { name: '404' })).toBeVisible();
  await expect(page.getByText('Invalid GitHub Username!')).toBeVisible();
});

test('profile page displays the GitHub rate-limit error', async ({ page }) => {
  await page.route('**/api/github/users/StarlinChristopher', async (route) => {
    await route.fulfill({
      status: 403,
      json: { message: 'API rate limit exceeded' },
    });
  });

  await page.goto('/gitprofile/');

  await expect(page.getByRole('heading', { name: '429' })).toBeVisible();
  await expect(page.getByText('Too Many Requests!')).toBeVisible();
});

test('profile page displays a generic error when the GitHub API fails', async ({
  page,
}) => {
  await page.route('**/api/github/users/StarlinChristopher', async (route) => {
    await route.fulfill({
      status: 500,
      json: { message: 'Internal Server Error' },
    });
  });

  await page.goto('/gitprofile/');

  await expect(page.getByRole('heading', { name: '500' })).toBeVisible();
  await expect(page.getByText('Oops!!')).toBeVisible();
  await expect(page.getByText('Something went wrong.')).toBeVisible();
});
