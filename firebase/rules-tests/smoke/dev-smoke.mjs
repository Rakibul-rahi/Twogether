// Smoke test of the real write patterns against the REAL dev Firebase project (Auth + Firestore + the
// deployed rules and indexes). It mirrors lib/features/*/data/*_repository.dart.
//
// DEV ONLY: refuses to run against any project other than couple-dev-j9ul6.
// Creates two throwaway users with random passwords (never printed) and deletes them at the end.
// Documents it creates are listed in the file given as argv[2] so they can be removed with the Firebase
// CLI (rules forbid client deletes of users/couples):  firebase firestore:delete <path> -r -f --project dev
import { readFileSync, writeFileSync } from 'node:fs';
import { randomBytes } from 'node:crypto';
import { initializeApp } from 'firebase/app';
import { createUserWithEmailAndPassword, deleteUser, getAuth, signOut } from 'firebase/auth';
import {
  Timestamp, addDoc, collection, deleteDoc, deleteField, doc, getDoc, getDocs, getFirestore, limit, orderBy, query,
  runTransaction, serverTimestamp, setDoc, updateDoc, where, writeBatch,
} from 'firebase/firestore';

const DEV_PROJECT = 'couple-dev-j9ul6';
const manifestPath = new URL('../../../lib/firebase_options_dev.dart', import.meta.url);
const src = readFileSync(manifestPath, 'utf8');
const android = src.slice(src.indexOf('FirebaseOptions android'), src.indexOf('FirebaseOptions ios'));
const field = (name) => android.match(new RegExp(`${name}: '([^']*)'`))[1];
const config = { apiKey: field('apiKey'), appId: field('appId'), projectId: field('projectId'), messagingSenderId: field('messagingSenderId') };
if (config.projectId !== DEV_PROJECT) throw new Error(`Refusing to run: ${config.projectId} is not the dev project`);

const manifestOut = process.argv[2];
const tag = randomBytes(4).toString('hex');
const results = [];
const created = { users: [], couple: null, invite: null, authUsers: [] };

async function check(name, expected, fn) {
  try {
    const value = await fn();
    results.push({ name, ok: expected === 'ok', note: expected === 'ok' ? '' : 'was allowed, expected denial' });
    return value;
  } catch (e) {
    const denied = e?.code === 'permission-denied';
    const ok = expected === 'denied' ? denied : false;
    results.push({ name, ok, note: ok ? '' : `${e?.code ?? 'error'}: ${String(e?.message ?? e).slice(0, 120)}` });
    return undefined;
  }
}

function client(label) {
  const app = initializeApp(config, `${label}-${tag}`);
  return { auth: getAuth(app), db: getFirestore(app) };
}

const A = client('alice');
const B = client('bob');
const G = client('guest'); // never signs in

async function signUp(c, name) {
  const password = randomBytes(18).toString('base64url'); // random, never printed or stored
  const email = `couple-smoke-${tag}-${name}@example.com`;
  const cred = await createUserWithEmailAndPassword(c.auth, email, password);
  created.authUsers.push(cred.user);
  created.users.push(cred.user.uid);
  // AuthRepository.signUp
  await setDoc(doc(c.db, `users/${cred.user.uid}`), {
    displayName: name, utcOffsetMinutes: 360, createdAt: serverTimestamp(), lastActiveAt: serverTimestamp(),
  });
  return cred.user.uid;
}

