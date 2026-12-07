// Grants (or with --revoke removes) the operator role.
// Usage, with Firebase Admin credentials: node set-admin.js <uid> [--revoke]
// The user must sign out and in again (or wait for token refresh) to see it.
const admin = require('firebase-admin');
admin.initializeApp();

async function main() {
  const [uid, flag] = process.argv.slice(2);
  if (!uid) throw new Error('Usage: node set-admin.js <uid> [--revoke]');
  const user = await admin.auth().getUser(uid);
  const claims = {...(user.customClaims || {})};
  if (flag === '--revoke') delete claims.admin;
  else claims.admin = true;
  await admin.auth().setCustomUserClaims(uid, claims);
  console.log(`${uid}: admin=${claims.admin === true}`);
}
main().catch((error) => { console.error(error.message); process.exitCode = 1; });
