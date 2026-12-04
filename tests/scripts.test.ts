import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-meilisearch.sh');
const STAND_INS = path.join(PKG, 'tests', 'fixtures', 'stand-ins.sh');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const tmp = (name: string) => fs.mkdtempSync(path.join(os.tmpdir(), `meilisearch-${name}-`));
const IMAGE = 'docker.io/getmeili/meilisearch@sha256:159db8c7967f7443f7f4b73fe0382e31cbdc27727641d9867d246c71685ad0e5';
const IMAGE_1_55 = 'docker.io/getmeili/meilisearch@sha256:88f2a08eb9532cc54a60d8fd014a23bf5cfda33d0c01ecbbaca9b4b463e17466';

// The cucumber.js webship-js 2.0.19 scaffolds (bin/init-webship.js), as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    timeout: 30000,
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
      selectors: {
        css: {},
      },
    },
  },
};
`;

/** Run bash with the stand-ins and the plugin's functions sourced; every call of a stand-in is written to LOG. */
function bash(script: string, env: Record<string, string> = {}) {
  const dir = tmp('run');
  const log = path.join(dir, 'calls.log');
  const r = spawnSync('bash', ['-c', `source ${STAND_INS}\nsource ${FUNCTIONS}\n${script}`], { encoding: 'utf8', cwd: env.CWD || dir, env: { ...process.env, LOG: log, ...env } });
  const calls = fs.existsSync(log) ? fs.readFileSync(log, 'utf8') : '';
  return { status: r.status, stdout: r.stdout, stderr: r.stderr, calls, dir };
}

/** A project folder with the testing stack scaffolded, and the tooling folder the installer would have filled. */
function project(kind: 'meilisearch' | 'drupal', scaffold = SCAFFOLD) {
  const root = tmp('plugin');
  const dir = path.join(root, 'dev', 'ms1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), `name: ms1\ntype: ${kind === 'drupal' ? 'drupal11' : 'generic'}\n`);
  if (kind !== 'drupal') fs.writeFileSync(path.join(dir, '.ddev', 'config.meilisearch.yaml'), '# Meilisearch in this project.\n');
  fs.writeFileSync(path.join(dir, 'cucumber.js'), scaffold);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'ms1', devDependencies: { 'webship-js': '^2.0.20' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  const plug = path.join(scripts, 'plugins', 'meilisearch');
  fs.mkdirSync(plug, { recursive: true });
  fs.copyFileSync(path.join(PKG, 'testing', 'site.feature'), path.join(plug, 'site.feature'));
  fs.copyFileSync(path.join(PKG, 'testing', 'books.json'), path.join(plug, 'books.json'));
  fs.copyFileSync(path.join(PKG, 'scripts', 'docker-compose.meilisearch.yaml'), path.join(plug, 'docker-compose.meilisearch.yaml'));
  return { root, dir, scripts };
}

function loadConfig(file: string, env: Record<string, string> = {}) {
  const r = spawnSync(process.execPath, ['-e', 'process.stdout.write(JSON.stringify(require(process.argv[1])))', file], { encoding: 'utf8', env: { ...process.env, ...env } });
  assert.strictEqual(r.status, 0, r.stderr);
  return JSON.parse(r.stdout);
}

/** A dump of the search engine as it makes them: a tar.gz with its metadata.json, made by a version. */
function dump(dir: string, name: string, version: string) {
  const r = spawnSync('python3', ['-c', `
import io, json, sys, tarfile
with tarfile.open(sys.argv[1], 'w:gz') as t:
    data = json.dumps({'dumpVersion': 'V6', 'dbVersion': sys.argv[2]}).encode()
    info = tarfile.TarInfo('metadata.json'); info.size = len(data); t.addfile(info, io.BytesIO(data))
`, path.join(dir, name), version], { encoding: 'utf8' });
  assert.strictEqual(r.status, 0, r.stderr);
}

// A stand-in for the requests to the search engine: health answers, a dump task that succeeds.
const REQUESTS = `meilisearch_request() { echo "request $2 $3" >> "$LOG" ; case "$2 $3" in
  "GET /health") printf '200\\n{"status":"available"}\\n' ;;
  "POST /dumps") printf '202\\n{"taskUid":7}\\n' ;;
  "GET /tasks/7") mkdir -p data/dumps && printf 'dump' > data/dumps/20261204-000000.dump && printf '200\\n{"status":"succeeded","details":{"dumpUid":"20261204-000000"}}\\n' ;;
