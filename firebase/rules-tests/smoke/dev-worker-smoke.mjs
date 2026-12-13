// End-to-end check of the DEPLOYED DEV Worker with the real dev Firebase project, Cloudinary and FCM.
// Usage: node smoke/dev-worker-smoke.mjs <worker url> <manifest out>
//
// DEV ONLY: refuses any project other than couple-dev-j9ul6 and any Worker URL that is not couple-worker-dev.
// Creates three throwaway users (random passwords, never printed), uploads ONE 1x1 test image to the shared
// Cloudinary cloud (tagged couple-dev by the Worker) and deletes it again through the Worker.
// It cannot delete documents (rules forbid it): the manifest lists what to remove with the Firebase CLI.
import { readFileSync, writeFileSync } from 'node:fs';
import { randomBytes } from 'node:crypto';
import { initializeApp } from 'firebase/app';
import { createUserWithEmailAndPassword, deleteUser, getAuth, signOut } from 'firebase/auth';
import {
  Timestamp, addDoc, collection, deleteDoc, deleteField, doc, getDoc, getFirestore, runTransaction, serverTimestamp, setDoc, writeBatch,
} from 'firebase/firestore';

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
const created = { users: [], couple: null, invite: null, invite2: null, publicId: null, authUsers: [] };
const note = (name, ok, extra = '') => results.push({ name, ok, note: ok ? '' : extra });
const info = (name, extra) => results.push({ name, ok: true, note: '', info: extra });

const client = (label) => { const app = initializeApp(config, `${label}-${tag}`); return { auth: getAuth(app), db: getFirestore(app) }; };
const A = client('alice'), B = client('bob'), C = client('carol');

