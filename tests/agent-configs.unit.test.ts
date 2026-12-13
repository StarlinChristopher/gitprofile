import { describe, expect, it } from 'vitest';
import { validateMcpConfig } from '../scripts/agent-configs';

describe('MCP configuration validation', () => {
  it('reads the provider-specific server container', () => {
    expect(
      validateMcpConfig(
        { mcpServers: { desktop: { command: 'npx' } } },
        '.mcp.json',
      ),
    ).toEqual([]);
    expect(
      validateMcpConfig(
        { servers: { desktop: { command: 'npx' } } },
        '.vscode/mcp.json',
      ),
    ).toEqual([]);
    expect(
      validateMcpConfig(
        { mcp: { servers: { desktop: { type: 'local', command: ['npx'] } } } },
        'opencode.json',
      ),
    ).toEqual([]);
  });

  it('rejects the legacy OpenCode server container', () => {
    expect(
      validateMcpConfig(
        { mcp: { desktop: { type: 'local', command: ['npx'] } } },
        'opencode.json',
      ),
    ).toContain('opencode.json: expected an object at "mcp.servers"');
  });

  it('rejects the unsupported local type in Claude project config', () => {
    expect(
      validateMcpConfig(
        {
          mcpServers: {
            desktop: { type: 'local', command: 'npx' },
          },
        },
        '.mcp.json',
      ),
    ).toContain(
      '.mcp.json: server "desktop" uses unsupported "local"; omit "type" for a stdio server',
    );
  });

  it('rejects servers without an executable command', () => {
    expect(
      validateMcpConfig(
        { mcpServers: { desktop: { args: ['--version'] } } },
        '.mcp.json',
      ),
    ).toContain('.mcp.json: server "desktop" requires a non-empty command');
  });

  it('accepts HTTPS MCP transports using each client’s native shape', () => {
    const endpoint = 'https://127.0.0.1:8765/mcp';

    expect(
      validateMcpConfig(
        { mcpServers: { gitprofile: { type: 'http', url: endpoint } } },
        '.mcp.json',
      ),
    ).toEqual([]);
    expect(
      validateMcpConfig(
        { servers: { gitprofile: { type: 'http', url: endpoint } } },
        '.vscode/mcp.json',
      ),
    ).toEqual([]);
    expect(
      validateMcpConfig(
        { mcpServers: { gitprofile: { httpUrl: endpoint } } },
        '.gemini/settings.json',
      ),
    ).toEqual([]);
    expect(
      validateMcpConfig(
        { mcp: { servers: { gitprofile: { type: 'remote', url: endpoint } } } },
        'opencode.json',
      ),
    ).toEqual([]);
    expect(
      validateMcpConfig(
        { mcp_servers: { gitprofile: { url: endpoint } } },
        '.codex/config.toml',
      ),
    ).toEqual([]);
  });

  it('rejects HTTP URLs and remote transport shapes unsupported by the client', () => {
    expect(
      validateMcpConfig(
        {
          mcpServers: {
            gitprofile: { type: 'http', url: 'http://127.0.0.1/mcp' },
          },
        },
        '.mcp.json',
      ),
    ).toContain('.mcp.json: server "gitprofile" remote MCP URL must use HTTPS');
    expect(
      validateMcpConfig(
        {
          mcp: {
            servers: {
              gitprofile: { type: 'local', url: 'https://127.0.0.1/mcp' },
            },
          },
        },
        'opencode.json',
      ),
    ).toContain(
      'opencode.json: server "gitprofile" has an invalid remote MCP transport configuration',
    );
  });

  it('rejects the unsupported OpenCode enabled option', () => {
    expect(
      validateMcpConfig(
        {
          mcp: {
            servers: {
              desktop: {
                type: 'local',
                command: ['npx'],
                enabled: true,
              },
            },
          },
        },
        'opencode.json',
      ),
    ).toContain(
      'opencode.json: server "desktop" uses unsupported "enabled"; use "disabled"',
    );
  });

  it('rejects Windows-only executable paths in shared workspace configs', () => {
    expect(
      validateMcpConfig(
        {
          servers: {
            docker: {
              type: 'stdio',
              command: 'C:\\Program Files\\Docker\\docker.exe',
            },
          },
        },
        '.vscode/mcp.json',
      ),
    ).toContain(
      '.vscode/mcp.json: server "docker" command must be resolved from PATH',
    );
    expect(
      validateMcpConfig(
        {
          mcpServers: {
            docker: {
              command: 'C:\\Program Files\\Docker\\docker.exe',
            },
          },
        },
        '.kiro/settings/mcp.json',
      ),
    ).toContain(
      '.kiro/settings/mcp.json: server "docker" command must be resolved from PATH',
    );
  });

  it('does not expose environment values in validation errors', () => {
    const errors = validateMcpConfig(
      {
        mcpServers: {
          desktop: {
            command: 'npx',
            env: { TOKEN: 'private-value', INVALID: 7 },
          },
        },
      },
      '.mcp.json',
    );

    expect(errors).toContain(
      '.mcp.json: server "desktop" env values must be strings',
    );
    expect(errors.join('\n')).not.toContain('private-value');
  });

  it('rejects the nonexistent context7 package', () => {
    expect(
      validateMcpConfig(
        {
          mcpServers: {
            context7: {
              command: 'npx',
              args: ['-y', '@modelcontextprotocol/server-context7'],
            },
          },
        },
        '.mcp.json',
      ),
    ).toContain(
      '.mcp.json: server "context7" uses the nonexistent @modelcontextprotocol/server-context7 package; use @upstash/context7-mcp',
    );
  });

  it('requires the ecc-memory bin to come from ecc-universal', () => {
    expect(
      validateMcpConfig(
        {
          mcpServers: {
            'ecc-memory-vault': {
              command: 'npx',
              args: ['-y', 'ecc-memory-mcp@latest'],
            },
          },
        },
        '.mcp.json',
      ),
    ).toContain(
      '.mcp.json: server "ecc-memory-vault" must launch ecc-memory-mcp from the ecc-universal package',
    );
    expect(
      validateMcpConfig(
        {
          mcpServers: {
            'ecc-memory-vault': {
              command: 'npx',
              args: ['-y', '--package=ecc-universal@2.2.3', 'ecc-memory-mcp'],
            },
          },
        },
        '.mcp.json',
      ),
    ).toEqual([]);
  });

  it('requires a postgres connection string instead of POSTGRES_* env vars', () => {
    expect(
      validateMcpConfig(
        {
          mcpServers: {
            postgres: {
              command: 'npx',
              args: ['-y', '@modelcontextprotocol/server-postgres'],
              env: {
                POSTGRES_HOST: '127.0.0.1',
                POSTGRES_PASSWORD: '${POSTGRES_PASSWORD}',
              },
            },
          },
        },
        '.mcp.json',
      ),
    ).toEqual(
      expect.arrayContaining([
        '.mcp.json: server "postgres" requires a PostgreSQL connection string argument',
        '.mcp.json: server "postgres" must pass a connection string instead of POSTGRES_* environment variables',
      ]),
    );
    expect(
      validateMcpConfig(
        {
          mcpServers: {
            postgres: {
              command: 'npx',
              args: [
                '-y',
                '@modelcontextprotocol/server-postgres',
                '${POSTGRES_URL}',
              ],
            },
          },
        },
        '.mcp.json',
      ),
    ).toEqual([]);
  });

  it('accepts each client’s native environment reference syntax', () => {
    const servers = (value) => ({
      mcpServers: {
        github: {
          command: 'npx',
          args: ['-y', '@modelcontextprotocol/server-github'],
          env: { GITHUB_PERSONAL_ACCESS_TOKEN: value },
        },
      },
    });

    expect(validateMcpConfig(servers('${GITHUB_TOKEN}'), '.mcp.json')).toEqual(
      [],
    );
    expect(
      validateMcpConfig(servers('${env:GITHUB_TOKEN}'), '.cursor/mcp.json'),
    ).toEqual([]);
    expect(
      validateMcpConfig(
        { servers: servers('${env:GITHUB_TOKEN}').mcpServers },
        '.vscode/mcp.json',
      ),
    ).toEqual([]);
    expect(
      validateMcpConfig(servers('${env:GITHUB_TOKEN}'), '.roo/mcp.json'),
    ).toEqual([]);
    expect(
      validateMcpConfig(servers('${GITHUB_TOKEN}'), '.kiro/settings/mcp.json'),
    ).toEqual([]);
    expect(
      validateMcpConfig(servers('${GITHUB_TOKEN}'), '.gemini/settings.json'),
    ).toEqual([]);
    expect(
      validateMcpConfig(
        {
          mcp: {
            servers: {
              github: {
                type: 'local',
                command: ['npx', '-y', '@modelcontextprotocol/server-github'],
                environment: {
                  GITHUB_PERSONAL_ACCESS_TOKEN: '{env:GITHUB_TOKEN}',
                },
              },
            },
          },
        },
        'opencode.json',
      ),
    ).toEqual([]);
  });

  it('rejects environment reference syntax the client does not expand', () => {
    expect(
      validateMcpConfig(
        {
          mcpServers: {
            github: {
              command: 'npx',
              args: ['-y', '@modelcontextprotocol/server-github'],
              env: { GITHUB_PERSONAL_ACCESS_TOKEN: '${env:GITHUB_TOKEN}' },
            },
          },
        },
        '.mcp.json',
      ),
    ).toContain(
      '.mcp.json: server "github" uses unsupported "${env:...}"; use ${VAR}',
    );
    expect(
      validateMcpConfig(
        {
          mcpServers: {
            github: {
              command: 'npx',
              args: ['-y', '@modelcontextprotocol/server-github'],
              env: { GITHUB_PERSONAL_ACCESS_TOKEN: '${env:GITHUB_TOKEN}' },
            },
          },
        },
        '.gemini/settings.json',
      ),
    ).toContain(
      '.gemini/settings.json: server "github" uses unsupported "${env:...}"; use ${VAR} or $VAR',
    );
  });

  it('rejects OpenCode stdio types and env blocks', () => {
    expect(
      validateMcpConfig(
        {
          mcp: {
            servers: {
              desktop: {
                type: 'stdio',
                command: ['npx'],
                env: { TOKEN: '{env:TOKEN}' },
              },
            },
          },
        },
        'opencode.json',
      ),
    ).toEqual(
      expect.arrayContaining([
        'opencode.json: server "desktop" type must be "local" or "remote"',
        'opencode.json: server "desktop" uses unsupported "env"; use "environment"',
      ]),
    );
  });

  it('rejects remote transport types the client does not accept', () => {
    const endpoint = 'https://127.0.0.1:8765/mcp';

    expect(
      validateMcpConfig(
        { mcpServers: { gitprofile: { type: 'http', url: endpoint } } },
        '.roo/mcp.json',
      ),
    ).toContain(
      '.roo/mcp.json: server "gitprofile" has an invalid remote MCP transport configuration',
    );
    expect(
      validateMcpConfig(
        { mcpServers: { gitprofile: { type: 'http', url: endpoint } } },
        '.kiro/settings/mcp.json',
      ),
    ).toContain(
      '.kiro/settings/mcp.json: server "gitprofile" uses unsupported "type" for Kiro; omit it',
    );
    expect(
      validateMcpConfig(
        { mcpServers: { gitprofile: { type: 'http', url: endpoint } } },
        '.junie/mcp/mcp.json',
      ),
    ).toContain(
      '.junie/mcp/mcp.json: server "gitprofile" uses unsupported "type" for Junie; omit it',
    );
    expect(
      validateMcpConfig(
        {
          mcpServers: {
            gitprofile: { type: 'http', httpUrl: endpoint },
          },
        },
        '.gemini/settings.json',
      ),
    ).toEqual([]);
  });
});
