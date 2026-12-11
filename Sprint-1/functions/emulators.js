// `npm run emulators`: starts Auth, Firestore and Functions emulators for the
// offline demo project and keeps their data in ../emulator-data between runs.
// `--import` is added only once data exists (the CLI rejects a missing folder).
const {spawn} = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const {EMULATOR_PROJECT} = require('./emulator-env');

const dataDir = path.join(__dirname, '..', 'emulator-data');
const args = ['emulators:start', '--project', EMULATOR_PROJECT,
  '--only', 'auth,firestore,functions', `--export-on-exit=${dataDir}`];
if (fs.existsSync(path.join(dataDir, 'firebase-export-metadata.json'))) {
  args.push(`--import=${dataDir}`);
}
const child = spawn('firebase', args, {stdio: 'inherit', shell: true});
child.on('exit', (code) => process.exit(code ?? 0));
