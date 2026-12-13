import {
  lstat,
  mkdir,
  readFile,
  readdir,
  readlink,
  realpath,
  symlink,
} from 'node:fs/promises';
import { dirname, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const defaultAdapters = ['.claude/skills', '.continue/skills', '.junie/skills'];

function parseSkillMetadata(source) {
  const frontmatter = source.match(
    /^---\r?\n([\s\S]*?)\r?\n---(?:\r?\n|$)/,
  )?.[1];
  if (!frontmatter) return null;

  const name = frontmatter.match(/^name:\s*(.*?)\s*$/m)?.[1];
  const description = frontmatter.match(/^description:\s*(.*?)\s*$/m)?.[1];
  if (!name || !description) return null;

  return { name, description };
}

async function getCanonicalSkills(repoRoot) {
  const skillRoot = resolve(repoRoot, '.agents', 'skills');
  let entries;
  try {
    entries = await readdir(skillRoot, { withFileTypes: true });
  } catch {
    return {
      skills: [],
      errors: ['.agents/skills: directory is missing or unreadable'],
      skillRoot,
    };
  }
  const skills = [];
  const errors = [];
  const names = new Set();

  for (const entry of entries) {
    if (!entry.isDirectory()) continue;

    const skillPath = resolve(skillRoot, entry.name, 'SKILL.md');
    let metadata;
    try {
      metadata = parseSkillMetadata(await readFile(skillPath, 'utf8'));
    } catch {
      errors.push(
        `.agents/skills/${entry.name}/SKILL.md: missing or unreadable`,
      );
      continue;
    }

    if (!metadata) {
      errors.push(
        `.agents/skills/${entry.name}/SKILL.md: requires non-empty name and description`,
      );
      continue;
    }
    if (metadata.name !== entry.name) {
      errors.push(
        `.agents/skills/${entry.name}/SKILL.md: name must match directory "${entry.name}"`,
      );
      continue;
    }
    if (names.has(metadata.name)) {
      errors.push(
        `.agents/skills/${entry.name}/SKILL.md: duplicate skill name "${metadata.name}"`,
      );
      continue;
    }

    names.add(metadata.name);
    skills.push({
      directory: entry.name,
      path: resolve(skillRoot, entry.name),
    });
  }

  return { skills, errors, skillRoot };
}

async function listTree(directory, current = directory) {
  const entries = await readdir(current, { withFileTypes: true });
  const tree = [];

  for (const entry of entries) {
    const entryPath = resolve(current, entry.name);
    const relativePath = relative(directory, entryPath).split(sep).join('/');
    if (entry.isDirectory()) {
      tree.push(
        ...(await listTree(directory, entryPath)).map(([path, value]) => [
          path,
          value,
        ]),
      );
    } else if (entry.isSymbolicLink()) {
      tree.push([relativePath, `link:${await readlink(entryPath)}`]);
    } else if (entry.isFile()) {
      tree.push([relativePath, await readFile(entryPath)]);
    }
  }

  return tree.sort(([left], [right]) => left.localeCompare(right));
}

async function hasSameContents(left, right) {
  const [leftTree, rightTree] = await Promise.all([
    listTree(left),
    listTree(right),
  ]);
  if (leftTree.length !== rightTree.length) return false;

  return leftTree.every(([path, value], index) => {
    const [otherPath, otherValue] = rightTree[index];
    return (
      path === otherPath &&
      (Buffer.isBuffer(value) && Buffer.isBuffer(otherValue)
        ? value.equals(otherValue)
        : value === otherValue)
    );
  });
}

async function isExistingAdapterValid(adapterPath, skillPath) {
  try {
    if (
      resolve(await realpath(adapterPath)) ===
      resolve(await realpath(skillPath))
    ) {
      return true;
    }
    const stats = await lstat(adapterPath);
    return (
      stats.isDirectory() && (await hasSameContents(adapterPath, skillPath))
    );
  } catch {
    return false;
  }
}

export async function validateSkillDistribution(
  repoRoot = root,
  adapterPaths = defaultAdapters,
) {
  const { skills, errors, skillRoot } = await getCanonicalSkills(repoRoot);
  if (skills.length === 0 && errors.length === 0) {
    errors.push('.agents/skills: no canonical skills found');
  }

  for (const adapter of adapterPaths) {
    const adapterRoot = resolve(repoRoot, adapter);
    let entries;
    try {
      entries = await readdir(adapterRoot, { withFileTypes: true });
    } catch {
      errors.push(`${adapter}: directory is missing or unreadable`);
      continue;
    }

    const adapterNames = new Set(
      entries
        .filter((entry) => entry.isDirectory() || entry.isSymbolicLink())
        .map((entry) => entry.name),
    );
    const skillNames = new Set(skills.map((skill) => skill.directory));

    for (const name of adapterNames) {
      if (!skillNames.has(name)) {
        errors.push(`${adapter}/${name}: no canonical skill exists`);
      }
    }

    for (const skill of skills) {
      const path = resolve(adapterRoot, skill.directory);
      if (!(await isExistingAdapterValid(path, skill.path))) {
        errors.push(
          `${adapter}/${skill.directory}: does not resolve to the canonical skill`,
        );
      }
    }
  }

  if (!skillRoot)
    errors.push('.agents/skills: directory is missing or unreadable');
  return errors;
}

export async function syncSkillAdapters(
  repoRoot = root,
  adapterPaths = defaultAdapters,
) {
  const { skills, errors } = await getCanonicalSkills(repoRoot);
  if (errors.length > 0) throw new Error(errors.join('\n'));
  if (skills.length === 0)
    throw new Error('.agents/skills: no canonical skills found');

  for (const adapter of adapterPaths) {
    const adapterRoot = resolve(repoRoot, adapter);
    await mkdir(adapterRoot, { recursive: true });

    for (const skill of skills) {
      const adapterPath = resolve(adapterRoot, skill.directory);
      try {
        await lstat(adapterPath);
        if (!(await isExistingAdapterValid(adapterPath, skill.path))) {
          throw new Error(
            `${adapter}/${skill.directory}: existing adapter differs from the canonical skill`,
          );
        }
      } catch (error) {
        if (error.code !== 'ENOENT') throw error;

        const target =
          process.platform === 'win32'
            ? skill.path
            : relative(dirname(adapterPath), skill.path);
        await symlink(
          target.startsWith('.') || target.includes(':')
            ? target
            : `./${target}`,
          adapterPath,
          process.platform === 'win32' ? 'junction' : 'dir',
        );
      }
    }
  }
}

const isDirectExecution =
  process.argv[1] &&
  resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isDirectExecution) {
  try {
    if (process.argv[2] === '--sync') {
      await syncSkillAdapters();
      console.log(
        'Claude/Cline, Continue, and Junie skill adapters are ready.',
      );
    } else {
      const errors = await validateSkillDistribution();
      if (errors.length > 0) {
        console.error(errors.join('\n'));
        process.exitCode = 1;
      } else {
        console.log('Canonical skills and client adapters passed validation.');
      }
    }
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
