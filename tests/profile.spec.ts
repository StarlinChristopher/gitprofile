import { expect, test } from '@playwright/test';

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

  await page.goto('/gitprofile/');

  await expect(
    page.getByText('Starlin Christopher', { exact: true }).first(),
  ).toBeVisible();
  await expect(
    page.getByRole('searchbox', { name: 'Search repositories' }),
  ).toBeVisible();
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
