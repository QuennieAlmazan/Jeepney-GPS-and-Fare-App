import { spawnSync } from 'node:child_process';
import { readFileSync, writeFileSync, mkdirSync, cpSync, existsSync, readdirSync, statSync } from 'node:fs';
import { createHash } from 'node:crypto';
const win = process.platform === 'win32';
const flutter = process.env.FLUTTER_BIN || (win ? 'flutter.bat' : 'flutter');
function run(cmd, args) {
  console.log(`[build] ${cmd} ${args.join(' ')}`);
  const result = spawnSync(cmd, args, {
    cwd: process.cwd(),
    env: process.env,
    encoding: 'utf8',
    // Windows exposes Flutter and npm as .bat shims; Linux/Vercel keeps
    // shell execution disabled so missing commands produce a direct error.
    shell: win && /\.bat$/i.test(cmd),
  });
  if (result.stdout) process.stdout.write(result.stdout);
  if (result.stderr) process.stderr.write(result.stderr);
  if (result.error || result.status !== 0) {
    const code = result.status ?? result.error?.code ?? 'unknown';
    const detail = result.error?.message || result.stderr.trim() || 'no stderr output';
    throw new Error(`Command failed with exit code ${code}: ${cmd} ${args.join(' ')}\n${detail}`);
  }
}
const defineFile = '.dart_defines.json';
const defineNames = ['GEOAPIFY_API_KEY', 'SUPABASE_URL', 'SUPABASE_ANON_KEY'];
const defines = existsSync(defineFile)
  ? JSON.parse(readFileSync(defineFile, 'utf8').replace(/^\uFEFF/, ''))
  : {};
// The Vercel environment is authoritative. A cached or locally generated
// ignored .dart_defines.json must not hide a newly configured deployment key.
for (const key of defineNames) {
  if (process.env[key]?.trim()) defines[key] = process.env[key].trim();
}
writeFileSync(defineFile, JSON.stringify(defines));
if (!defines.GEOAPIFY_API_KEY) {
  console.warn('GEOAPIFY_API_KEY is not set; Geoapify search, maps and routes will be unavailable in this web build.');
} else {
  console.log('GEOAPIFY_API_KEY is configured for the web build.');
}
run(flutter, ['pub', 'get']);
run(flutter, ['build', 'web', '--release', '--base-href=/app/', '--pwa-strategy=none', '--no-wasm-dry-run', '--no-web-resources-cdn', '--dart-define-from-file=.dart_defines.json']);
const hash = createHash('sha256').update(readFileSync('build/web/main.dart.js')).digest('hex').slice(0,16);
function files(dir, prefix = '') {
  return readdirSync(dir).flatMap(name => {
    const path = prefix + name;
    return statSync(dir + '/' + name).isDirectory() ? files(dir + '/' + name, path + '/') : [path];
  });
}
const precache = ['./', ...files('build/web').filter(path => !['sw.js', 'flutter_service_worker.js'].includes(path) && !path.endsWith('.map'))];
const worker = readFileSync('build/web/sw.js','utf8').replace('__BUILD_HASH__',hash).replace("['__PRECACHE_FILES__']", JSON.stringify(precache));
writeFileSync('build/web/sw.js',worker);
// Vite keeps the existing website and public/download assets. Flutter lives separately.
// Vercel's Node build image can expose npm through npm_execpath without putting
// an `npm` executable on PATH. Prefer that path, then Vite's Node entrypoint,
// and only fall back to npm when neither is available.
const npmExecPath = process.env.npm_execpath;
if (npmExecPath) {
  run(process.execPath, [npmExecPath, 'run', 'build']);
} else if (existsSync('node_modules/vite/bin/vite.js')) {
  run(process.execPath, ['node_modules/vite/bin/vite.js', 'build']);
} else {
  run(win ? 'npm.cmd' : 'npm', ['run', 'build']);
}
mkdirSync('dist/app',{recursive:true});
cpSync('build/web','dist/app',{recursive:true});
console.log('JeepFare website + PWA ready in dist/; Flutter app at /app/.');
