import { readFile } from 'node:fs/promises';
import { spawnSync } from 'node:child_process';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import prettier from 'prettier';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const jsonConfigs = [
  '.mcp.json',
  '.cursor/mcp.json',
  '.vscode/mcp.json',
  '.roo/mcp.json',
  '.junie/mcp/mcp.json',
  '.kiro/settings/mcp.json',
  '.gemini/settings.json',
  'opencode.json',
];
const codexConfig = '.codex/config.toml';
const continueConfig = '.continue/mcpServers/desktop-commander.yaml';

const isRecord = (value) =>
  value !== null && typeof value === 'object' && !Array.isArray(value);

function getServerMap(document, path) {
  if (!isRecord(document)) return null;
  const normalizedPath = path.replaceAll('\\', '/');
  if (normalizedPath === 'opencode.json') {
    return isRecord(document.mcp) ? document.mcp.servers : null;
  }
  if (normalizedPath === '.vscode/mcp.json') return document.servers;
  if (normalizedPath === '.codex/config.toml') return document.mcp_servers;
  return document.mcpServers;
}

export function validateMcpConfig(document, path) {
  const servers = getServerMap(document, path);
  if (!isRecord(servers)) {
    const key =
      path.replaceAll('\\', '/') === 'opencode.json'
        ? 'mcp.servers'
        : path.replaceAll('\\', '/') === '.vscode/mcp.json'
          ? 'servers'
          : path.replaceAll('\\', '/') === '.codex/config.toml'
            ? 'mcp_servers'
            : 'mcpServers';
    return [`${path}: expected an object at "${key}"`];
  }

  const errors = [];
  const normalizedPath = path.replaceAll('\\', '/');
  const isOpenCode = normalizedPath === 'opencode.json';
  const isClaudeConfig = normalizedPath === '.mcp.json';
  const isSharedWorkspaceConfig = [
    '.vscode/mcp.json',
    '.kiro/settings/mcp.json',
  ].includes(normalizedPath);
  for (const [name, server] of Object.entries(servers)) {
    if (!isRecord(server)) {
      errors.push(`${path}: server "${name}" must be an object`);
      continue;
    }

    if (isOpenCode && 'enabled' in server) {
      errors.push(
        `${path}: server "${name}" uses unsupported "enabled"; use "disabled"`,
      );
    }

    if (isClaudeConfig && server.type === 'local') {
      errors.push(
        `${path}: server "${name}" uses unsupported "local"; omit "type" for a stdio server`,
      );
    }

    const remoteEndpoint =
      normalizedPath === '.gemini/settings.json' ? server.httpUrl : server.url;
    if (remoteEndpoint !== undefined || server.httpUrl !== undefined) {
      const correctRemoteShape =
        typeof remoteEndpoint === 'string' &&
        (isOpenCode
          ? server.type === 'remote'
          : normalizedPath === '.codex/config.toml'
            ? server.command === undefined
            : normalizedPath === '.gemini/settings.json'
              ? server.command === undefined
              : ['http', 'streamable-http'].includes(server.type));

      if (!correctRemoteShape) {
        errors.push(
          `${path}: server "${name}" has an invalid remote MCP transport configuration`,
        );
        continue;
      }

      try {
        const url = new URL(remoteEndpoint);
        if (url.protocol !== 'https:') {
          errors.push(
            `${path}: server "${name}" remote MCP URL must use HTTPS`,
          );
        }
      } catch {
        errors.push(`${path}: server "${name}" remote MCP URL is invalid`);
      }

      continue;
    }

    if (
      isSharedWorkspaceConfig &&
      typeof server.command === 'string' &&
      /^(?:[a-z]:[\\/]|\\\\)/i.test(server.command)
    ) {
      errors.push(
        `${path}: server "${name}" command must be resolved from PATH`,
      );
    }

    const commandIsString =
      typeof server.command === 'string' && server.command.trim().length > 0;
    const commandIsArray =
      Array.isArray(server.command) &&
      server.command.length > 0 &&
      server.command.every(
        (part) => typeof part === 'string' && part.trim().length > 0,
      );
    if (!commandIsString && !commandIsArray) {
      errors.push(`${path}: server "${name}" requires a non-empty command`);
    }

    if (
      'args' in server &&
      (!Array.isArray(server.args) ||
        !server.args.every((arg) => typeof arg === 'string'))
    ) {
      errors.push(`${path}: server "${name}" args must be an array of strings`);
    }

    if (
      'env' in server &&
      (!isRecord(server.env) ||
        !Object.values(server.env).every((value) => typeof value === 'string'))
    ) {
      errors.push(`${path}: server "${name}" env values must be strings`);
    }
  }

  return errors;
}

function parseTomlMcpServers(source) {
  const python = process.platform === 'win32' ? 'python' : 'python3';
  const result = spawnSync(
    python,
    [
      '-c',
      'import json,sys,tomllib; print(json.dumps(tomllib.loads(sys.stdin.read()).get("mcp_servers", {})))',
    ],
    { encoding: 'utf8', input: source, windowsHide: true },
  );
  if (result.error || result.status !== 0) return null;

  try {
    return JSON.parse(result.stdout);
  } catch {
    return null;
  }
}

export async function validateRepositoryMcpConfigs() {
  const errors = [];

  for (const path of jsonConfigs) {
    try {
      const source = await readFile(resolve(root, path), 'utf8');
      let document;
      try {
        document = JSON.parse(source);
      } catch {
        errors.push(`${path}: invalid JSON`);
        continue;
      }
      errors.push(...validateMcpConfig(document, path));
    } catch {
      errors.push(`${path}: file is missing or unreadable`);
    }
  }

  try {
    const source = await readFile(resolve(root, codexConfig), 'utf8');
    const servers = parseTomlMcpServers(source);
    if (servers === null) {
      errors.push(
        `${codexConfig}: invalid TOML or Python 3.11+ is unavailable`,
      );
    } else {
      errors.push(...validateMcpConfig({ mcp_servers: servers }, codexConfig));
    }
  } catch {
    errors.push(`${codexConfig}: file is missing or unreadable`);
  }

  try {
    const source = await readFile(resolve(root, continueConfig), 'utf8');
    await prettier.format(source, { parser: 'yaml' });
  } catch {
    errors.push(`${continueConfig}: invalid YAML`);
  }

  return errors;
}

const isDirectExecution =
  process.argv[1] &&
  resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isDirectExecution) {
  const errors = await validateRepositoryMcpConfigs();
  if (errors.length > 0) {
    console.error(errors.join('\n'));
    process.exitCode = 1;
  } else {
    console.log('MCP configuration syntax and structure checks passed.');
  }
}
