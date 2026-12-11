// `--emulator` points firebase-admin at the local Emulator Suite, so the
// scripts work the same on Windows and Linux without setting env variables.
// The project id must match the one the app uses in emulator mode.
const EMULATOR_PROJECT = 'demo-bike-sharing';

function useEmulatorIfAsked(argv = process.argv) {
  if (!argv.includes('--emulator')) return false;
  process.env.GCLOUD_PROJECT = EMULATOR_PROJECT;
  process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8080';
  process.env.FIREBASE_AUTH_EMULATOR_HOST ||= '127.0.0.1:9099';
  return true;
}

module.exports = {EMULATOR_PROJECT, useEmulatorIfAsked};