async function signUp(c, name) {
  const cred = await createUserWithEmailAndPassword(c.auth, `couple-worker-smoke-${tag}-${name}@example.com`, randomBytes(18).toString('base64url'));
  created.authUsers.push(cred.user); created.users.push(cred.user.uid);
  await setDoc(doc(c.db, `users/${cred.user.uid}`), { displayName: name, utcOffsetMinutes: 0, createdAt: serverTimestamp(), lastActiveAt: serverTimestamp() });
  return cred.user.uid;
}
async function call(c, path, body, { token } = {}) {
  const t = token === undefined ? await c.auth.currentUser.getIdToken() : token;
  const res = await fetch(`${workerUrl}${path}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json', ...(t ? { Authorization: `Bearer ${t}` } : {}) }, body: JSON.stringify(body),
  });
  let json = null; try { json = await res.json(); } catch { /* not json */ }
  return { status: res.status, json };
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=', 'base64');

let exitCode = 0;
try {
  const aUid = await signUp(A, 'Alice'), bUid = await signUp(B, 'Bob'), cUid = await signUp(C, 'Carol');
  note('three throwaway users signed up', true);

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

  // ---- authentication and authorization on the live Worker ----
  let r = await call(A, '/notify', { coupleId: cid, event: 'paired' }, { token: null });
  note('no token -> 401', r.status === 401, `${r.status}`);
  r = await call(A, '/notify', { coupleId: cid, event: 'paired' }, { token: 'x.y.z' });
  note('forged token -> 401', r.status === 401, `${r.status}`);
  r = await call(C, '/media/sign', { coupleId: cid, momentId: 'm1', type: 'photo' });
  note('a signed-in outsider cannot sign uploads for this couple -> 403', r.status === 403, `${r.status} ${JSON.stringify(r.json)}`);
  r = await call(C, '/notify', { coupleId: cid, event: 'paired' });
  note('a signed-in outsider cannot trigger pushes -> 403', r.status === 403, `${r.status}`);
  r = await call(A, '/notify', { coupleId: `${cid}/taps/x`, event: 'paired' });
  note('a path-walking coupleId is refused -> 400', r.status === 400, `${r.status}`);

  // ---- real upload through the Worker's signature to Cloudinary ----
  const momentRef = doc(collection(A.db, `couples/${cid}/moments`));
  const momentId = momentRef.id;
  r = await call(A, '/media/sign', { coupleId: cid, momentId, type: 'photo' });
  const ok = r.status === 200 && r.json?.fields?.public_id === `couples/${cid}/moments/${momentId}/media`;
  note('/media/sign returns a signature for the fixed public id', ok, `${r.status} ${JSON.stringify(r.json)?.slice(0, 120)}`);
  note('the dev signature carries the couple-dev tag', r.json?.fields?.tags === 'couple-dev', `tags=${r.json?.fields?.tags}`);
  note('the signature response never contains the API secret', !JSON.stringify(r.json).match(/secret/i) && Object.keys(r.json?.fields ?? {}).every((k) => k !== 'api_secret'), 'found something secret-like');
  let secureUrl = null;
  if (ok) {
    created.publicId = r.json.fields.public_id;
    const form = new FormData();
    for (const [k, v] of Object.entries(r.json.fields)) form.append(k, v);
    form.append('file', new Blob([PNG], { type: 'image/png' }), 'smoke.png');
    const up = await fetch(r.json.uploadUrl, { method: 'POST', body: form });
    const upJson = await up.json().catch(() => ({}));
    note('Cloudinary accepts the Worker-signed upload', up.status === 200 && !!upJson.secure_url, `${up.status} ${JSON.stringify(upJson).slice(0, 160)}`);
    secureUrl = upJson.secure_url ?? null;
    if (secureUrl) {
      note('upload landed in the configured cloud', secureUrl.includes('/ddb4m0rqx/'), 'unexpected cloud');
      note('Cloudinary recorded the couple-dev tag', Array.isArray(upJson.tags) && upJson.tags.includes('couple-dev'), `tags=${JSON.stringify(upJson.tags)}`);
      info('the real secure_url shape (for the Firestore media-URL rule)', secureUrl.replace(cid, '<cid>').replace(momentId, '<momentId>'));
    }
  }

  // ---- the REAL Cloudinary URL against the Firestore rule (never tested before) ----
  if (secureUrl) {
    try {
      await setDoc(momentRef, {
        authorId: aUid, type: 'photo', storagePath: `couples/${cid}/moments/${momentId}/media`, mediaUrl: secureUrl, caption: null,
        localDateKey: new Date().toISOString().slice(0, 10), localMinutes: 1, reactions: {}, createdAt: serverTimestamp(),
      });
      note('Firestore accepts a moment holding the REAL Cloudinary secure_url', true);
    } catch (e) { note('Firestore accepts a moment holding the REAL Cloudinary secure_url', false, `${e.code}`); }
    r = await call(A, '/notify', { coupleId: cid, event: 'moment', id: momentId });
    note('/notify moment (author) -> 200', r.status === 200, `${r.status} ${JSON.stringify(r.json)}`);
    r = await call(B, '/media/delete', { coupleId: cid, momentId });
    note("the partner cannot delete the author's media -> 403", r.status === 403, `${r.status}`);
  }

  // ---- shared albums + timeline: real signed upload, real URL against the rules, either partner deletes ----
  {
    const albumRef = doc(collection(A.db, `couples/${cid}/albums`));
    const photoRef = doc(collection(A.db, `couples/${cid}/albums/${albumRef.id}/photos`));
    r = await call(C, '/media/sign', { coupleId: cid, albumId: albumRef.id, photoId: photoRef.id });
    note('album: an outsider cannot sign an album upload -> 403', r.status === 403, `${r.status}`);
    r = await call(A, '/media/sign', { coupleId: cid, albumId: '../x', photoId: photoRef.id });
    note('album: a path-walking albumId is refused -> 400', r.status === 400, `${r.status}`);
    r = await call(A, '/media/sign', { coupleId: cid, albumId: albumRef.id, photoId: photoRef.id, type: 'video' });
    const expectedId = `couples/${cid}/albums/${albumRef.id}/${photoRef.id}`;
    note('album: /media/sign returns the fixed album path, image upload, dev tag', r.status === 200 && r.json?.fields?.public_id === expectedId
      && r.json?.uploadUrl?.includes('/image/upload') && r.json?.fields?.tags === 'couple-dev', `${r.status} ${JSON.stringify(r.json)?.slice(0, 140)}`);
    if (r.status === 200) {
      const form = new FormData();
      for (const [k, v] of Object.entries(r.json.fields)) form.append(k, v);
      form.append('file', new Blob([PNG], { type: 'image/png' }), 'smoke.png');
      const up = await fetch(r.json.uploadUrl, { method: 'POST', body: form });
      const upJson = await up.json().catch(() => ({}));
      note('album: Cloudinary accepts the signed album upload', up.status === 200 && !!upJson.secure_url, `${up.status} ${JSON.stringify(upJson).slice(0, 140)}`);
      if (upJson.secure_url) {
        created.publicId = expectedId;
        try {
          await setDoc(albumRef, { name: 'Smoke album', createdBy: aUid, createdAt: serverTimestamp() });
          await setDoc(photoRef, { authorId: aUid, mediaPath: expectedId, mediaUrl: upJson.secure_url, caption: 'hello', createdAt: serverTimestamp() });
          note('album: Firestore accepts an album and a photo holding the REAL Cloudinary URL', true);
        } catch (e) { note('album: Firestore accepts an album and a photo holding the REAL Cloudinary URL', false, `${e.code}`); }
        try {
          await addDoc(collection(A.db, `couples/${cid}/milestones`), { title: 'Smoke milestone', date: Timestamp.fromDate(new Date('2024-02-14')), note: null, photoUrl: upJson.secure_url, createdBy: aUid, createdAt: serverTimestamp() });
          note('timeline: Firestore accepts a milestone with that photo', true);
        } catch (e) { note('timeline: Firestore accepts a milestone with that photo', false, `${e.code}`); }
        let seen = false; try { seen = (await getDoc(doc(B.db, `couples/${cid}/albums/${albumRef.id}/photos/${photoRef.id}`))).exists(); } catch { /* denied */ }
        note('album: the partner can read the photo', seen, 'not readable');
        let outsider = true; try { await getDoc(doc(C.db, `couples/${cid}/albums/${albumRef.id}`)); } catch { outsider = false; }
        note('album: an outsider cannot read the album', !outsider, 'outsider could read');
        r = await call(C, '/media/delete', { coupleId: cid, albumId: albumRef.id, photoId: photoRef.id });
        note('album: an outsider cannot delete the media -> 403', r.status === 403, `${r.status}`);
        r = await call(B, '/media/delete', { coupleId: cid, albumId: albumRef.id, photoId: photoRef.id });
        note("album: the partner CAN delete the other's album media -> 200", r.status === 200, `${r.status} ${JSON.stringify(r.json)}`);
        if (r.status === 200) created.publicId = null;
        try {
          await deleteDoc(doc(B.db, `couples/${cid}/albums/${albumRef.id}/photos/${photoRef.id}`));
          await deleteDoc(doc(B.db, `couples/${cid}/albums/${albumRef.id}`));
          note('album: the partner can delete the photo and the album documents', true);
        } catch (e) { note('album: the partner can delete the photo and the album documents', false, `${e.code}`); }
      }
    }
  }

  // ---- doodles: signed into the caller's own folder, real URL against the rules, partner reads, push, cleanup ----
  {
    const doodleId = randomBytes(8).toString('hex');
    const expectedId = `couples/${cid}/doodles/${aUid}/${doodleId}`;
    r = await call(A, '/media/sign', { coupleId: cid, doodleId: 'bad/id' });
    note('doodle: a path-walking doodleId is refused -> 400', r.status === 400, `${r.status}`);
    r = await call(C, '/media/sign', { coupleId: cid, doodleId });
    note('doodle: an outsider cannot sign -> 403', r.status === 403, `${r.status}`);
    r = await call(B, '/media/sign', { coupleId: cid, doodleId, userId: aUid });
    note("doodle: the partner can only sign into THEIR OWN folder (the body cannot name another user)", r.status === 200 && r.json?.fields?.public_id === `couples/${cid}/doodles/${bUid}/${doodleId}`, `${r.status} ${JSON.stringify(r.json)?.slice(0, 120)}`);
    r = await call(A, '/media/sign', { coupleId: cid, doodleId });
    note('doodle: /media/sign returns the caller-folder path, image, dev tag', r.status === 200 && r.json?.fields?.public_id === expectedId && r.json?.fields?.tags === 'couple-dev', `${r.status} ${JSON.stringify(r.json)?.slice(0, 120)}`);
    if (r.status === 200) {
      const form = new FormData();
      for (const [k, v] of Object.entries(r.json.fields)) form.append(k, v);
      form.append('file', new Blob([PNG], { type: 'image/png' }), 'doodle.png');
      const up = await fetch(r.json.uploadUrl, { method: 'POST', body: form });
      const upJson = await up.json().catch(() => ({}));
      note('doodle: Cloudinary accepts the signed upload', up.status === 200 && !!upJson.secure_url, `${up.status} ${JSON.stringify(upJson).slice(0, 120)}`);
      if (upJson.secure_url) {
        created.publicId = expectedId;
        try {
          await setDoc(doc(A.db, `couples/${cid}/doodles/${aUid}`), { authorId: aUid, mediaPath: expectedId, mediaUrl: upJson.secure_url, caption: 'smoke', createdAt: serverTimestamp() });
          note('doodle: Firestore accepts the doodle holding the REAL Cloudinary URL', true);
        } catch (e) { note('doodle: Firestore accepts the doodle holding the REAL Cloudinary URL', false, `${e.code}`); }
        let seen = false; try { seen = (await getDoc(doc(B.db, `couples/${cid}/doodles/${aUid}`))).data()?.caption === 'smoke'; } catch { /* denied */ }
        note('doodle: the partner can read it (what their widget shows)', seen, 'not readable');
        let wrote = true; try { await setDoc(doc(B.db, `couples/${cid}/doodles/${aUid}`), { authorId: bUid, mediaPath: expectedId, mediaUrl: upJson.secure_url, caption: 'x', createdAt: serverTimestamp() }); } catch { wrote = false; }
        note("doodle: the partner cannot overwrite the sender's doodle", !wrote, 'partner could write');
        r = await call(A, '/notify', { coupleId: cid, event: 'doodle', id: aUid });
        note('doodle: /notify doodle (author) -> 200', r.status === 200, `${r.status} ${JSON.stringify(r.json)}`);
        r = await call(B, '/notify', { coupleId: cid, event: 'doodle', id: aUid });
        note("doodle: the partner cannot trigger a push for the other's doodle -> 403", r.status === 403, `${r.status}`);
        r = await call(B, '/media/delete', { coupleId: cid, doodle: true });
        note("doodle: the partner's delete only touches THEIR doodle (none) and leaves the sender's media", r.status === 200, `${r.status}`);
        r = await call(A, '/media/delete', { coupleId: cid, doodle: true });
        note('doodle: the sender removes their media via the Worker -> 200', r.status === 200, `${r.status} ${JSON.stringify(r.json)}`);
        if (r.status === 200) created.publicId = null;
        try { await deleteDoc(doc(A.db, `couples/${cid}/doodles/${aUid}`)); note('doodle: the sender can delete the document', true); } catch (e) { note('doodle: the sender can delete the document', false, `${e.code}`); }
      }
    }
  }

  // ---- push path: FCM with a fake token; the Worker must prune it ----
  const fakeToken = `fakeSmokeToken${tag}:APA91b${randomBytes(40).toString('base64url')}`;
  await setDoc(doc(B.db, `users/${bUid}/devices/${fakeToken}`), { token: fakeToken, platform: 'android', updatedAt: serverTimestamp() });
  const tapRef = await addDoc(collection(A.db, `couples/${cid}/taps`), { fromUid: aUid, createdAt: serverTimestamp() });
  r = await call(B, '/notify', { coupleId: cid, event: 'tap', id: tapRef.id });
  note("the partner cannot send a push for someone else's tap -> 403", r.status === 403, `${r.status}`);
  r = await call(A, '/notify', { coupleId: cid, event: 'tap', id: tapRef.id });
  note('/notify tap (author) -> 200', r.status === 200, `${r.status} ${JSON.stringify(r.json)}`);
  let pruned = false;
  for (let i = 0; i < 8 && !pruned; i++) { await sleep(750); pruned = !(await getDoc(doc(B.db, `users/${bUid}/devices/${fakeToken}`))).exists(); }
  note('FCM rejected the fake token and the Worker pruned its device document (proves service-account auth, FCM v1 and device pruning)', pruned, 'device doc still exists: FCM may be disabled/unauthorised for the service account');

  // ---- clean up the test media through the Worker, then end the couple ----
  if (secureUrl) {
    r = await call(A, '/media/delete', { coupleId: cid, momentId });
    note('/media/delete removes the media (author) -> 200', r.status === 200, `${r.status} ${JSON.stringify(r.json)}`);
    if (r.status === 200) created.publicId = null; // removed
  }
  const b = writeBatch(A.db);
  b.update(doc(A.db, `couples/${cid}`), { status: 'ended', endedBy: aUid, endedAt: serverTimestamp(), purgeAfter: Timestamp.fromMillis(Date.now() + 30 * 86400_000) });
  b.update(doc(A.db, `users/${aUid}`), { coupleId: deleteField() }); b.update(doc(A.db, `users/${bUid}`), { coupleId: deleteField() });
  await b.commit();
  r = await call(A, '/media/sign', { coupleId: cid, momentId: 'late', type: 'photo' });
  note('after unpair, signing uploads is refused -> 403', r.status === 403, `${r.status} ${JSON.stringify(r.json)}`);

  // ---- reconnecting: the same two people connect again within the 30 days ----
  const code2 = Array.from(randomBytes(6), (b) => alphabet[b % alphabet.length]).join('');
  created.invite2 = code2;
  await runTransaction(A.db, async (tx) => {
    tx.set(doc(A.db, `invites/${code2}`), { inviterUid: aUid, createdAt: serverTimestamp(), expiresAt: exp, hasLetter: false });
    tx.update(doc(A.db, `users/${aUid}`), { inviteCode: code2, inviteExpiresAt: exp, inviteHasLetter: false });
  });
  r = await call(C, '/couple/reconnect', { code: code2 });
  note('a stranger entering the code does NOT reconnect to the old space', r.status === 200 && r.json?.reconnected === false, `${r.status} ${JSON.stringify(r.json)}`);
  r = await call(B, '/couple/reconnect', { code: 'abc234' });
  note('a malformed code is "nothing to restore" (the app shows its usual message)', r.status === 200 && r.json?.reconnected === false, `${r.status} ${JSON.stringify(r.json)}`);
  r = await call(A, '/couple/reconnect', { code: code2 });
  note('the code owner cannot reconnect with their own code', r.status === 200 && r.json?.reconnected === false, `${r.status} ${JSON.stringify(r.json)}`);
  r = await call(B, '/couple/reconnect', { code: code2 });
  note('the same two people DO reconnect, to the same couple id', r.status === 200 && r.json?.reconnected === true && r.json?.coupleId === cid, `${r.status} ${JSON.stringify(r.json)}`);
  const couple = (await getDoc(doc(B.db, `couples/${cid}`)));
  note('the old couple is readable and active again, with no unpair bookkeeping', couple.exists() && couple.data().status === 'active' && !('endedAt' in couple.data()) && !('purgeAfter' in couple.data()), JSON.stringify(couple.data()));
  const meA = (await getDoc(doc(A.db, `users/${aUid}`))).data(), meB = (await getDoc(doc(B.db, `users/${bUid}`))).data();
  note('both profiles point at the old couple again; the invite fields are gone', meA.coupleId === cid && meB.coupleId === cid && !('inviteCode' in meA), JSON.stringify({ a: meA.coupleId, b: meB.coupleId }));
  let oldMoment = false;
  try { oldMoment = (await getDoc(doc(B.db, `couples/${cid}/moments/${momentId}`))).exists(); } catch { /* denied */ }
  note('the old shared moment is back', oldMoment, 'moment not readable');
  r = await call(B, '/couple/reconnect', { code: code2 });
  note('the code cannot be used a second time', r.status === 200 && r.json?.reconnected === false, `${r.status} ${JSON.stringify(r.json)}`);
  r = await call(A, '/media/sign', { coupleId: cid, momentId: 'again', type: 'photo' });
  note('uploads work again after reconnecting', r.status === 200, `${r.status} ${JSON.stringify(r.json)}`);
} catch (e) {
  results.push({ name: 'UNEXPECTED FAILURE', ok: false, note: `${e?.code ?? ''} ${String(e?.message ?? e).slice(0, 200)}` });
} finally {
  for (const u of created.authUsers) { try { await deleteUser(u); } catch (e) { results.push({ name: 'cleanup: delete auth user', ok: false, note: `${e?.code}` }); } }
  for (const c of [A, B, C]) { try { await signOut(c.auth); } catch { /* gone */ } }
  if (manifestOut) writeFileSync(manifestOut, JSON.stringify({ users: created.users, couple: created.couple, invite: created.invite, invite2: created.invite2, leftoverPublicId: created.publicId }));
  for (const r of results) console.log(`${r.ok ? 'PASS' : 'FAIL'}  ${r.name}${r.note ? `  [${r.note}]` : ''}${r.info ? `\n        ${r.info}` : ''}`);
  const failed = results.filter((r) => !r.ok);
  console.log(`\n${results.length - failed.length}/${results.length} passed`);
  if (created.publicId) console.log(`NOTE: test media may remain in Cloudinary: ${created.publicId} (delete by tag couple-dev)`);
  exitCode = failed.length ? 1 : 0;
}
process.exit(exitCode);