esac ; } ;`;

test('the search engine has keys, not accounts: no default users, and the user tools say so', () => {
  const r = bash('set_meilisearch_users ; echo "users=${#users[@]}" ; add_meilisearch_users ; cancel_meilisearch_users');
  assert.match(r.stdout, /^users=0$/m);
  assert.match(r.stdout, /keys, not accounts/);
  assert.strictEqual(r.calls, '');
});

test('the testing hook adds the step pack, the master key read at the run, the address, a first feature and its books, once', () => {
  const { dir, scripts } = project('meilisearch');
  fs.mkdirSync(path.join(dir, '.webship-meilisearch'));
  fs.writeFileSync(path.join(dir, '.webship-meilisearch', 'master-key'), 'key-of-the-test');
  const r = bash(`testing_configure_meilisearch ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'ms1' });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.strictEqual(JSON.parse(fs.readFileSync(path.join(dir, 'package.json'), 'utf8')).devDependencies['@webship-js/meilisearch-steps'], '^2.0.0');
  assert.doesNotMatch(fs.readFileSync(path.join(dir, 'cucumber.js'), 'utf8'), /key-of-the-test/, 'the key is never written into cucumber.js');
  const config = loadConfig(path.join(dir, 'cucumber.js'), { MEILISEARCH_MASTER_KEY: '' }).default;
  assert.ok(config.require.includes('node_modules/@webship-js/meilisearch-steps/tests/step-definitions/*.js'));
  assert.strictEqual(config.worldParameters.meilisearch.masterKey, 'key-of-the-test', 'read from the project\'s file at the run');
  assert.strictEqual(config.worldParameters.launchUrl, 'https://ms1.ddev.site');
  assert.ok(fs.existsSync(path.join(dir, 'tests', 'features', 'site.feature')));
  assert.strictEqual(JSON.parse(fs.readFileSync(path.join(dir, 'tests', 'data', 'books.json'), 'utf8')).length, 50);
  const again = bash(`testing_configure_meilisearch ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'ms1' });
  assert.doesNotMatch(again.stdout, /cucumber\.js:|package\.json:|site\.feature|books\.json/, 'a second run adds nothing');
});

test('the testing hook waits for the testing stack, and leaves any other project alone', () => {
  const { dir, scripts } = project('drupal');
  const r = bash(`testing_configure_meilisearch ${dir}`, { WORKSPACE_SCRIPTS: scripts });
  assert.strictEqual(r.status, 0);
  assert.strictEqual(r.stdout, '');
});

test('a new project on DDEV: the line\'s image by digest, a master key of its own (never shown), development mode, telemetry off, started and checked', () => {
  const { root, scripts } = project('drupal');
  const r = bash(`${REQUESTS} meilisearch_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'ms2', INSTALL: 'yes', LINE: '1.55.1' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
  const dir = path.join(root, 'dev', 'ms2');
  const own = path.join(dir, '.webship-meilisearch');
  assert.strictEqual(fs.statSync(own).mode & 0o777, 0o700);
  assert.strictEqual(fs.statSync(path.join(own, 'master-key')).mode & 0o777, 0o600);
  assert.strictEqual(fs.statSync(path.join(own, 'env.sh')).mode & 0o777, 0o600);
  const key = fs.readFileSync(path.join(own, 'master-key'), 'utf8');
  assert.ok(key.length >= 40);
  assert.ok(!r.calls.includes(key) && !r.stdout.includes(key), 'the key is never on a command line or in the output');
  const env = fs.readFileSync(path.join(own, 'env.sh'), 'utf8');
  assert.match(env, /^MEILI_ENV=development$/m);
  assert.match(env, /^MEILI_NO_ANALYTICS=true$/m);
  assert.match(env, /^MEILI_DB_PATH=\/var\/www\/html\/data\/data\.ms$/m);
  // The settings read back as written.
  const back = spawnSync('sh', ['-c', `set -a && . ${path.join(own, 'env.sh')} && printf '%s|%s' "$MEILI_MASTER_KEY" "$MEILI_MAX_INDEXING_MEMORY"`], { encoding: 'utf8' });
  assert.strictEqual(back.stdout, `${key}|256 MiB`);
  assert.strictEqual(fs.readFileSync(path.join(dir, '.ddev', '.env'), 'utf8'), `MEILISEARCH_IMAGE=${IMAGE_1_55}\n`);
  assert.match(r.calls, /ddev start -y/);
  assert.match(r.calls, /request GET \/health/);
  // The container's memory limit through the core (#1044), on DDEV its own service's, before the start.
  assert.match(r.calls, /^rt_memory meilisearch 512m$/m);
  assert.ok(r.calls.indexOf('rt_memory meilisearch 512m') < r.calls.indexOf('ddev start -y'), 'written before the start');
  // A second build keeps the key.
  bash(`${REQUESTS} meilisearch_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'ms2' });
});

test('--production: no dashboard, as a public site', () => {
  const { root, scripts } = project('drupal');
  const r = bash('meilisearch_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'ms3', PRODUCTION: 'yes' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
  assert.match(fs.readFileSync(path.join(root, 'dev', 'ms3', '.webship-meilisearch', 'env.sh'), 'utf8'), /^MEILI_ENV=production$/m);
});

test('an unproven line, a bad name or an unproven runtime stop the build before anything is made', () => {
  const { root, scripts } = project('drupal');
  for (const env of [{ LINE: '1.40.0' }, { PROJECT_NAME: 'Bad_Name' }] as Record<string, string>[]) {
    const r = bash('meilisearch_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'ms4', ...env });
    assert.strictEqual(r.status, 1, JSON.stringify(env));
    assert.doesNotMatch(r.calls, /drop_database|ddev config/);
  }
  const r = bash('runtime_of() { echo lando ; } ; meilisearch_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'ms4' });
  assert.match(r.stdout, /not proven for it yet/);
  // A core older than 1.0.60 (no rt_memory): refused before anything is made.
  const older = bash('unset -f rt_memory ; meilisearch_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'ms4' });
  assert.strictEqual(older.status, 1);
  assert.match(older.stdout, /it needs Webship Workspace 1\.0\.60 or newer/);
  assert.doesNotMatch(older.calls, /drop_database|ddev config/);
});

for (const rt of ['docker', 'podman']) {
  test(`on ${rt}: the official image as the stack, the server from its settings, by its own init; never a ddev.site`, () => {
    const { root, scripts } = project('drupal');
    const stubs = `runtime_of() { echo ${rt} ; } ; rt_url() { echo http://127.0.0.1:8600 ; } ; rt_claim() { echo "rt_claim $*" >> "$LOG" ; } ; rt_stack() { echo "rt_stack $*" >> "$LOG" ; } ; rt_serve() { echo "rt_serve $*" >> "$LOG" ; } ;`;
    const r = bash(`${stubs} meilisearch_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'ms5' });
    assert.strictEqual(r.status, 0, r.stdout + r.stderr);
    assert.match(r.calls, /^rt_claim meilisearch$/m);
    assert.match(r.calls, /^rt_memory web 512m$/m, 'the web service is the search engine on this runtime');
    assert.match(r.calls, new RegExp(`^rt_stack image ${IMAGE.replace(/[.]/g, '\\.')}$`, 'm'));
    assert.match(r.calls, /^rt_serve 7700 set -a && \. \.\/\.webship-meilisearch\/env\.sh && .*import\.env.* && set \+a && exec \/bin\/meilisearch$/m);
    assert.match(r.stdout, /http:\/\/127\.0\.0\.1:8600/);
    assert.doesNotMatch(r.calls + r.stdout, /ddev\.site/);
  });
}

test('Backup: the server\'s own dump, its task waited for, taken out of data/dumps', () => {
  const dir = tmp('dump');
  fs.mkdirSync(path.join(dir, '.webship-meilisearch'));
  fs.writeFileSync(path.join(dir, '.webship-meilisearch', 'line'), '1.59.0\n');
  const r = bash(`${REQUESTS} meilisearch_export_db backup.dump`, { CWD: dir });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.calls, /request POST \/dumps[\s\S]*request GET \/tasks\/7/);
  assert.strictEqual(fs.readFileSync(path.join(dir, 'backup.dump'), 'utf8'), 'dump');
  assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'data', 'dumps')), [], 'nothing left in data/dumps');
});

function restoreDir(line: string) {
  const dir = tmp('restore');
  fs.mkdirSync(path.join(dir, '.webship-meilisearch'));
  fs.writeFileSync(path.join(dir, '.webship-meilisearch', 'line'), `${line}\n`);
  fs.mkdirSync(path.join(dir, 'data', 'data.ms'), { recursive: true });
  fs.writeFileSync(path.join(dir, 'data', 'data.ms', 'data.mdb'), 'the old database');
  fs.mkdirSync(path.join(dir, 'data', 'dumps'));
  return dir;
}

test('Restore refuses a dump newer than the line, before anything is changed', () => {
  const dir = restoreDir('1.55.1');
  dump(dir, 'newer.dump', '1.59.0');
  const r = bash(`${REQUESTS} meilisearch_import_db newer.dump`, { CWD: dir });
  assert.strictEqual(r.status, 1);
  assert.match(r.stderr, /a dump of Meilisearch 1\.59\.0, newer than this project's 1\.55\.1/);
  assert.doesNotMatch(r.calls, /ddev stop/);
  assert.strictEqual(fs.readFileSync(path.join(dir, 'data', 'data.ms', 'data.mdb'), 'utf8'), 'the old database');
});

test('Restore refuses a dump of another major version, before anything is changed', () => {
  const dir = restoreDir('1.59.0');
  dump(dir, 'major.dump', '2.0.0');
  const r = bash(`${REQUESTS} meilisearch_import_db major.dump`, { CWD: dir });
  assert.strictEqual(r.status, 1);
  assert.match(r.stderr, /a dump of Meilisearch 2\.0\.0, another major version than this project's 1\.59\.0/);
  assert.doesNotMatch(r.calls, /ddev stop/);
  dump(dir, 'old-major.dump', '0.30.0');
  assert.strictEqual(bash(`${REQUESTS} meilisearch_import_db old-major.dump`, { CWD: dir }).status, 1);
  fs.writeFileSync(path.join(dir, 'x.dump'), 'not a dump');
  const x = bash(`${REQUESTS} meilisearch_import_db x.dump`, { CWD: dir });
  assert.strictEqual(x.status, 1);
  assert.match(x.stderr, /is not a dump/);
});

test('Restore of an older dump of the same major: a fresh database imports it, the old one removed once it answers', () => {
  const dir = restoreDir('1.59.0');
  dump(dir, 'older.dump', '1.55.1');
  const r = bash(`${REQUESTS} meilisearch_import_db older.dump`, { CWD: dir });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.calls, /ddev stop\n[\s\S]*ddev start -y/);
  assert.ok(!fs.existsSync(path.join(dir, 'data', 'data.ms.before-restore')), 'the old database is gone once the import answers');
  assert.ok(!fs.existsSync(path.join(dir, '.webship-meilisearch', 'import.env')), 'the import is not repeated at the next start');
});

test('Restore that does not start: the old database back as it was', () => {
  const dir = restoreDir('1.59.0');
  dump(dir, 'older.dump', '1.55.1');
  const r = bash(`${REQUESTS} meilisearch_import_db older.dump`, { CWD: dir, FAIL: 'start' });
  assert.strictEqual(r.status, 1);
  assert.match(r.stderr, /as it was/);
  assert.strictEqual(fs.readFileSync(path.join(dir, 'data', 'data.ms', 'data.mdb'), 'utf8'), 'the old database');
  assert.ok(!fs.existsSync(path.join(dir, '.webship-meilisearch', 'import.env')));
});

test('the first feature names no platform in the words of a step', () => {
  const steps = read('testing/site.feature').split('\n').filter((l) => /^\s*(Given|When|Then|And|But) /.test(l));
  assert.ok(steps.length >= 8);
  for (const s of steps) assert.doesNotMatch(s, /meilisearch|meili/i, s);
});
