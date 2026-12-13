import { readdir, realpath, stat, readFile } from 'node:fs/promises';
import { createServer } from 'node:https';
import { isAbsolute, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const repositoryRoot = resolve(fileURLToPath(new URL('..', import.meta.url)));
const certificateDirectory = resolve(repositoryRoot, '.local-cert');
const certificatePath = resolve(
  certificateDirectory,
  'gitprofile-localhost.pfx',
);
const certificatePasswordPath = resolve(
  certificateDirectory,
  'gitprofile-localhost.password',
);
const host = '127.0.0.1';
const port = 8765;
const maxRequestBytes = 1024 * 1024;
const maxFileBytes = 512 * 1024;
const maxEntries = 100;
const allowedHosts = new Set([`localhost:${port}`, `${host}:${port}`]);
const allowedOrigins = new Set([
  `https://localhost:${port}`,
  `https://${host}:${port}`,
]);
const supportedProtocolVersions = new Set([
  '2024-11-05',
  '2025-03-26',
  '2025-06-18',
  '2025-11-25',
]);

const blockedNames = new Set([
  '.git',
  '.local-cert',
  '.aws',
  '.azure',
  '.config',
  '.ssh',
  '.venv',
  '.vscode-server',
  'bin',
  'coverage',
  'dist',
  'logs',
  'node_modules',
  'obj',
  'playwright-report',
  'secrets',
  'test-results',
  'venv',
]);

const toolDefinitions = [
  {
    name: 'list_project_files',
    description:
      'List non-secret files and directories directly under a GitProfile repository path. This tool is read-only.',
    inputSchema: {
      type: 'object',
      properties: {
        path: {
          type: 'string',
          description:
            'Repository-relative directory path; defaults to the repository root.',
        },
        limit: {
          type: 'integer',
          minimum: 1,
          maximum: maxEntries,
          description: `Maximum entries to return (1-${maxEntries}).`,
        },
      },
      additionalProperties: false,
    },
    annotations: {
      readOnlyHint: true,
      destructiveHint: false,
      idempotentHint: true,
      openWorldHint: false,
    },
  },
  {
    name: 'read_project_file',
    description:
      'Read a non-secret UTF-8 text file under the GitProfile repository. Paths outside the repository and secret/key files are blocked. This tool is read-only.',
    inputSchema: {
      type: 'object',
      properties: {
        path: {
          type: 'string',
          description: 'Repository-relative file path.',
        },
      },
      required: ['path'],
      additionalProperties: false,
    },
    annotations: {
      readOnlyHint: true,
      destructiveHint: false,
      idempotentHint: true,
      openWorldHint: false,
    },
  },
];

export class McpToolError extends Error {}

function isWithinRoot(root, candidate) {
  const relativePath = relative(root, candidate);
  return (
    relativePath === '' ||
    (relativePath !== '..' &&
      !relativePath.startsWith(`..${sep}`) &&
      !isAbsolute(relativePath))
  );
}

function isSensitivePath(relativePath) {
  const segments = relativePath.split(/[\\/]+/).filter(Boolean);
  if (segments.some((segment) => blockedNames.has(segment.toLowerCase()))) {
    return true;
  }
  if (
    segments.some((segment) =>
      /(?:credential|secret|password|token)/i.test(segment),
    )
  ) {
    return true;
  }

  const name = segments.at(-1)?.toLowerCase() ?? '';
  if (name === '.env.example') return false;
  if (/^\.env(?:\.|$)/i.test(name)) return true;
  if (['.npmrc', '.netrc', '.pypirc', '.pgpass'].includes(name)) return true;
  if (/^(?:id_rsa|id_ed25519)/i.test(name)) return true;
  if (/\.(?:cer|key|log|p12|p7b|p7c|pem|pfx|token|password)$/i.test(name)) {
    return true;
  }
  return false;
}

function getRequestedRelativePath(value) {
  if (typeof value !== 'string' || value.includes('\0')) {
    throw new McpToolError('Provide a valid repository-relative path.');
  }

  const path = value.replaceAll('\\', '/');
  if (
    path.startsWith('/') ||
    /^[a-z]:/i.test(path) ||
    path.split('/').includes('..')
  ) {
    throw new McpToolError(
      'Absolute paths and parent-directory traversal are not allowed.',
    );
  }

  return path.replace(/^\.\/+/, '').replace(/\/+$/, '') || '.';
}

async function resolveProjectPath(
  requestedPath,
  root,
  { allowRoot = false } = {},
) {
  const rootPath = await realpath(root);
  const relativePath = getRequestedRelativePath(requestedPath);
  const absolutePath = resolve(rootPath, relativePath);

  if (!isWithinRoot(rootPath, absolutePath)) {
    throw new McpToolError(
      'The requested path is outside the GitProfile repository.',
    );
  }
  if (!allowRoot && absolutePath === rootPath) {
    throw new McpToolError('A file path is required.');
  }
  if (isSensitivePath(relative(rootPath, absolutePath))) {
    throw new McpToolError(
      'Access to secret, key, and local credential files is blocked.',
    );
  }

  let canonicalPath;
  try {
    canonicalPath = await realpath(absolutePath);
  } catch (error) {
    if (error?.code === 'ENOENT' || error?.code === 'ENOTDIR') {
      throw new McpToolError('The requested repository path does not exist.');
    }
    throw error;
  }

  if (!isWithinRoot(rootPath, canonicalPath)) {
    throw new McpToolError(
      'The requested path resolves outside the GitProfile repository.',
    );
  }

  const canonicalRelativePath = relative(rootPath, canonicalPath);
  if (isSensitivePath(canonicalRelativePath)) {
    throw new McpToolError(
      'Access to secret, key, and local credential files is blocked.',
    );
  }

  return { absolutePath: canonicalPath, relativePath: canonicalRelativePath };
}

export async function listProjectFiles(
  { path = '.', limit = maxEntries } = {},
  root = repositoryRoot,
) {
  if (!Number.isInteger(limit) || limit < 1 || limit > maxEntries) {
    throw new McpToolError(
      `The limit must be an integer from 1 to ${maxEntries}.`,
    );
  }

  const directory = await resolveProjectPath(path, root, { allowRoot: true });
  let entries;
  try {
    entries = await readdir(directory.absolutePath, { withFileTypes: true });
  } catch (error) {
    if (error?.code === 'ENOTDIR') {
      throw new McpToolError('The requested path is not a directory.');
    }
    throw error;
  }

  const visibleEntries = [];
  const rootPath = await realpath(root);
  for (const entry of entries) {
    const childPath = resolve(directory.absolutePath, entry.name);
    const childRelativePath = relative(directory.absolutePath, childPath);
    if (isSensitivePath(childRelativePath)) continue;

    let canonicalPath;
    try {
      canonicalPath = await realpath(childPath);
    } catch (error) {
      if (error?.code === 'ENOENT') continue;
      throw error;
    }
    if (!isWithinRoot(rootPath, canonicalPath)) continue;
    if (isSensitivePath(relative(rootPath, canonicalPath))) continue;

    const childStat = await stat(canonicalPath);
    if (!childStat.isDirectory() && !childStat.isFile()) continue;
    visibleEntries.push({
      name: entry.name,
      path: [directory.relativePath, entry.name].filter(Boolean).join('/'),
      type: childStat.isDirectory() ? 'directory' : 'file',
    });
  }

  visibleEntries.sort((left, right) => left.name.localeCompare(right.name));
  return {
    path: directory.relativePath || '.',
    entries: visibleEntries.slice(0, limit),
    truncated: visibleEntries.length > limit,
  };
}

export async function readProjectFile({ path } = {}, root = repositoryRoot) {
  const file = await resolveProjectPath(path, root);
  let fileStat;
  try {
    fileStat = await stat(file.absolutePath);
  } catch (error) {
    if (error?.code === 'ENOENT') {
      throw new McpToolError('The requested repository file does not exist.');
    }
    throw error;
  }

  if (!fileStat.isFile()) {
    throw new McpToolError('The requested repository path is not a file.');
  }
  if (fileStat.nlink > 1) {
    throw new McpToolError('Files with multiple hard links cannot be read.');
  }
  if (fileStat.size > maxFileBytes) {
    throw new McpToolError(
      `Files larger than ${maxFileBytes} bytes cannot be read.`,
    );
  }

  let contentBytes;
  try {
    contentBytes = await readFile(file.absolutePath);
  } catch (error) {
    if (error?.code === 'EISDIR') {
      throw new McpToolError('The requested repository path is not a file.');
    }
    throw error;
  }

  if (contentBytes.length > maxFileBytes || contentBytes.includes(0)) {
    throw new McpToolError('Only small UTF-8 text files can be read.');
  }

  let content;
  try {
    content = new TextDecoder('utf-8', { fatal: true }).decode(contentBytes);
  } catch (error) {
    if (error instanceof TypeError) {
      throw new McpToolError('Only UTF-8 text files can be read.');
    }
    throw error;
  }

  return { path: file.relativePath, content };
}

async function runTool(name, args, root) {
  if (!args || typeof args !== 'object' || Array.isArray(args)) {
    throw new McpToolError('Tool arguments must be an object.');
  }

  if (name === 'list_project_files') {
    const allowedKeys = new Set(['path', 'limit']);
    if (Object.keys(args).some((key) => !allowedKeys.has(key))) {
      throw new McpToolError('The tool received an unsupported argument.');
    }
    return listProjectFiles(args, root);
  }
  if (name === 'read_project_file') {
    if (Object.keys(args).some((key) => key !== 'path')) {
      throw new McpToolError('The tool received an unsupported argument.');
    }
    return readProjectFile(args, root);
  }
  throw new McpToolError(`Unknown tool: ${name}`);
}

function jsonRpcError(id, code, message) {
  return { jsonrpc: '2.0', id, error: { code, message } };
}

export async function dispatchMessage(message, root = repositoryRoot) {
  if (
    !message ||
    typeof message !== 'object' ||
    Array.isArray(message) ||
    message.jsonrpc !== '2.0' ||
    typeof message.method !== 'string'
  ) {
    return jsonRpcError(message?.id ?? null, -32600, 'Invalid Request');
  }

  const hasId = Object.hasOwn(message, 'id');
  const id = hasId ? message.id : undefined;
  const respond = (result) => (hasId ? { jsonrpc: '2.0', id, result } : null);

  if (!hasId) return null;

  if (message.method === 'initialize') {
    const requestedVersion = message.params?.protocolVersion;
    return respond({
      protocolVersion: supportedProtocolVersions.has(requestedVersion)
        ? requestedVersion
        : '2025-11-25',
      capabilities: { tools: { listChanged: false } },
      serverInfo: { name: 'gitprofile-local-agent', version: '1.0.0' },
      instructions:
        'Read-only tools for the GitProfile repository. The server blocks credentials, private keys, and paths outside this repository. It cannot modify files.',
    });
  }

  if (message.method === 'ping') return respond({});
  if (message.method === 'tools/list') {
    return respond({ tools: toolDefinitions });
  }
  if (message.method === 'tools/call') {
    const { name, arguments: args } = message.params ?? {};
    try {
      const result = await runTool(name, args, root);
      return respond({
        content: [{ type: 'text', text: JSON.stringify(result) }],
        isError: false,
      });
    } catch (error) {
      if (!(error instanceof McpToolError)) throw error;
      return respond({
        content: [{ type: 'text', text: error.message }],
        isError: true,
      });
    }
  }

  return jsonRpcError(id, -32601, 'Method not found');
}

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

function sendJson(response, status, value) {
  response.writeHead(status, {
    'Cache-Control': 'no-store',
    'Content-Type': 'application/json; charset=utf-8',
    'X-Content-Type-Options': 'nosniff',
  });
  response.end(JSON.stringify(value));
}

function validateLocalRequest(request) {
  if (!allowedHosts.has(request.headers.host?.toLowerCase())) {
    throw new HttpError(403, 'Host is not allowed.');
  }

  const origin = request.headers.origin;
  if (origin !== undefined && !allowedOrigins.has(origin)) {
    throw new HttpError(403, 'Origin is not allowed.');
  }
}

async function readRequestBody(request) {
  const chunks = [];
  let size = 0;
  for await (const chunk of request) {
    size += chunk.length;
    if (size > maxRequestBytes) {
      throw new HttpError(413, 'Request body is too large.');
    }
    chunks.push(chunk);
  }

  try {
    return JSON.parse(Buffer.concat(chunks).toString('utf8'));
  } catch (error) {
    if (error instanceof SyntaxError) {
      throw new HttpError(400, 'Request body must be valid JSON.');
    }
    throw error;
  }
}

export async function handleHttpRequest(
  request,
  response,
  root = repositoryRoot,
) {
  try {
    validateLocalRequest(request);
    const requestUrl = new URL(request.url, `https://${host}:${port}`);

    if (request.method === 'GET' && requestUrl.pathname === '/healthz') {
      response.writeHead(200, {
        'Cache-Control': 'no-store',
        'Content-Type': 'application/json; charset=utf-8',
        'X-Content-Type-Options': 'nosniff',
      });
      response.end(JSON.stringify({ status: 'ok' }));
      return;
    }

    if (requestUrl.pathname !== '/mcp') {
      throw new HttpError(404, 'Not found.');
    }
    if (request.method !== 'POST') {
      response.writeHead(405, { Allow: 'POST' });
      response.end();
      return;
    }

    const contentType = request.headers['content-type']
      ?.split(';', 1)[0]
      .trim();
    if (contentType !== 'application/json') {
      throw new HttpError(415, 'Content-Type must be application/json.');
    }

    const accept = request.headers.accept?.toLowerCase() ?? '';
    if (
      !accept.includes('application/json') ||
      !accept.includes('text/event-stream')
    ) {
      throw new HttpError(
        406,
        'Accept must allow application/json and text/event-stream.',
      );
    }

    const protocolVersion = request.headers['mcp-protocol-version'];
    if (
      protocolVersion !== undefined &&
      !supportedProtocolVersions.has(protocolVersion)
    ) {
      throw new HttpError(400, 'Unsupported MCP-Protocol-Version.');
    }

    const message = await readRequestBody(request);
    const result = await dispatchMessage(message, root);
    if (result === null) {
      response.writeHead(202, { 'Cache-Control': 'no-store' });
      response.end();
      return;
    }

    response.writeHead(200, {
      'Cache-Control': 'no-store',
      'Content-Type': 'application/json; charset=utf-8',
      'X-Content-Type-Options': 'nosniff',
      ...(protocolVersion ? { 'MCP-Protocol-Version': protocolVersion } : {}),
    });
    response.end(JSON.stringify(result));
  } catch (error) {
    if (error instanceof HttpError) {
      sendJson(response, error.status, { error: error.message });
      return;
    }

    console.error('Local MCP request failed:', error);
    if (!response.headersSent) {
      sendJson(response, 500, { error: 'Internal server error.' });
    } else {
      response.destroy();
    }
  }
}

export async function startLocalMcpServer() {
  let certificate;
  let password;
  try {
    [certificate, password] = await Promise.all([
      readFile(certificatePath),
      readFile(certificatePasswordPath, 'utf8'),
    ]);
  } catch (error) {
    if (error?.code === 'ENOENT') {
      throw new Error(
        'Localhost certificate not found. Run scripts/create-local-cert.ps1 first.',
        { cause: error },
      );
    }
    throw error;
  }

  if (!password.trim()) {
    throw new Error(
      `Localhost certificate password is empty: ${certificatePasswordPath}`,
    );
  }

  const server = createServer(
    {
      pfx: certificate,
      passphrase: password,
      minVersion: 'TLSv1.2',
    },
    (request, response) => {
      void handleHttpRequest(request, response);
    },
  );

  server.requestTimeout = 20_000;
  server.headersTimeout = 10_000;
  server.keepAliveTimeout = 5_000;

  await new Promise((resolveListen, rejectListen) => {
    server.once('error', rejectListen);
    server.listen(port, host, () => {
      server.removeListener('error', rejectListen);
      resolveListen();
    });
  });

  console.error(
    `GitProfile local MCP listening at https://${host}:${port}/mcp`,
  );
  console.error(
    'Tools are read-only and limited to non-secret repository files.',
  );
  return server;
}

const isDirectExecution =
  process.argv[1] &&
  resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isDirectExecution) {
  try {
    const server = await startLocalMcpServer();
    for (const signal of ['SIGINT', 'SIGTERM']) {
      process.once(signal, () => {
        server.close((error) => {
          if (error) {
            console.error('Failed to stop GitProfile local MCP:', error);
            process.exitCode = 1;
          }
        });
      });
    }
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
