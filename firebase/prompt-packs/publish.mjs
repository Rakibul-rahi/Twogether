// Publishes the game prompt packs in ./packs to Firestore `gamePacks/{packId}`.
//
//   node publish.mjs --check                     validate only (no install, no credentials; CI runs this)
//   node publish.mjs --project dev --dry-run     show what would change on dev
//   node publish.mjs --project dev               publish to dev
//   node publish.mjs --project prod --yes        publish to prod (--yes is required for prod)
//
// Credentials: a service-account key file kept OUTSIDE the repo, named by GOOGLE_APPLICATION_CREDENTIALS
// (or `gcloud auth application-default login`). With FIRESTORE_EMULATOR_HOST set it writes to the emulator
// and needs none. See README.md.

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { PACK_IDS, PROMPT_PACKS, readBundled, readPacks, sortKeys, unsafeChanges, validate } from './validate.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const repoRoot = join(here, '../..');
const args = process.argv.slice(2);
const flag = (name) => args.includes(name);
const option = (name) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : undefined;
};

function fail(msg) {
  console.error(msg);
  process.exit(1);
}

const packs = readPacks(join(here, 'packs'));
const errors = validate(packs, readBundled(repoRoot));
if (errors.length) fail(`The packs have problems:\n  ${errors.join('\n  ')}`);
const count = (d) => Object.keys(d.prompts ?? {}).length + (d.words ?? []).length;
console.log(`Packs OK: ${PACK_IDS.filter((p) => packs[p]).map((p) => `${p} ${count(packs[p])}`).join(', ')}`);
if (flag('--check')) process.exit(0);

const alias = option('--project');
const aliases = JSON.parse(readFileSync(join(repoRoot, '.firebaserc'), 'utf8')).projects;
const projectId = aliases[alias];
if (!projectId) fail(`Pass --project ${Object.keys(aliases).join('|')}`);
if (alias === 'prod' && !flag('--yes') && !flag('--dry-run')) fail('Publishing to prod needs --yes (try --dry-run first).');

const { initializeApp } = await import('firebase-admin/app');
const { getFirestore } = await import('firebase-admin/firestore');
const db = getFirestore(initializeApp({ projectId }));
const target = process.env.FIRESTORE_EMULATOR_HOST ? `the emulator (${projectId})` : `${alias} (${projectId})`;

const plan = [];
const unsafe = [];
for (const packId of PACK_IDS) {
  const next = packs[packId];
  if (!next) continue;
  const snap = await db.doc(`gamePacks/${packId}`).get();
  const live = snap.exists ? snap.data() : null;
  unsafe.push(...unsafeChanges(packId, live, next));
  // what the document will hold
  const doc = PROMPT_PACKS[packId]
    ? { prompts: next.prompts ?? {}, retired: next.retired ?? [] }
    : { words: next.words ?? [], retired: next.retired ?? [] };
  if (live && JSON.stringify(sortKeys(live)) === JSON.stringify(sortKeys(doc))) continue;
  const added = count(doc) - (live ? count(live) : 0);
  const retiredNow = doc.retired.filter((r) => !(live?.retired ?? []).includes(r));
  plan.push({ packId, doc, added, retiredNow });
}
if (unsafe.length) fail(`Not published: these would break games already played:\n  ${unsafe.join('\n  ')}`);
if (!plan.length) {
  console.log(`Nothing to publish: ${target} is up to date.`);
  process.exit(0);
}
for (const { packId, added, retiredNow } of plan) {
  console.log(`  ${packId}: +${added} new${retiredNow.length ? `, retiring ${retiredNow.join(', ')}` : ''}`);
}
if (flag('--dry-run')) {
  console.log(`Dry run: nothing written to ${target}.`);
  process.exit(0);
}
const batch = db.batch();
for (const { packId, doc } of plan) {
  batch.set(db.doc(`gamePacks/${packId}`), doc);
}
await batch.commit();
console.log(`Published ${plan.length} pack(s) to ${target}.`);
