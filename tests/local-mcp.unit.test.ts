import { mkdtemp, mkdir, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { afterEach, describe, expect, it } from 'vitest';
import {
  dispatchMessage,
  handleHttpRequest,
  listProjectFiles,
  readProjectFile,
} from '../server/local-mcp.mjs';

const temporaryRoots: string[] = [];

async function createRoot() {
  const root = await mkdtemp(join(tmpdir(), 'gitprofile-local-mcp-'));
  temporaryRoots.push(root);
  return root;
}

afterEach(async () => {
  await Promise.all(
    temporaryRoots
      .splice(0)
      .map((path) => rm(path, { recursive: true, force: true })),
  );
});

describe('local MCP repository access', () => {
  it('lists repository entries without exposing local credentials', async () => {
    const root = await createRoot();
    await mkdir(join(root, '.local-cert'));
    await writeFile(join(root, 'README.md'), 'readme');
    await writeFile(join(root, '.env'), 'private');
    await writeFile(join(root, '.env.example'), 'placeholder');
    await writeFile(join(root, '.local-cert', 'private.pfx'), 'key');

    const result = await listProjectFiles({}, root);

    expect(result.entries.map(({ name }) => name)).toEqual([
      '.env.example',
      'README.md',
    ]);
  });

  it('reads repository text and rejects traversal and secret files', async () => {
    const root = await createRoot();
    await writeFile(join(root, 'README.md'), 'safe content');
    await writeFile(join(root, '.env'), 'private');
    await writeFile(join(root, 'image.bin'), Buffer.from([0, 255]));

    await expect(readProjectFile({ path: 'README.md' }, root)).resolves.toEqual(
      {
        path: 'README.md',
        content: 'safe content',
      },
    );
    await expect(
      readProjectFile({ path: '../outside.txt' }, root),
    ).rejects.toThrow(
      'Absolute paths and parent-directory traversal are not allowed.',
    );
    await expect(readProjectFile({ path: '.env' }, root)).rejects.toThrow(
      'Access to secret, key, and local credential files is blocked.',
    );
    await expect(readProjectFile({ path: 'image.bin' }, root)).rejects.toThrow(
      'Only small UTF-8 text files can be read.',
    );
  });

  it('publishes only read-only tools during MCP initialization', async () => {
    const response = await dispatchMessage({
      jsonrpc: '2.0',
      id: 1,
      method: 'initialize',
      params: { protocolVersion: '2025-06-18' },
    });

    expect(response?.result).toMatchObject({
      protocolVersion: '2025-06-18',
      capabilities: { tools: { listChanged: false } },
    });

    const tools = await dispatchMessage({
      jsonrpc: '2.0',
      id: 2,
      method: 'tools/list',
    });
    expect(tools?.result.tools.map(({ name }) => name)).toEqual([
      'list_project_files',
      'read_project_file',
    ]);
  });

  it('rejects untrusted hosts and web origins before processing requests', async () => {
    const response = {
      headersSent: false,
      status: 0,
      body: '',
      writeHead(status: number) {
        this.status = status;
        this.headersSent = true;
      },
      end(body = '') {
        this.body = body;
      },
      destroy() {},
    };

    await handleHttpRequest(
      {
        method: 'GET',
        url: '/healthz',
        headers: { host: 'attacker.example:8765' },
      } as never,
      response as never,
    );

    expect(response.status).toBe(403);
    expect(response.body).toContain('Host is not allowed.');

    const originResponse = {
      ...response,
      headersSent: false,
      status: 0,
      body: '',
    };
    await handleHttpRequest(
      {
        method: 'GET',
        url: '/healthz',
        headers: {
          host: '127.0.0.1:8765',
          origin: 'https://attacker.example',
        },
      } as never,
      originResponse as never,
    );
    expect(originResponse.status).toBe(403);
    expect(originResponse.body).toContain('Origin is not allowed.');
  });
});
