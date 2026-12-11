// Grants (or with --revoke removes) the operator role.
// Usage: node set-admin.js <uid> [--revoke] [--emulator]
// Without --emulator it needs Firebase Admin credentials for the real project.
// The user must sign out and in again (or wait for token refresh) to see it.
const admin = require('firebase-admin');
const {useEmulatorIfAsked} = require('./emulator-env');

const emulator = useEmulatorIfAsked();
admin.initializeApp(emulator ? {projectId: process.env.GCLOUD_PROJECT} : undefined);

async function main() {
  const args = process.argv.slice(2).filter((a) => a !== '--emulator');
  const [uid, flag] = args;
  if (!uid) throw new Error('Usage: node set-admin.js <uid> [--revoke] [--emulator]');
  const user = await admin.auth().getUser(uid);
  const claims = {...(user.customClaims || {})};
  if (flag === '--revoke') delete claims.admin;
  else claims.admin = true;
  await admin.auth().setCustomUserClaims(uid, claims);
  console.log(`${uid}: admin=${claims.admin === true}`);
}
main().catch((error) => { console.error(error.message); process.exitCode = 1; });
