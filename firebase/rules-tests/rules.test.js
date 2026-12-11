// Firestore security-rules tests. Run: `firebase emulators:exec --only firestore "npm test"` (from /firebase/rules-tests
// with the repo-root firebase.json), or see docs/TESTING_STRATEGY.md.
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  Timestamp, deleteDoc, deleteField, doc, getDoc, getDocs, collection, serverTimestamp, setDoc,
  updateDoc, writeBatch,
} from 'firebase/firestore';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';

const rules = readFileSync(process.env.RULES_PATH ?? new URL('../firestore.rules', import.meta.url), 'utf8');
const [host, port] = (process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080').split(':');

let env;
before(async () => {
  env = await initializeTestEnvironment({ projectId: 'rules-test', firestore: { rules, host, port: Number(port) } });
});
after(async () => env.cleanup());

const hours = (n) => Timestamp.fromMillis(Date.now() + n * 3600_000);
const db = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

/** Seed with rules disabled: alice + bob paired in couple c1; carol and dave unpaired. */
async function seed(extra) {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const a = ctx.firestore();
    await setDoc(doc(a, 'users/alice'), { displayName: 'Alice', coupleId: 'c1', fcmTokens: ['tok'], utcOffsetMinutes: 0 });
    await setDoc(doc(a, 'users/bob'), { displayName: 'Bob', coupleId: 'c1', utcOffsetMinutes: 0 });
    await setDoc(doc(a, 'users/carol'), { displayName: 'Carol', utcOffsetMinutes: 0 });
    await setDoc(doc(a, 'users/dave'), { displayName: 'Dave', utcOffsetMinutes: 0 });
    await setDoc(doc(a, 'couples/c1'), { members: ['alice', 'bob'], status: 'active', createdAt: Timestamp.now(), inviteCode: 'OLD234' });
    if (extra) await extra(a);
  });
}

describe('users', () => {
  beforeEach(() => seed());
  it('owner and partner can read, strangers and guests cannot', async () => {
    await assertSucceeds(getDoc(doc(db('alice'), 'users/alice')));
    await assertSucceeds(getDoc(doc(db('bob'), 'users/alice')));
    await assertFails(getDoc(doc(db('carol'), 'users/alice')));
    await assertFails(getDoc(doc(anon(), 'users/alice')));
  });
  it('owner can edit profile but not coupleId', async () => {
    await assertSucceeds(updateDoc(doc(db('alice'), 'users/alice'), { displayName: 'Ali' }));
    await assertFails(updateDoc(doc(db('alice'), 'users/alice'), { coupleId: 'other' }));
    await assertFails(updateDoc(doc(db('carol'), 'users/carol'), { coupleId: 'c1' }));
  });
  it("others cannot edit or delete a user", async () => {
    await assertFails(updateDoc(doc(db('bob'), 'users/alice'), { displayName: 'x' }));
    await assertFails(deleteDoc(doc(db('alice'), 'users/alice')));
  });
  it('sign-up creates own doc without coupleId only', async () => {
    await assertSucceeds(setDoc(doc(db('erin'), 'users/erin'), { displayName: 'Erin' }));
    await assertFails(setDoc(doc(db('frank'), 'users/frank'), { displayName: 'F', coupleId: 'c1' }));
    await assertFails(setDoc(doc(db('erin'), 'users/gina'), { displayName: 'G' }));
  });
});

describe('invites', () => {
  beforeEach(() => seed());
  const invite = (extra = {}) => ({
    inviterUid: 'carol', createdAt: serverTimestamp(), expiresAt: hours(48), hasLetter: false, ...extra,
  });
  it('unpaired user can create a valid invite; anyone signed in can get but never list', async () => {
    await assertSucceeds(setDoc(doc(db('carol'), 'invites/ABC234'), invite()));
    await assertSucceeds(getDoc(doc(db('dave'), 'invites/ABC234')));
    await assertFails(getDocs(collection(db('dave'), 'invites')));
    await assertFails(getDoc(doc(anon(), 'invites/ABC234')));
  });
  it('rejects bad codes, foreign inviter, long TTL, and paired inviters', async () => {
    await assertFails(setDoc(doc(db('carol'), 'invites/abc234'), invite()));
    await assertFails(setDoc(doc(db('carol'), 'invites/ABC10O'), invite()));
    await assertFails(setDoc(doc(db('carol'), 'invites/ABC234'), invite({ inviterUid: 'dave' })));
    await assertFails(setDoc(doc(db('carol'), 'invites/ABC234'), invite({ expiresAt: hours(72) })));
    await assertFails(setDoc(doc(db('carol'), 'invites/ABC234'), invite({ extra: 1 })));
    await assertFails(setDoc(doc(db('alice'), 'invites/ABC234'), invite({ inviterUid: 'alice' })));
  });
  it('only the unused invite owner can delete it', async () => {
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'invites/ABC234'), { inviterUid: 'carol', expiresAt: hours(1), hasLetter: false }));
    await assertFails(deleteDoc(doc(db('dave'), 'invites/ABC234')));
    await assertSucceeds(deleteDoc(doc(db('carol'), 'invites/ABC234')));
  });
});

