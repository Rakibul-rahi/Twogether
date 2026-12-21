// End-to-end check of PRIVATE MEDIA (D6) on the DEPLOYED DEV Worker, the dev Firebase project and Cloudinary.
// Usage: node smoke/dev-private-media-smoke.mjs <worker url> <manifest out>
//
// DEV ONLY: refuses any project other than couple-dev-j9ul6 and any Worker URL that is not couple-worker-dev.
// Creates three throwaway users (random passwords, never printed), uploads ONE 32x32 test JPEG that carries
// GPS metadata to the shared Cloudinary cloud (tagged couple-dev by the Worker) and deletes it through the Worker.
// It cannot delete documents (rules forbid it): the manifest lists what to remove with the Firebase CLI.
// Pairing needs a verified email, so the users are created with `firebase auth:import --project dev` (email marked
// verified; the CLI must be logged in) and then sign in normally. They are deleted again at the end.
import { readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createHash, randomBytes } from 'node:crypto';
import { execSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { initializeApp } from 'firebase/app';
import { deleteUser, getAuth, signInWithEmailAndPassword, signOut } from 'firebase/auth';
import { Timestamp, collection, deleteField, doc, getFirestore, runTransaction, serverTimestamp, setDoc, writeBatch } from 'firebase/firestore';

const DEV_PROJECT = 'couple-dev-j9ul6';
const [workerUrl, manifestOut] = process.argv.slice(2);
if (!/^https:\/\/couple-worker-dev\.[a-z0-9-]+\.workers\.dev$/.test(workerUrl ?? '')) throw new Error('Refusing: not the dev Worker URL');
const src = readFileSync(new URL('../../../lib/firebase_options_dev.dart', import.meta.url), 'utf8');
const android = src.slice(src.indexOf('FirebaseOptions android'), src.indexOf('FirebaseOptions ios'));
const field = (n) => android.match(new RegExp(`${n}: '([^']*)'`))[1];
const config = { apiKey: field('apiKey'), appId: field('appId'), projectId: field('projectId'), messagingSenderId: field('messagingSenderId') };
if (config.projectId !== DEV_PROJECT) throw new Error('Refusing: not the dev project');

const tag = randomBytes(4).toString('hex');
const results = [];
const created = { users: [], couple: null, invite: null, moment: null, publicId: null, authUsers: [] };
const note = (name, ok, extra = '') => results.push({ name, ok, note: ok ? '' : extra });
const info = (name, extra) => results.push({ name, ok: true, note: '', info: extra });
const client = (label) => { const app = initializeApp(config, `${label}-${tag}`); return { auth: getAuth(app), db: getFirestore(app) }; };
const A = client('alice'), B = client('bob'), C = client('carol');

/** Creates verified-email throwaway users on the DEV project only (SHA256, 1 round, no salt), keeping their passwords in memory. */
function importUsers(names) {
  const users = names.map((name) => {
    const password = randomBytes(18).toString('base64url');
    return { name, password, localId: `smoke${tag}${name}`, email: `couple-media-smoke-${tag}-${name.toLowerCase()}@example.com` };
  });
  const file = join(tmpdir(), `smoke-users-${tag}.json`);
  writeFileSync(file, JSON.stringify({ users: users.map((u) => ({
    localId: u.localId, email: u.email, emailVerified: true, displayName: u.name,
    passwordHash: createHash('sha256').update(u.password).digest('base64'),
  })) }));
  try {
    execSync(`firebase auth:import "${file}" --hash-algo=SHA256 --rounds=1 --project ${DEV_PROJECT}`, { stdio: 'pipe' });
  } finally {
    rmSync(file, { force: true }); // held password hashes
  }
  created.users.push(...users.map((u) => u.localId));
  return users;
}
async function signIn(c, user) {
  const cred = await signInWithEmailAndPassword(c.auth, user.email, user.password);
  created.authUsers.push(cred.user);
  await setDoc(doc(c.db, `users/${cred.user.uid}`), { displayName: user.name, utcOffsetMinutes: 0, createdAt: serverTimestamp(), lastActiveAt: serverTimestamp() });
  return cred.user.uid;
}
async function call(c, path, body) {
  const t = await c.auth.currentUser.getIdToken();
  const res = await fetch(`${workerUrl}${path}`, { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${t}` }, body: JSON.stringify(body) });
  let json = null; try { json = await res.json(); } catch { /* not json */ }
  return { status: res.status, json };
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const has = (buf, text) => buf.includes(Buffer.from(text, 'latin1'));

// ---- a JPEG carrying the metadata a phone camera writes: GPS position, camera make, and ~30 KB of it ----
const BASE_JPEG = Buffer.from('/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAYEBQYFBAYGBQYHBwYIChAKCgkJChQODwwQFxQYGBcUFhYaHSUfGhsjHBYWICwgIyYnKSopGR8tMC0oMCUoKSj/2wBDAQcHBwoIChMKChMoGhYaKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCj/wAARCAAgACADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwCpRRRQfoIUUUUAFFFFABRRRQB//9k=', 'base64');
function exifSegment() {
  const make = Buffer.from('SmokeTestCam\0', 'latin1');
  const desc = Buffer.from('M'.repeat(30000) + '\0', 'latin1');
  // Layout (offsets from the TIFF header): header 8 | IFD0 (3 entries) 42 | GPS IFD (4 entries) 54 | data
  const ifd0At = 8, gpsAt = ifd0At + 2 + 3 * 12 + 4, dataAt = gpsAt + 2 + 4 * 12 + 4;
  const latAt = dataAt, lonAt = latAt + 24, makeAt = lonAt + 24, descAt = makeAt + make.length;
  const t = Buffer.alloc(descAt + desc.length);
  t.write('II', 0, 'latin1'); t.writeUInt16LE(42, 2); t.writeUInt32LE(ifd0At, 4);
  const entry = (at, tagId, type, count, value) => { t.writeUInt16LE(tagId, at); t.writeUInt16LE(type, at + 2); t.writeUInt32LE(count, at + 4); t.writeUInt32LE(value, at + 8); };
  t.writeUInt16LE(3, ifd0At);
  entry(ifd0At + 2, 0x010e, 2, desc.length, descAt); // ImageDescription (sorted by tag)
  entry(ifd0At + 14, 0x010f, 2, make.length, makeAt); // Make
  entry(ifd0At + 26, 0x8825, 4, 1, gpsAt); // GPSInfo IFD pointer
  t.writeUInt16LE(4, gpsAt);
  entry(gpsAt + 2, 1, 2, 2, Buffer.from('N\0\0\0', 'latin1').readUInt32LE(0));
  entry(gpsAt + 14, 2, 5, 3, latAt);
  entry(gpsAt + 26, 3, 2, 2, Buffer.from('E\0\0\0', 'latin1').readUInt32LE(0));
  entry(gpsAt + 38, 4, 5, 3, lonAt);
  [[23, 1], [48, 1], [0, 1]].forEach(([n, d], i) => { t.writeUInt32LE(n, latAt + i * 8); t.writeUInt32LE(d, latAt + i * 8 + 4); });
  [[90, 1], [24, 1], [0, 1]].forEach(([n, d], i) => { t.writeUInt32LE(n, lonAt + i * 8); t.writeUInt32LE(d, lonAt + i * 8 + 4); });
  make.copy(t, makeAt); desc.copy(t, descAt);
  const body = Buffer.concat([Buffer.from('Exif\0\0', 'latin1'), t]);
  const head = Buffer.alloc(4); head.writeUInt16BE(0xffe1, 0); head.writeUInt16BE(body.length + 2, 2);
  return Buffer.concat([head, body]);
}
const GPS_JPEG = Buffer.concat([BASE_JPEG.subarray(0, 2), exifSegment(), BASE_JPEG.subarray(2)]); // right after SOI
if (process.argv.includes('--write-test-image')) { writeFileSync(process.argv[process.argv.indexOf('--write-test-image') + 1], GPS_JPEG); process.exit(0); } // inspect the test image only

async function upload(signed, bytes, filename, type) {
  const form = new FormData();
  for (const [k, v] of Object.entries(signed.fields)) form.append(k, v);
  form.append('file', new Blob([bytes], { type }), filename);
  const up = await fetch(signed.uploadUrl, { method: 'POST', body: form });
  return { status: up.status, json: await up.json().catch(() => ({})) };
}
const unsignedLocator = (url) => url.replace(/\/s--[A-Za-z0-9_-]+--\//, '/'); // same as the app's

let exitCode = 0;
try {
  const [alice, bob, carol] = importUsers(['Alice', 'Bob', 'Carol']);
  const aUid = await signIn(A, alice), bUid = await signIn(B, bob);
  await signIn(C, carol);
  note('three throwaway users (verified email) signed in', A.auth.currentUser.emailVerified && B.auth.currentUser.emailVerified, 'email not verified');
  info('test image', `${GPS_JPEG.length} bytes, with GPS: ${has(GPS_JPEG, 'Exif\0\0') && has(GPS_JPEG, 'SmokeTestCam')}`);

  // pair Alice + Bob (same transactions as the app)
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const code = Array.from(randomBytes(6), (b) => alphabet[b % alphabet.length]).join('');
  created.invite = code;
  const exp = Timestamp.fromMillis(Date.now() + 48 * 3600_000);
  await runTransaction(A.db, async (tx) => {
    tx.set(doc(A.db, `invites/${code}`), { inviterUid: aUid, createdAt: serverTimestamp(), expiresAt: exp, hasLetter: false });
    tx.update(doc(A.db, `users/${aUid}`), { inviteCode: code, inviteExpiresAt: exp, inviteHasLetter: false });
  });
  const coupleRef = doc(collection(B.db, 'couples'));
  const cid = coupleRef.id; created.couple = cid;
  await runTransaction(B.db, async (tx) => {
    const paired = { coupleId: cid, inviteCode: deleteField(), inviteExpiresAt: deleteField(), inviteHasLetter: deleteField() };
    await tx.get(doc(B.db, `invites/${code}`)); await tx.get(doc(B.db, `users/${bUid}`));
    tx.set(coupleRef, { members: [aUid, bUid], status: 'active', createdAt: serverTimestamp(), inviteCode: code });
    tx.update(doc(B.db, `invites/${code}`), { usedBy: bUid, usedAt: serverTimestamp(), coupleId: cid });
    tx.update(doc(B.db, `users/${aUid}`), paired); tx.update(doc(B.db, `users/${bUid}`), paired);
  });
  note('Alice and Bob paired', true);

  // ---- signing: private type, stripping and formats are part of the signature ----
  const momentRef = doc(collection(A.db, `couples/${cid}/moments`));
  const momentId = momentRef.id; created.moment = momentId;
  let r = await call(A, '/media/sign', { coupleId: cid, momentId, type: 'photo' });
  const signed = r.json;
  note('/media/sign: private type, metadata stripping, phone formats, dev tag',
    r.status === 200 && signed?.fields?.type === 'authenticated' && signed?.fields?.transformation === 'c_limit,w_2560,h_2560,fl_force_strip'
      && signed?.fields?.allowed_formats?.includes('jpg') && signed?.fields?.tags === 'couple-dev',
    `${r.status} ${JSON.stringify(signed)?.slice(0, 200)}`);

  // ---- a format outside the list is refused by Cloudinary (nothing stored) ----
  const svg = await upload(signed, Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>'), 'x.svg', 'image/svg+xml');
  note('Cloudinary refuses a format outside allowed_formats (SVG)', svg.status >= 400, `${svg.status} ${JSON.stringify(svg.json).slice(0, 160)}`);

  // ---- the real upload ----
  const up = await upload(signed, GPS_JPEG, 'smoke.jpg', 'image/jpeg');
  const secureUrl = up.json.secure_url ?? null;
  note('Cloudinary accepts the signed private upload', up.status === 200 && !!secureUrl, `${up.status} ${JSON.stringify(up.json).slice(0, 200)}`);
  if (!secureUrl) throw new Error('upload failed, stopping');
  created.publicId = up.json.public_id;
  note('stored as type authenticated', up.json.type === 'authenticated', `type=${up.json.type}`);
  note('the URL Cloudinary returns is signed (s--…--)', /\/image\/authenticated\/s--[A-Za-z0-9_-]+--\//.test(secureUrl), secureUrl.replace(cid, '<cid>'));
  note('the stored file lost its metadata (stored bytes far below the 30 KB of EXIF sent)', up.json.bytes < 5000, `stored ${up.json.bytes} bytes of ${GPS_JPEG.length}`);
  info('stored file', `${up.json.bytes} bytes, ${up.json.width}x${up.json.height} ${up.json.format}`);
  const locator = unsignedLocator(secureUrl);

  // ---- Firestore: the locator is accepted, the signed URL is not ----
  const moment = (mediaUrl) => ({
    authorId: aUid, type: 'photo', storagePath: `couples/${cid}/moments/${momentId}/media`, mediaUrl, caption: null,
    localDateKey: new Date().toISOString().slice(0, 10), localMinutes: 1, reactions: {}, createdAt: serverTimestamp(),
  });
  let stored = true; try { await setDoc(momentRef, moment(secureUrl)); } catch { stored = false; }
  note('Firestore refuses a moment holding the signed URL', !stored, 'the signed URL was stored');
  try { await setDoc(momentRef, moment(locator)); note('Firestore accepts a moment holding the unsigned locator', true); } catch (e) { note('Firestore accepts a moment holding the unsigned locator', false, `${e.code}`); }

  // ---- without a Worker signature, nothing loads ----
  for (const [label, url] of [
    ['the unsigned locator', locator],
    ['the same path as a public upload URL', locator.replace('/image/authenticated/', '/image/upload/')],
    ['a resized copy without a signature', locator.replace('/image/authenticated/', '/image/authenticated/c_limit,w_480/')],
  ]) {
    const res = await fetch(url);
    note(`${label} does not load (${res.status})`, res.status !== 200, `${res.status} ${url.replace(cid, '<cid>')}`);
  }

  // ---- the partner gets a signed URL from the Worker, and it loads, without metadata ----
  r = await call(B, '/media/urls', { coupleId: cid, items: [{ url: locator, width: 400, square: true }, { url: locator }] });
  const [thumb, full] = r.json?.urls ?? [];
  note('/media/urls signs the couple\'s photo for the partner', r.status === 200 && typeof thumb === 'string' && typeof full === 'string', `${r.status} ${JSON.stringify(r.json)?.slice(0, 160)}`);
  for (const [label, url] of [['square thumbnail', thumb], ['full-size view', full]]) {
    if (typeof url !== 'string') continue;
    const res = await fetch(url, { headers: { Accept: 'image/jpeg' } });
    const bytes = Buffer.from(await res.arrayBuffer());
    note(`the signed ${label} loads`, res.status === 200 && (res.headers.get('content-type') ?? '').startsWith('image/'), `${res.status} ${res.headers.get('x-cld-error') ?? res.headers.get('content-type')} ${url.replace(cid, '<cid>')}`);
    note(`the delivered ${label} carries no EXIF / GPS / camera make`, res.status === 200 && !has(bytes, 'Exif\0\0') && !has(bytes, 'SmokeTestCam'), `${bytes.length} bytes`);
  }
  if (typeof thumb === 'string') {
    const tampered = await fetch(thumb.replace('w_480,h_480', 'w_481,h_481'));
    note(`a signed URL with an edited size is refused (${tampered.status})`, tampered.status !== 200, `${tampered.status}`);
  }

  // ---- outsiders ----
  r = await call(C, '/media/urls', { coupleId: cid, items: [{ url: locator }] });
  note('an outsider naming the couple is refused -> 403', r.status === 403, `${r.status}`);
  r = await call(C, '/media/urls', { items: [{ url: locator }] });
  note('an outsider without a couple gets no URL (null)', r.status === 200 && r.json?.urls?.[0] === null, `${r.status} ${JSON.stringify(r.json)}`);

  // ---- deleting through the Worker removes the private file ----
  r = await call(A, '/media/delete', { coupleId: cid, momentId });
  note('/media/delete removes the private media (author) -> 200', r.status === 200, `${r.status} ${JSON.stringify(r.json)}`);
  if (r.status === 200) created.publicId = null;
  if (typeof full === 'string') {
    let gone = false, last = 0;
    for (let i = 0; i < 6 && !gone; i++) { await sleep(2000); last = (await fetch(`${full}?nocache=${i}`)).status; gone = last !== 200; }
    note(`after deleting, the signed URL no longer loads (${last})`, gone, `still ${last} after ~12 s (CDN cache)`);
  }

  // ---- after an unpair, no new URLs ----
  const b = writeBatch(A.db);
  b.update(doc(A.db, `couples/${cid}`), { status: 'ended', endedBy: aUid, endedAt: serverTimestamp(), purgeAfter: Timestamp.fromMillis(Date.now() + 30 * 86400_000) });
  b.update(doc(A.db, `users/${aUid}`), { coupleId: deleteField() }); b.update(doc(A.db, `users/${bUid}`), { coupleId: deleteField() });
  await b.commit();
  r = await call(B, '/media/urls', { coupleId: cid, items: [{ url: locator }] });
  note('after unpair, /media/urls is refused -> 403', r.status === 403, `${r.status} ${JSON.stringify(r.json)}`);
} catch (e) {
  results.push({ name: 'UNEXPECTED FAILURE', ok: false, note: `${e?.code ?? ''} ${String(e?.message ?? e).slice(0, 200)}` });
} finally {
  for (const u of created.authUsers) { try { await deleteUser(u); } catch (e) { results.push({ name: 'cleanup: delete auth user', ok: false, note: `${e?.code}` }); } }
  for (const c of [A, B, C]) { try { await signOut(c.auth); } catch { /* gone */ } }
  if (manifestOut) writeFileSync(manifestOut, JSON.stringify({ users: created.users, couple: created.couple, invite: created.invite, leftoverPublicId: created.publicId }));
  for (const r of results) console.log(`${r.ok ? 'PASS' : 'FAIL'}  ${r.name}${r.note ? `  [${r.note}]` : ''}${r.info ? `\n        ${r.info}` : ''}`);
  const failed = results.filter((r) => !r.ok);
  console.log(`\n${results.length - failed.length}/${results.length} passed`);
  if (created.publicId) console.log(`NOTE: test media may remain in Cloudinary: ${created.publicId} (delete by tag couple-dev)`);
  exitCode = failed.length ? 1 : 0;
}
process.exit(exitCode);