let exitCode = 0;
try {
  const aUid = await signUp(A, 'Alice');
  const bUid = await signUp(B, 'Bob');
  results.push({ name: 'Auth: Email/Password sign-up works; profile written (AuthRepository.signUp)', ok: true, note: '' });

  // ---- pairing (PairingRepository) ----------------------------------------------------------
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const code = Array.from(randomBytes(6), (b) => alphabet[b % alphabet.length]).join('');
  created.invite = code;
  const expires = Timestamp.fromMillis(Date.now() + 48 * 3600_000);
  await check('create invite with sealed letter (transaction)', 'ok', () =>
    runTransaction(A.db, async (tx) => {
      const inviteRef = doc(A.db, `invites/${code}`);
      if ((await tx.get(inviteRef)).exists()) throw new Error('taken');
      tx.set(inviteRef, { inviterUid: aUid, createdAt: serverTimestamp(), expiresAt: expires, hasLetter: true });
      tx.set(doc(A.db, `invites/${code}/sealed/letter`), { title: 'Open when you join', body: 'Welcome (smoke test)' });
      tx.update(doc(A.db, `users/${aUid}`), { inviteCode: code, inviteExpiresAt: expires, inviteHasLetter: true });
    }));
  await check('invites cannot be listed', 'denied', () => getDocs(collection(B.db, 'invites')));
  await check('guest cannot read an invite', 'denied', () => getDoc(doc(G.db, `invites/${code}`)));
  await check('inviter cannot join their own invite', 'denied', async () => {
    const c = doc(collection(A.db, 'couples'));
    const b = writeBatch(A.db);
    b.set(c, { members: [aUid, aUid], status: 'active', createdAt: serverTimestamp(), inviteCode: code });
    b.update(doc(A.db, `invites/${code}`), { usedBy: aUid, usedAt: serverTimestamp(), coupleId: c.id });
    await b.commit();
  });

  const coupleRef = doc(collection(B.db, 'couples'));
  created.couple = coupleRef.id;
  const cid = coupleRef.id;
  await check('join with the code: creates couple, uses invite, sets both coupleIds (transaction)', 'ok', () =>
    runTransaction(B.db, async (tx) => {
      const inviteRef = doc(B.db, `invites/${code}`);
      const meRef = doc(B.db, `users/${bUid}`);
      const invite = await tx.get(inviteRef);
      await tx.get(meRef);
      const paired = { coupleId: cid, inviteCode: deleteField(), inviteExpiresAt: deleteField(), inviteHasLetter: deleteField() };
      tx.set(coupleRef, { members: [invite.data().inviterUid, bUid], status: 'active', createdAt: serverTimestamp(), inviteCode: code });
      tx.update(inviteRef, { usedBy: bUid, usedAt: serverTimestamp(), coupleId: cid });
      tx.update(doc(B.db, `users/${aUid}`), paired);
      tx.update(meRef, paired);
    }));
  await check('the used code cannot be used again', 'denied', async () => {
    const c = doc(collection(B.db, 'couples'));
    const b = writeBatch(B.db);
    b.set(c, { members: [aUid, bUid], status: 'active', createdAt: serverTimestamp(), inviteCode: code });
    b.update(doc(B.db, `invites/${code}`), { usedBy: bUid, usedAt: serverTimestamp(), coupleId: c.id });
    await b.commit();
  });
  await check('joiner reads the sealed invite letter', 'ok', () => getDoc(doc(B.db, `invites/${code}/sealed/letter`)));
  await check('joiner claims the sealed letter into the couple (batch)', 'ok', async () => {
    const sealed = (await getDoc(doc(B.db, `invites/${code}/sealed/letter`))).data();
    const b = writeBatch(B.db);
    b.set(doc(B.db, `couples/${cid}/letters/${code}`), {
      authorId: aUid, recipientId: bUid, title: sealed.title, unlockType: 'mood', unlockAt: null, status: 'sealed',
      fromInvite: true, createdAt: serverTimestamp(),
    });
    b.set(doc(B.db, `couples/${cid}/letterContents/${code}`), { authorId: aUid, body: sealed.body });
    await b.commit();
  });
  await check('partner reads partner profile; guest cannot', 'ok', () => getDoc(doc(B.db, `users/${aUid}`)));
  await check('guest cannot read the couple', 'denied', () => getDoc(doc(G.db, `couples/${cid}`)));
  await check("partner cannot edit the other's profile", 'denied', () => updateDoc(doc(B.db, `users/${aUid}`), { displayName: 'hacked' }));

  // ---- profile / presence / devices ---------------------------------------------------------
  await check('profile edits and presence heartbeat', 'ok', async () => {
    await updateDoc(doc(A.db, `users/${aUid}`), { displayName: 'Alice S', sleepStartMinutes: 1380, sleepEndMinutes: 420 });
    await setDoc(doc(A.db, `users/${aUid}`), { utcOffsetMinutes: 330, lastActiveAt: serverTimestamp() }, { merge: true });
  });
  await check('register this device (users/{uid}/devices/{token})', 'ok', () =>
    setDoc(doc(A.db, `users/${aUid}/devices/smokeToken${tag}`), { token: `smokeToken${tag}`, platform: 'android', updatedAt: serverTimestamp() }));
  await check("partner cannot read the other's devices", 'denied', () => getDoc(doc(B.db, `users/${aUid}/devices/smokeToken${tag}`)));
  await check('tokens can no longer be written to the profile', 'denied', () => updateDoc(doc(A.db, `users/${aUid}`), { fcmTokens: ['x'] }));
  await check('sign-out removes this device', 'ok', () => deleteDoc(doc(A.db, `users/${aUid}/devices/smokeToken${tag}`)));

  // ---- moments + the deployed indexes ---------------------------------------------------------
  const today = new Date().toISOString().slice(0, 10);
  const momentRef = doc(collection(A.db, `couples/${cid}/moments`));
  await check('create a moment with a Cloudinary-shaped URL', 'ok', () => setDoc(momentRef, {
    authorId: aUid, type: 'photo', storagePath: `couples/${cid}/moments/${momentRef.id}/media`,
    mediaUrl: `https://res.cloudinary.com/demo/image/upload/v1/couples/${cid}/moments/${momentRef.id}/media.jpg`,
    caption: null, localDateKey: today, localMinutes: 600, reactions: {}, createdAt: serverTimestamp(),
  }));
  await check('a moment pointing at a foreign URL is refused', 'denied', () => {
    const r = doc(collection(A.db, `couples/${cid}/moments`));
    return setDoc(r, {
      authorId: aUid, type: 'photo', storagePath: `couples/${cid}/moments/${r.id}/media`, mediaUrl: 'https://evil.example/x.jpg',
      caption: null, localDateKey: today, localMinutes: 1, reactions: {}, createdAt: serverTimestamp(),
    });
  });
  const bobsMoment = doc(B.db, `couples/${cid}/moments/${momentRef.id}`); // Bob's own connection
  await check('partner reacts to the moment', 'ok', () => updateDoc(bobsMoment, { [`reactions.${bUid}`]: '❤️' }));
  await check("partner cannot react as someone else", 'denied', () => updateDoc(bobsMoment, { [`reactions.${aUid}`]: '😍' }));
  await check("partner cannot edit the author's caption", 'denied', () => updateDoc(bobsMoment, { caption: 'hijack' }));
  await check('author can edit their caption', 'ok', () => updateDoc(momentRef, { caption: 'hello' }));
  await check('Home query: latest moment by author (needs the composite index)', 'ok', async () => {
    const s = await getDocs(query(collection(B.db, `couples/${cid}/moments`), where('authorId', '==', aUid), orderBy('createdAt', 'desc'), limit(1)));
    if (s.size !== 1) throw new Error(`expected 1 moment, got ${s.size}`);
  });
  await check("Our Day query: today's moments", 'ok', async () => {
    const s = await getDocs(query(collection(B.db, `couples/${cid}/moments`), where('localDateKey', '==', today)));
    if (s.size !== 1) throw new Error(`expected 1 moment, got ${s.size}`);
  });

  // ---- letters --------------------------------------------------------------------------------
  const writeLetter = (id, over) => {
    const b = writeBatch(A.db);
    b.set(doc(A.db, `couples/${cid}/letters/${id}`), {
      authorId: aUid, recipientId: bUid, title: 'Open when you miss me', unlockType: 'mood', unlockAt: null, status: 'sealed',
      createdAt: serverTimestamp(), ...over,
    });
    b.set(doc(A.db, `couples/${cid}/letterContents/${id}`), { authorId: aUid, body: 'Secret words' });
    return b.commit();
  };
  await check('write a mood letter (envelope + body, batch)', 'ok', () => writeLetter('moodLetter', {}));
  await check('recipient cannot read the body while sealed', 'denied', () => getDoc(doc(B.db, `couples/${cid}/letterContents/moodLetter`)));
  await check('recipient opens a mood letter', 'ok', () => updateDoc(doc(B.db, `couples/${cid}/letters/moodLetter`), { status: 'opened', openedAt: serverTimestamp() }));
  await check('recipient reads the body once opened', 'ok', () => getDoc(doc(B.db, `couples/${cid}/letterContents/moodLetter`)));
  await check('author cannot rewrite the body of a delivered letter', 'denied', async () => {
    await deleteDoc(doc(A.db, `couples/${cid}/letterContents/moodLetter`));
  });
  await check('write a date letter for the future', 'ok', () => writeLetter('dateLetter', { unlockType: 'date', unlockAt: Timestamp.fromMillis(Date.now() + 7 * 86400_000) }));
  await check('recipient cannot open a date letter early', 'denied', () => updateDoc(doc(B.db, `couples/${cid}/letters/dateLetter`), { status: 'opened', openedAt: serverTimestamp() }));

  // ---- daily question (QuestionsRepository.submitAnswer) ----------------------------------------
  const answer = (c, uid, text, first) => runTransaction(c.db, async (tx) => {
    const q = doc(c.db, `couples/${cid}/questions/${today}`);
    const snap = await tx.get(q);
    const answeredBy = snap.exists() ? snap.data().answeredBy : [];
    const next = [...answeredBy, uid];
    if (snap.exists()) tx.update(q, { answeredBy: next, revealed: next.length >= 2 });
    else tx.set(q, { text: 'Smoke question?', answeredBy: next, revealed: false, createdAt: serverTimestamp() });
    tx.set(doc(c.db, `couples/${cid}/questions/${today}/answers/${uid}`), { text, createdAt: serverTimestamp() });
  });
  await check('first answer creates the question', 'ok', () => answer(A, aUid, 'alice answer'));
  await check("partner cannot read the answer before answering", 'denied', () => getDoc(doc(B.db, `couples/${cid}/questions/${today}/answers/${aUid}`)));
  await check('an empty answer is refused', 'denied', () => runTransaction(B.db, async (tx) => {
    const q = doc(B.db, `couples/${cid}/questions/${today}`);
    await tx.get(q);
    tx.update(q, { answeredBy: [aUid, bUid], revealed: true });
    tx.set(doc(B.db, `couples/${cid}/questions/${today}/answers/${bUid}`), { text: '', createdAt: serverTimestamp() });
  }));
  await check('second answer reveals', 'ok', () => answer(B, bUid, 'bob answer'));
  await check("partner's answer readable after answering (both ways)", 'ok', async () => {
    await getDoc(doc(B.db, `couples/${cid}/questions/${today}/answers/${aUid}`));
    await getDoc(doc(A.db, `couples/${cid}/questions/${today}/answers/${bUid}`));
  });

  // ---- taps, dates ------------------------------------------------------------------------------
  await check('thinking-of-you tap', 'ok', () => addDoc(collection(A.db, `couples/${cid}/taps`), { fromUid: aUid, createdAt: serverTimestamp() }));
  await check('set next visit and anniversary', 'ok', async () => {
    await updateDoc(doc(A.db, `couples/${cid}`), { nextVisitAt: Timestamp.fromMillis(Date.now() + 30 * 86400_000) });
    await updateDoc(doc(B.db, `couples/${cid}`), { relationshipStart: Timestamp.fromMillis(Date.now() - 365 * 86400_000) });
  });

  // ---- unpair (PairingRepository.unpair), then access ends immediately ---------------------------
  await check('unpair: end the couple and clear both coupleIds (batch)', 'ok', async () => {
    const b = writeBatch(A.db);
    b.update(doc(A.db, `couples/${cid}`), { status: 'ended', endedBy: aUid, endedAt: serverTimestamp(), purgeAfter: Timestamp.fromMillis(Date.now() + 30 * 86400_000) });
    b.update(doc(A.db, `users/${aUid}`), { coupleId: deleteField() });
    b.update(doc(A.db, `users/${bUid}`), { coupleId: deleteField() });
    await b.commit();
  });
  await check('after unpair the former member cannot read the couple', 'denied', () => getDoc(doc(B.db, `couples/${cid}`)));
  await check('after unpair shared data is unreadable', 'denied', () => getDocs(collection(B.db, `couples/${cid}/moments`)));
  await check('after unpair the partner profile is no longer readable', 'denied', () => getDoc(doc(B.db, `users/${aUid}`)));
} catch (e) {
  results.push({ name: 'UNEXPECTED FAILURE', ok: false, note: `${e?.code ?? ''} ${String(e?.message ?? e).slice(0, 200)}` });
} finally {
  // Always remove the throwaway accounts.
  for (const user of created.authUsers) {
    try { await deleteUser(user); } catch (e) { results.push({ name: 'cleanup: delete auth user', ok: false, note: `${e?.code}` }); }
  }
  for (const c of [A, B]) { try { await signOut(c.auth); } catch { /* already gone */ } }
  if (manifestOut) writeFileSync(manifestOut, JSON.stringify({ users: created.users, couple: created.couple, invite: created.invite }));
  const failed = results.filter((r) => !r.ok);
  for (const r of results) console.log(`${r.ok ? 'PASS' : 'FAIL'}  ${r.name}${r.note ? `  [${r.note}]` : ''}`);
  console.log(`\n${results.length - failed.length}/${results.length} passed`);
  exitCode = failed.length ? 1 : 0;
}
process.exit(exitCode);