describe('pairing', () => {
  const seedInvite = (over = {}) => seed((a) => Promise.all([
    setDoc(doc(a, 'invites/ABC234'), { inviterUid: 'carol', createdAt: Timestamp.now(), expiresAt: hours(24), hasLetter: false, ...over }),
    updateDoc(doc(a, 'users/carol'), { inviteCode: 'ABC234', inviteExpiresAt: hours(24), inviteHasLetter: false }),
  ]));

  /** The same batch PairingRepository.acceptInvite commits. */
  function join(joinerUid, { inviter = 'carol', code = 'ABC234', members } = {}) {
    const d = db(joinerUid);
    const couple = doc(collection(d, 'couples'));
    const paired = { coupleId: couple.id, inviteCode: deleteField(), inviteExpiresAt: deleteField(), inviteHasLetter: deleteField() };
    const b = writeBatch(d);
    b.set(couple, { members: members ?? [inviter, joinerUid], status: 'active', createdAt: serverTimestamp(), inviteCode: code });
    b.update(doc(d, `invites/${code}`), { usedBy: joinerUid, usedAt: serverTimestamp(), coupleId: couple.id });
    b.update(doc(d, `users/${inviter}`), paired);
    b.update(doc(d, `users/${joinerUid}`), paired);
    return b.commit();
  }

  it('happy path: joiner creates the couple', async () => {
    await seedInvite();
    await assertSucceeds(join('dave'));
  });
  it('a used code cannot be used again', async () => {
    await seedInvite({ usedBy: 'someone', usedAt: Timestamp.now(), coupleId: 'x' });
    await assertFails(join('dave'));
  });
  it('an expired code is refused', async () => {
    await seedInvite({ expiresAt: Timestamp.fromMillis(Date.now() - 1000) });
    await assertFails(join('dave'));
  });
  it('cannot pair with yourself', async () => {
    await seedInvite();
    await assertFails(join('carol'));
  });
  it('a paired joiner is refused', async () => {
    await seedInvite();
    await assertFails(join('alice'));
  });
  it('cannot smuggle a third member or a different inviter into the couple', async () => {
    await seedInvite();
    await assertFails(join('dave', { members: ['carol', 'dave', 'alice'] }));
    await assertFails(join('dave', { members: ['alice', 'dave'] }));
  });
  it('cannot set coupleId on someone else without creating the couple in the same write', async () => {
    await seedInvite();
    await assertFails(updateDoc(doc(db('dave'), 'users/carol'), { coupleId: 'c1' }));
    await assertFails(updateDoc(doc(db('dave'), 'users/dave'), { coupleId: 'c1' }));
  });
});

describe('unpairing', () => {
  beforeEach(() => seed());
  const unpair = (uid) => {
    const d = db(uid);
    const b = writeBatch(d);
    b.update(doc(d, 'couples/c1'), { status: 'ended', endedBy: uid, endedAt: serverTimestamp(), purgeAfter: hours(24 * 30) });
    b.update(doc(d, 'users/alice'), { coupleId: deleteField() });
    b.update(doc(d, 'users/bob'), { coupleId: deleteField() });
    return b.commit();
  };
  it('either member can unpair; outsiders cannot', async () => {
    await assertFails(unpair('carol'));
    await assertSucceeds(unpair('bob'));
  });
  it('clearing coupleId without ending the couple is refused', async () => {
    await assertFails(updateDoc(doc(db('alice'), 'users/alice'), { coupleId: deleteField() }));
  });
  it('nobody can delete a couple', async () => {
    await assertFails(deleteDoc(doc(db('alice'), 'couples/c1')));
  });
});

