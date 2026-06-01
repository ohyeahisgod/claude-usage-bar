const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const root = path.resolve(__dirname, '..');

const forbiddenPathPatterns = [
  /^node_modules\//,
  /^logs\//,
  /^server\/user-data\//,
  /^server\/cache\.json$/,
  /^server\/last-page\.html$/,
  /^server\/\.cache\//,
  /^mac-app\/\.build\//,
  /^mac-app\/build\//,
  /(^|\/)\.env(\.|$)/,
  /\.log$/,
];

const forbiddenContentPatterns = [
  { pattern: new RegExp('/Users/' + 'ohyeah', 'i'), label: 'personal absolute path' },
  { pattern: new RegExp('\\.' + 'codex', 'i'), label: 'local private directory reference' },
  { pattern: new RegExp('auth\\.' + 'json', 'i'), label: 'auth file reference' },
  { pattern: new RegExp('access_' + 'token', 'i'), label: 'access credential reference' },
  { pattern: new RegExp('tele' + 'gram', 'i'), label: 'personal notification integration reference' },
  { pattern: new RegExp('pet-' + 'status', 'i'), label: 'personal status integration reference' },
  { pattern: new RegExp('state_5\\.' + 'sqlite', 'i'), label: 'local state database reference' },
  { pattern: new RegExp('Codex' + 'Task', 'i'), label: 'local task monitor code' },
  { pattern: new RegExp('CODEX' + '_', 'i'), label: 'private app environment variable' },
  { pattern: new RegExp('shape' + 'Codex' + 'Usage', 'i'), label: 'private usage implementation' },
  { pattern: new RegExp('ChatGPT-' + 'Account-Id', 'i'), label: 'account header' },
];

function gitFiles() {
  try {
    const output = execFileSync('git', ['ls-files'], {
      cwd: root,
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
    });
    return output.split('\n').filter(Boolean);
  } catch {
    return [];
  }
}

function walk(dir, out = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (entry.name === '.git' || entry.name === 'node_modules') continue;
    const full = path.join(dir, entry.name);
    const rel = path.relative(root, full).replaceAll(path.sep, '/');
    if (entry.isDirectory()) {
      if (forbiddenPathPatterns.some((pattern) => pattern.test(`${rel}/`))) continue;
      walk(full, out);
    } else if (entry.isFile()) {
      out.push(rel);
    }
  }
  return out;
}

const files = gitFiles();
const targets = files.length ? files : walk(root);
const failures = [];

for (const file of targets) {
  for (const pattern of forbiddenPathPatterns) {
    if (pattern.test(file)) {
      failures.push(`${file}: forbidden tracked path`);
    }
  }

  const full = path.join(root, file);
  let text;
  try {
    text = fs.readFileSync(full, 'utf8');
  } catch {
    continue;
  }

  for (const { pattern, label } of forbiddenContentPatterns) {
    if (pattern.test(text)) {
      failures.push(`${file}: ${label}`);
    }
  }
}

if (failures.length) {
  console.error('Public safety check failed:');
  for (const failure of failures) {
    console.error(`- ${failure}`);
  }
  process.exit(1);
}

console.log(`Public safety check passed (${targets.length} files scanned).`);