describe('couples', () => {
  beforeEach(() => seed());
  it('only members can read', async () => {
    await assertSucceeds(getDoc(doc(db('alice'), 'couples/c1')));
    await assertFails(getDoc(doc(db('carol'), 'couples/c1')));
    await assertFails(getDoc(doc(anon(), 'couples/c1')));
  });
  it('members can set visit and anniversary dates but not members/status', async () => {
    await assertSucceeds(updateDoc(doc(db('alice'), 'couples/c1'), { nextVisitAt: hours(100) }));
    await assertSucceeds(updateDoc(doc(db('bob'), 'couples/c1'), { relationshipStart: hours(-1000) }));
    await assertFails(updateDoc(doc(db('alice'), 'couples/c1'), { members: ['alice', 'carol'] }));
    await assertFails(updateDoc(doc(db('alice'), 'couples/c1'), { status: 'active', inviteCode: 'X' }));
    await assertFails(updateDoc(doc(db('carol'), 'couples/c1'), { nextVisitAt: hours(100) }));
  });
});

describe('moments', () => {
  const moment = (over = {}) => ({
    authorId: 'alice', type: 'photo', storagePath: 'couples/c1/moments/m1/media',
    mediaUrl: 'https://res.cloudinary.com/demo/image/upload/v1/couples/c1/moments/m1/media.jpg',
    reactions: {}, caption: null, localDateKey: '2026-12-11', localMinutes: 60, createdAt: serverTimestamp(), ...over,
  });
  beforeEach(() => seed());

  it('member creates a valid moment', async () => {
    await assertSucceeds(setDoc(doc(db('alice'), 'couples/c1/moments/m1'), moment()));
  });
  it('rejects wrong author, path, host, type, or pre-filled reactions', async () => {
    const d = db('alice');
    await assertFails(setDoc(doc(d, 'couples/c1/moments/m1'), moment({ authorId: 'bob' })));
    await assertFails(setDoc(doc(d, 'couples/c1/moments/m1'), moment({ storagePath: 'couples/c1/moments/other/media' })));
    await assertFails(setDoc(doc(d, 'couples/c1/moments/m1'), moment({ mediaUrl: 'https://evil.example/x.jpg' })));
    await assertFails(setDoc(doc(d, 'couples/c1/moments/m1'), moment({ type: 'audio' })));
    await assertFails(setDoc(doc(d, 'couples/c1/moments/m1'), moment({ reactions: { alice: '❤️' } })));
    await assertFails(setDoc(doc(db('carol'), 'couples/c1/moments/m1'), moment({ authorId: 'carol' })));
  });
  it('outsiders cannot read', async () => {
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'couples/c1/moments/m1'), moment({ createdAt: Timestamp.now() })));
    await assertSucceeds(getDoc(doc(db('bob'), 'couples/c1/moments/m1')));
    await assertFails(getDoc(doc(db('carol'), 'couples/c1/moments/m1')));
  });
  it('reactions: only your own key; caption: only the author; delete: only the author', async () => {
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'couples/c1/moments/m1'), moment({ createdAt: Timestamp.now() })));
    const bob = doc(db('bob'), 'couples/c1/moments/m1');
    await assertSucceeds(updateDoc(bob, { 'reactions.bob': '😍' }));
    await assertFails(updateDoc(bob, { 'reactions.alice': '😍' }));
    await assertFails(updateDoc(bob, { caption: 'hijack' }));
    await assertSucceeds(updateDoc(doc(db('alice'), 'couples/c1/moments/m1'), { caption: 'mine' }));
    await assertFails(deleteDoc(bob));
    await assertSucceeds(deleteDoc(doc(db('alice'), 'couples/c1/moments/m1')));
  });
  it('writes are refused once the couple has ended', async () => {
    await env.withSecurityRulesDisabled((c) => updateDoc(doc(c.firestore(), 'couples/c1'), { status: 'ended' }));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/moments/m1'), moment()));
  });
});

describe('letters (Open When)', () => {
  const envelope = (over = {}) => ({
    authorId: 'alice', recipientId: 'bob', title: 'Open when you miss me', unlockType: 'mood', unlockAt: null,
    status: 'sealed', createdAt: serverTimestamp(), ...over,
  });
  const write = (uid, id, env_ = {}, body = 'Dear Bob') => {
    const d = db(uid);
    const b = writeBatch(d);
    b.set(doc(d, `couples/c1/letters/${id}`), envelope(env_));
    b.set(doc(d, `couples/c1/letterContents/${id}`), { authorId: uid, body });
    return b.commit();
  };
  const seedLetter = (status, over = {}) => seed(async (a) => {
    await setDoc(doc(a, 'couples/c1/letters/L1'), envelope({ status, createdAt: Timestamp.now(), ...over }));
    await setDoc(doc(a, 'couples/c1/letterContents/L1'), { authorId: 'alice', body: 'secret' });
  });

  it('author seals a letter to the partner with its body in one batch', async () => {
    await seed();
    await assertSucceeds(write('alice', 'L1'));
    await seed();
    await assertSucceeds(write('alice', 'L2', { unlockType: 'date', unlockAt: hours(48) }));
  });
  it('rejects letters to yourself, to outsiders, pre-opened, date type without a date, or without a body', async () => {
    await seed();
    await assertFails(write('alice', 'L1', { recipientId: 'alice' }));
    await assertFails(write('alice', 'L1', { recipientId: 'carol' }));
    await assertFails(write('alice', 'L1', { status: 'opened' }));
    await assertFails(write('alice', 'L1', { unlockType: 'date', unlockAt: null }));
    await assertFails(write('alice', 'L1', { fromInvite: true }));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/letters/L1'), envelope()));
    await assertFails(write('carol', 'L1', { authorId: 'carol' }));
  });
  it('recipient cannot read the body until the letter is opened; the author always can', async () => {
    await seedLetter('sealed');
    await assertFails(getDoc(doc(db('bob'), 'couples/c1/letterContents/L1')));
    await assertSucceeds(getDoc(doc(db('alice'), 'couples/c1/letterContents/L1')));
    await assertFails(getDoc(doc(db('carol'), 'couples/c1/letterContents/L1')));
    await assertSucceeds(updateDoc(doc(db('bob'), 'couples/c1/letters/L1'), { status: 'opened', openedAt: serverTimestamp() }));
    await assertSucceeds(getDoc(doc(db('bob'), 'couples/c1/letterContents/L1')));
  });
  it('mood letters open any time; date letters only once the date has passed', async () => {
    await seedLetter('sealed', { unlockType: 'date', unlockAt: hours(48) });
    await assertFails(updateDoc(doc(db('bob'), 'couples/c1/letters/L1'), { status: 'opened', openedAt: serverTimestamp() }));
    await seedLetter('sealed', { unlockType: 'date', unlockAt: hours(-1) });
    await assertSucceeds(updateDoc(doc(db('bob'), 'couples/c1/letters/L1'), { status: 'opened', openedAt: serverTimestamp() }));
  });
  it('only the recipient can open, and only status/openedAt may change', async () => {
    await seedLetter('sealed');
    await assertFails(updateDoc(doc(db('alice'), 'couples/c1/letters/L1'), { status: 'opened', openedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('bob'), 'couples/c1/letters/L1'), { status: 'opened', openedAt: serverTimestamp(), title: 'x' }));
    await assertFails(updateDoc(doc(db('bob'), 'couples/c1/letters/L1'), { status: 'unlocked' }));
  });
  it('an opened letter cannot be deleted; letter content is immutable', async () => {
    await seedLetter('opened');
    await assertFails(deleteDoc(doc(db('alice'), 'couples/c1/letters/L1')));
    await assertFails(updateDoc(doc(db('alice'), 'couples/c1/letterContents/L1'), { body: 'edited' }));
  });
});

describe('daily question', () => {
  const answerBatch = (uid, text, answeredBy, exists) => {
    const d = db(uid);
    const b = writeBatch(d);
    const q = doc(d, 'couples/c1/questions/2026-12-11');
    if (exists) b.update(q, { answeredBy, revealed: answeredBy.length >= 2 });
    else b.set(q, { text: 'Q?', answeredBy, revealed: false, createdAt: serverTimestamp() });
    b.set(doc(d, `couples/c1/questions/2026-12-11/answers/${uid}`), { text, createdAt: serverTimestamp() });
    return b.commit();
  };
  const seedAliceAnswered = () => seed(async (a) => {
    await setDoc(doc(a, 'couples/c1/questions/2026-12-11'), { text: 'Q?', answeredBy: ['alice'], revealed: false, createdAt: Timestamp.now() });
    await setDoc(doc(a, 'couples/c1/questions/2026-12-11/answers/alice'), { text: 'mine', createdAt: Timestamp.now() });
  });

  it('first answer creates the question, hidden', async () => {
    await seed();
    await assertSucceeds(answerBatch('alice', 'hi', ['alice'], false));
  });
  it('cannot create a question that is already revealed or credits someone else', async () => {
    await seed();
    await assertFails(answerBatch('alice', 'hi', ['alice', 'bob'], false));
    await assertFails(answerBatch('alice', 'hi', ['bob'], false));
  });
  it("partner's answer is hidden until you answer, then readable; second answer reveals", async () => {
    await seedAliceAnswered();
    await assertFails(getDoc(doc(db('bob'), 'couples/c1/questions/2026-12-11/answers/alice')));
    await assertSucceeds(getDoc(doc(db('alice'), 'couples/c1/questions/2026-12-11/answers/alice')));
    await assertSucceeds(answerBatch('bob', 'yo', ['alice', 'bob'], true));
    await assertSucceeds(getDoc(doc(db('bob'), 'couples/c1/questions/2026-12-11/answers/alice')));
    await assertSucceeds(getDoc(doc(db('alice'), 'couples/c1/questions/2026-12-11/answers/bob')));
  });
  it('cannot reveal early, answer twice, answer for the partner, or edit/delete an answer', async () => {
    await seedAliceAnswered();
    const bob = db('bob');
    await assertFails(updateDoc(doc(bob, 'couples/c1/questions/2026-12-11'), { revealed: true }));
    await assertFails(setDoc(doc(bob, 'couples/c1/questions/2026-12-11/answers/alice'), { text: 'forged', createdAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('alice'), 'couples/c1/questions/2026-12-11/answers/alice'), { text: 'changed' }));
    await assertFails(deleteDoc(doc(db('alice'), 'couples/c1/questions/2026-12-11/answers/alice')));
    await assertFails(answerBatch('alice', 'again', ['alice', 'alice'], true));
  });
  it('outsiders see nothing', async () => {
    await seedAliceAnswered();
    await assertFails(getDoc(doc(db('carol'), 'couples/c1/questions/2026-12-11')));
    await assertFails(getDoc(doc(db('carol'), 'couples/c1/questions/2026-12-11/answers/alice')));
  });
});

describe('taps', () => {
  beforeEach(() => seed());
  it('member sends a tap as themself; immutable; outsiders blocked', async () => {
    await assertSucceeds(setDoc(doc(db('alice'), 'couples/c1/taps/t1'), { fromUid: 'alice', createdAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/taps/t2'), { fromUid: 'bob', createdAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db('carol'), 'couples/c1/taps/t3'), { fromUid: 'carol', createdAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('alice'), 'couples/c1/taps/t1'), { fromUid: 'alice' }));
  });
});

// KNOWN GAPS (docs/FIRESTORE_SECURITY.md S1–S4, S8). These assert today's permissive behaviour.
// When a rules fix lands, flip the assertion and rename the test.
describe('known gaps (current behaviour, should be tightened)', () => {
  beforeEach(() => seed((a) => Promise.all([
    setDoc(doc(a, 'couples/c1/questions/2026-12-11'), { text: 'Q?', answeredBy: ['alice'], revealed: false, createdAt: Timestamp.now() }),
    setDoc(doc(a, 'couples/c1/questions/2026-12-11/answers/alice'), { text: 'secret', createdAt: Timestamp.now() }),
    setDoc(doc(a, 'couples/c1/letters/L1'), { authorId: 'alice', recipientId: 'bob', title: 't', unlockType: 'mood', status: 'opened', createdAt: Timestamp.now() }),
    setDoc(doc(a, 'couples/c1/letterContents/L1'), { authorId: 'alice', body: 'original' }),
  ])));

  it('S3: an empty answer is accepted, letting a partner peek', async () => {
    const d = db('bob');
    const b = writeBatch(d);
    b.update(doc(d, 'couples/c1/questions/2026-12-11'), { answeredBy: ['alice', 'bob'], revealed: true });
    b.set(doc(d, 'couples/c1/questions/2026-12-11/answers/bob'), { text: '', createdAt: serverTimestamp() });
    await assertSucceeds(b.commit());
  });
  it('S4: the author can delete and rewrite a letter body after it was opened', async () => {
    const d = db('alice');
    await assertSucceeds(deleteDoc(doc(d, 'couples/c1/letterContents/L1')));
    await assertSucceeds(setDoc(doc(d, 'couples/c1/letterContents/L1'), { authorId: 'alice', body: 'rewritten' }));
  });
  it("S8: a partner can read the other's fcmTokens", async () => {
    const snap = await assertSucceeds(getDoc(doc(db('bob'), 'users/alice')));
    if (!snap.data().fcmTokens) throw new Error('expected tokens to be visible today');
  });
  it('S1: users accept arbitrary extra fields on self-update', async () => {
    await assertSucceeds(updateDoc(doc(db('alice'), 'users/alice'), { anything: 'x'.repeat(5000) }));
  });
});

