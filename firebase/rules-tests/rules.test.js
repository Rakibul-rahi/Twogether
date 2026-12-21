// Firestore security-rules tests. Run: `firebase emulators:exec --only firestore "npm test"` (from /firebase/rules-tests
// with the repo-root firebase.json), or see docs/TESTING_STRATEGY.md.
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  Timestamp, deleteDoc, deleteField, doc, documentId, getDoc, getDocs, collection, limit, orderBy, query, serverTimestamp, setDoc,
  updateDoc, where, writeBatch,
} from 'firebase/firestore';
import assert from 'node:assert/strict';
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
const db = (uid) => env.authenticatedContext(uid, { email_verified: true }).firestore();
const unverifiedDb = (uid) => env.authenticatedContext(uid, { email_verified: false }).firestore();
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
  it('mood: owner sets a known mood with a server timestamp, the partner can read it', async () => {
    const me = doc(db('alice'), 'users/alice');
    await assertSucceeds(updateDoc(me, { mood: 'loved', moodUpdatedAt: serverTimestamp() }));
    const seen = await getDoc(doc(db('bob'), 'users/alice'));
    if (seen.data().mood !== 'loved') throw new Error('partner should see the mood');
    // A later presence heartbeat leaves the mood alone.
    await assertSucceeds(updateDoc(me, { lastActiveAt: serverTimestamp() }));
    // Changing it again, and clearing it.
    await assertSucceeds(updateDoc(me, { mood: 'sad', moodUpdatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(me, { mood: 'angry', moodUpdatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(me, { mood: deleteField(), moodUpdatedAt: deleteField() }));
  });
  it('mood: unknown values, client clocks, half-updates and other people are refused', async () => {
    const me = doc(db('alice'), 'users/alice');
    await assertFails(updateDoc(me, { mood: 'furious', moodUpdatedAt: serverTimestamp() }));
    await assertFails(updateDoc(me, { mood: 'stressed', moodUpdatedAt: serverTimestamp() })); // retired
    await assertFails(updateDoc(me, { mood: 'happy', moodUpdatedAt: Timestamp.now() }));
    await assertFails(updateDoc(me, { mood: 'happy' }));
    await assertFails(updateDoc(me, { moodUpdatedAt: serverTimestamp() }));
    await assertFails(updateDoc(me, { mood: 7, moodUpdatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('bob'), 'users/alice'), { mood: 'happy', moodUpdatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('carol'), 'users/alice'), { mood: 'happy', moodUpdatedAt: serverTimestamp() }));
  });
  const profilePhoto = (who, id = 'p1', tail = '.jpg') => `https://res.cloudinary.com/demo/image/upload/v1/users/${who}/profile/${id}${tail}`;
  it('profile photo: owner sets, changes and removes an uploaded photo, and the rest of the profile still saves', async () => {
    const me = doc(db('alice'), 'users/alice');
    await assertSucceeds(updateDoc(me, { photoUrl: profilePhoto('alice') }));
    const seen = await getDoc(doc(db('bob'), 'users/alice'));
    if (seen.data().photoUrl !== profilePhoto('alice')) throw new Error('partner should see the photo');
    await assertSucceeds(updateDoc(me, { lastActiveAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(me, { photoUrl: profilePhoto('alice', 'p2', '') }));
    await assertSucceeds(updateDoc(me, { photoUrl: deleteField() }));
    await assertSucceeds(updateDoc(doc(db('carol'), 'users/carol'), { photoUrl: profilePhoto('carol') })); // unpaired
    // Private media: the unsigned locator of an `authenticated` asset is stored; a signed URL never is.
    await assertSucceeds(updateDoc(me, { photoUrl: profilePhoto('alice').replace('/upload/', '/authenticated/') }));
    await assertFails(updateDoc(me, { photoUrl: profilePhoto('alice').replace('/upload/v1/', '/authenticated/s--abcdefgh--/v1/') }));
    await assertFails(updateDoc(me, { photoUrl: profilePhoto('alice').replace('/upload/', '/private/') }));
  });
  it('profile photo: any other address, folder or person is refused', async () => {
    const me = doc(db('alice'), 'users/alice');
    const good = profilePhoto('alice');
    for (const bad of [
      'https://evil.example/a.jpg',
      'https://evil.example/?u=' + good,
      good.replace('https:', 'http:'),
      good.replace('res.cloudinary.com', 'res.cloudinary.com.evil.example'),
      good.replace('res.cloudinary.com', 'resxcloudinary.com'),
      good.replace('/image/upload/', '/image/fetch/'),
      good.replace('/image/', '/video/'),
      good + '?track=1',
      good + '/../x',
      profilePhoto('bob'),
      profilePhoto('alice', 'a-b'),
      profilePhoto('alice', 'x'.repeat(41)),
      'https://res.cloudinary.com/demo/image/upload/v1/couples/c1/albums/a1/p1.jpg',
      '',
      7,
    ]) {
      await assertFails(updateDoc(me, { photoUrl: bad }));
    }
    await assertFails(updateDoc(doc(db('bob'), 'users/alice'), { photoUrl: good }));
    await assertFails(setDoc(doc(db('erin'), 'users/erin'), { displayName: 'Erin', photoUrl: 'https://evil.example/a.jpg' }));
    await assertSucceeds(setDoc(doc(db('erin'), 'users/erin'), { displayName: 'Erin', photoUrl: profilePhoto('erin') }));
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
  it('an unconfirmed email can neither create nor read a code', async () => {
    await assertFails(setDoc(doc(unverifiedDb('carol'), 'invites/ABC234'), invite()));
    await assertFails(setDoc(doc(env.authenticatedContext('carol').firestore(), 'invites/ABC234'), invite())); // no claim at all
    await assertSucceeds(setDoc(doc(db('carol'), 'invites/ABC234'), invite()));
    await assertFails(getDoc(doc(unverifiedDb('dave'), 'invites/ABC234')));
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
  function join(joinerUid, { inviter = 'carol', code = 'ABC234', members, d = db(joinerUid) } = {}) {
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
  it('a joiner with an unconfirmed email is refused', async () => {
    await seedInvite();
    await assertFails(join('dave', { d: unverifiedDb('dave') }));
  });
  it('a couple that is already paired keeps working with an unconfirmed email', async () => {
    await seed();
    await assertSucceeds(getDoc(doc(unverifiedDb('alice'), 'couples/c1')));
    await assertSucceeds(updateDoc(doc(unverifiedDb('alice'), 'couples/c1'), { nextVisitAt: hours(100) }));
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

describe('doodles', () => {
  const url = (uid, id = 'd1') => `https://res.cloudinary.com/demo/image/upload/v1/couples/c1/doodles/${uid}/${id}.png`;
  const doodle = (uid = 'alice', over = {}) => ({
    authorId: uid, mediaPath: `couples/c1/doodles/${uid}/d1`, mediaUrl: url(uid), caption: null, createdAt: serverTimestamp(), ...over,
  });
  beforeEach(() => seed());

  it('a member sends their own doodle, replaces it, and the partner reads it', async () => {
    await assertSucceeds(setDoc(doc(db('alice'), 'couples/c1/doodles/alice'), doodle('alice', { caption: 'hi' })));
    await assertSucceeds(setDoc(doc(db('alice'), 'couples/c1/doodles/alice'), doodle('alice', { mediaPath: 'couples/c1/doodles/alice/d2', mediaUrl: url('alice', 'd2') })));
    await assertSucceeds(getDoc(doc(db('bob'), 'couples/c1/doodles/alice')));
    await assertFails(getDoc(doc(db('carol'), 'couples/c1/doodles/alice')));
  });
  it("nobody writes the partner's doodle slot, or someone else's media path", async () => {
    await assertFails(setDoc(doc(db('bob'), 'couples/c1/doodles/alice'), doodle('alice')));
    await assertFails(setDoc(doc(db('bob'), 'couples/c1/doodles/alice'), doodle('bob')));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/doodles/alice'), doodle('alice', { mediaPath: 'couples/c1/doodles/bob/d1', mediaUrl: url('bob') })));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/doodles/alice'), doodle('alice', { mediaPath: 'couples/c2/doodles/alice/d1' })));
    await assertFails(setDoc(doc(db('carol'), 'couples/c1/doodles/carol'), doodle('carol')));
  });
  it('the image URL must be exactly the media path on Cloudinary; caption and timestamp are checked', async () => {
    const d = doc(db('alice'), 'couples/c1/doodles/alice');
    await assertFails(setDoc(d, doodle('alice', { mediaUrl: 'https://evil.example/x.png' })));
    await assertFails(setDoc(d, doodle('alice', { mediaUrl: url('alice', 'other') })));
    await assertFails(setDoc(d, doodle('alice', { mediaUrl: 'https://res.cloudinary.com/demo/video/upload/v1/couples/c1/doodles/alice/d1.mp4' })));
    await assertFails(setDoc(d, doodle('alice', { caption: 'x'.repeat(81) })));
    await assertFails(setDoc(d, doodle('alice', { createdAt: Timestamp.now() })));
    await assertFails(setDoc(d, doodle('alice', { mediaPath: 'couples/c1/doodles/alice/has/slash' })));
    await assertFails(setDoc(d, { ...doodle('alice'), extra: 1 }));
  });
  it('the author can remove their doodle; the partner cannot; ended couples are locked', async () => {
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'couples/c1/doodles/alice'), { ...doodle('alice'), createdAt: Timestamp.now() }));
    await assertFails(deleteDoc(doc(db('bob'), 'couples/c1/doodles/alice')));
    await assertSucceeds(deleteDoc(doc(db('alice'), 'couples/c1/doodles/alice')));
    await env.withSecurityRulesDisabled((c) => updateDoc(doc(c.firestore(), 'couples/c1'), { status: 'ended' }));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/doodles/alice'), doodle('alice')));
  });
});

describe('albums and timeline', () => {
  const photoUrl = (aid = 'a1', pid = 'p1') => `https://res.cloudinary.com/demo/image/upload/v1/couples/c1/albums/${aid}/${pid}.jpg`;
  const photo = (over = {}) => ({
    authorId: 'alice', mediaPath: 'couples/c1/albums/a1/p1', mediaUrl: photoUrl(), caption: null, createdAt: serverTimestamp(), ...over,
  });
  const seedAlbum = () => env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'couples/c1/albums/a1'), { name: 'Paris', createdBy: 'alice', createdAt: Timestamp.now() }));
  beforeEach(() => seed());

  it('either partner creates and renames an album; outsiders and bad names are refused', async () => {
    await assertSucceeds(setDoc(doc(db('alice'), 'couples/c1/albums/a1'), { name: 'Paris', createdBy: 'alice', createdAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(db('bob'), 'couples/c1/albums/a1'), { name: 'Paris 2026' }));
    await assertFails(updateDoc(doc(db('bob'), 'couples/c1/albums/a1'), { name: '' }));
    await assertFails(updateDoc(doc(db('bob'), 'couples/c1/albums/a1'), { createdBy: 'bob' }));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/albums/a2'), { name: 'x'.repeat(61), createdBy: 'alice', createdAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/albums/a3'), { name: 'Hi', createdBy: 'bob', createdAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/albums/a4'), { name: 'Hi', createdBy: 'alice', createdAt: serverTimestamp(), extra: 1 }));
    await assertFails(setDoc(doc(db('carol'), 'couples/c1/albums/a5'), { name: 'Hi', createdBy: 'carol', createdAt: serverTimestamp() }));
    await assertFails(getDoc(doc(db('carol'), 'couples/c1/albums/a1')));
    await assertSucceeds(getDoc(doc(db('bob'), 'couples/c1/albums/a1')));
    await assertSucceeds(deleteDoc(doc(db('bob'), 'couples/c1/albums/a1')));
  });

  it('photos: valid add, exact media path and URL, caption limit, album must exist', async () => {
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/albums/a1/photos/p1'), photo())); // no album yet
    await seedAlbum();
    const p = (id) => doc(db('alice'), `couples/c1/albums/a1/photos/${id}`);
    await assertSucceeds(setDoc(p('p1'), photo({ caption: 'Eiffel' })));
    await assertFails(setDoc(p('p2'), photo({ authorId: 'bob' })));
    await assertFails(setDoc(p('p2'), photo({ mediaPath: 'couples/c1/albums/a1/other' })));
    await assertFails(setDoc(p('p2'), photo({ mediaUrl: photoUrl('a1', 'other') })));
    await assertFails(setDoc(p('p2'), photo({ mediaUrl: 'https://evil.example/x.jpg' })));
    await assertFails(setDoc(p('p2'), photo({ mediaUrl: 'https://res.cloudinary.com/demo/video/upload/v1/couples/c1/albums/a1/p2.mp4', mediaPath: 'couples/c1/albums/a1/p2' })));
    await assertFails(setDoc(p('p2'), photo({ mediaPath: 'couples/c1/albums/a1/p2', mediaUrl: photoUrl('a1', 'p2'), caption: 'x'.repeat(201) })));
    await assertFails(setDoc(p('p2'), photo({ mediaPath: 'couples/c1/albums/a1/p2', mediaUrl: photoUrl('a1', 'p2'), createdAt: Timestamp.now() })));
    await assertFails(setDoc(doc(db('carol'), 'couples/c1/albums/a1/photos/p9'), photo({ authorId: 'carol' })));
  });

  it('photos: partner reads; only the author edits the caption; either partner can delete', async () => {
    await seedAlbum();
    await setDoc(doc(db('alice'), 'couples/c1/albums/a1/photos/p1'), photo());
    await assertSucceeds(getDoc(doc(db('bob'), 'couples/c1/albums/a1/photos/p1')));
    await assertFails(getDoc(doc(db('carol'), 'couples/c1/albums/a1/photos/p1')));
    await assertSucceeds(updateDoc(doc(db('alice'), 'couples/c1/albums/a1/photos/p1'), { caption: 'Us' }));
    await assertFails(updateDoc(doc(db('bob'), 'couples/c1/albums/a1/photos/p1'), { caption: 'hijack' }));
    await assertFails(updateDoc(doc(db('alice'), 'couples/c1/albums/a1/photos/p1'), { mediaUrl: photoUrl('a1', 'zz') }));
    await assertFails(deleteDoc(doc(db('carol'), 'couples/c1/albums/a1/photos/p1')));
    await assertSucceeds(deleteDoc(doc(db('bob'), 'couples/c1/albums/a1/photos/p1')));
  });

  it('timeline: either partner adds, edits and removes milestones; shape is enforced', async () => {
    const ms = (over = {}) => ({ title: 'First date', date: Timestamp.fromDate(new Date('2024-02-14')), note: 'Coffee', photoUrl: null, createdBy: 'alice', createdAt: serverTimestamp(), ...over });
    await assertSucceeds(setDoc(doc(db('alice'), 'couples/c1/milestones/m1'), ms()));
    await assertSucceeds(setDoc(doc(db('alice'), 'couples/c1/milestones/m2'), ms({ photoUrl: photoUrl() })));
    await assertSucceeds(updateDoc(doc(db('bob'), 'couples/c1/milestones/m1'), { title: 'Our first date', note: null }));
    await assertFails(updateDoc(doc(db('bob'), 'couples/c1/milestones/m1'), { createdBy: 'bob' }));
    await assertFails(updateDoc(doc(db('bob'), 'couples/c1/milestones/m1'), { title: '' }));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/milestones/m3'), ms({ title: 'x'.repeat(81) })));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/milestones/m3'), ms({ date: '2024-02-14' })));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/milestones/m3'), ms({ note: 'x'.repeat(1001) })));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/milestones/m3'), ms({ photoUrl: 'https://evil.example/a.jpg' })));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/milestones/m3'), ms({ photoUrl: 'https://res.cloudinary.com/demo/image/upload/v1/couples/OTHER/albums/a/p.jpg' })));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/milestones/m3'), ms({ createdBy: 'bob' })));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/milestones/m3'), ms({ extra: 1 })));
    await assertFails(setDoc(doc(db('carol'), 'couples/c1/milestones/m4'), ms({ createdBy: 'carol' })));
    await assertFails(getDoc(doc(db('carol'), 'couples/c1/milestones/m1')));
    await assertSucceeds(deleteDoc(doc(db('bob'), 'couples/c1/milestones/m1')));
  });

  it('writes are refused once the couple has ended', async () => {
    await seedAlbum();
    await env.withSecurityRulesDisabled((c) => updateDoc(doc(c.firestore(), 'couples/c1'), { status: 'ended' }));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/albums/a1/photos/p1'), photo()));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/milestones/m1'), { title: 'x', date: Timestamp.now(), createdBy: 'alice', createdAt: serverTimestamp() }));
    await assertFails(getDoc(doc(db('alice'), 'couples/c1/albums/a1')));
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

describe('quizzes', () => {
  const S = 'couples/c1/quizSessions/s1';
  const invite = (over = {}) => ({
    quizId: 'deep_talk_v1', quizTitle: 'Deep talk', questionCount: 3, invitedBy: 'alice',
    answeredBy: [], revealed: false, createdAt: serverTimestamp(), ...over,
  });
  const choices = (n = 3) => Object.fromEntries(Array.from({ length: n }, (_, i) => [`q${i + 1}`, i % 2 ? 'words' : 1]));
  const answer = (uid, answeredBy, over = {}) => {
    const d = db(uid);
    const b = writeBatch(d);
    b.update(doc(d, S), { answeredBy, revealed: answeredBy.length >= 2, ...over.session });
    b.set(doc(d, `${S}/answers/${uid}`), { choices: choices(), createdAt: serverTimestamp(), ...over.answer });
    return b.commit();
  };
  const seedInvite = (extra = {}) => seed((a) => setDoc(doc(a, S), { ...invite({ createdAt: Timestamp.now() }), ...extra }));
  const seedAliceAnswered = () => seed(async (a) => {
    await setDoc(doc(a, S), invite({ answeredBy: ['alice'], createdAt: Timestamp.now() }));
    await setDoc(doc(a, `${S}/answers/alice`), { choices: choices(), createdAt: Timestamp.now() });
  });

  it('a member invites the partner as themself; the session starts empty and hidden', async () => {
    await seed();
    await assertSucceeds(setDoc(doc(db('alice'), S), invite()));
    await seed();
    await assertFails(setDoc(doc(db('alice'), S), invite({ invitedBy: 'bob' })));
    await assertFails(setDoc(doc(db('alice'), S), invite({ revealed: true })));
    await assertFails(setDoc(doc(db('alice'), S), invite({ answeredBy: ['alice'] })));
    await assertFails(setDoc(doc(db('alice'), S), invite({ questionCount: 0 })));
    await assertFails(setDoc(doc(db('alice'), S), invite({ questionCount: 31 })));
    await assertFails(setDoc(doc(db('alice'), S), invite({ score: 100 })));
    await assertFails(setDoc(doc(db('alice'), S), invite({ createdAt: Timestamp.fromMillis(1) })));
    await assertFails(setDoc(doc(db('carol'), S), invite({ invitedBy: 'carol' })));
  });

  it("each person's answers are recorded; the partner's stay hidden until you answer too; the second reveals", async () => {
    await seedInvite();
    await assertSucceeds(answer('alice', ['alice']));
    await assertFails(getDoc(doc(db('bob'), `${S}/answers/alice`)));
    await assertSucceeds(getDoc(doc(db('alice'), `${S}/answers/alice`)));
    await assertSucceeds(answer('bob', ['alice', 'bob']));
    await assertSucceeds(getDoc(doc(db('bob'), `${S}/answers/alice`)));
    await assertSucceeds(getDoc(doc(db('alice'), `${S}/answers/bob`)));
    const done = await getDoc(doc(db('alice'), S));
    if (done.data().revealed !== true) throw new Error('should be revealed');
  });

  it('cannot reveal early, answer twice, answer for the partner, or edit or delete an answer', async () => {
    await seedAliceAnswered();
    const bob = db('bob');
    await assertFails(updateDoc(doc(bob, S), { revealed: true }));
    await assertFails(setDoc(doc(bob, `${S}/answers/alice`), { choices: choices(), createdAt: serverTimestamp() }));
    await assertFails(answer('alice', ['alice', 'alice']));
    await assertFails(answer('bob', ['alice', 'bob'], { session: { revealed: false } }));
    await assertFails(answer('bob', ['bob']));
    await assertFails(updateDoc(doc(db('alice'), `${S}/answers/alice`), { choices: choices() }));
    await assertFails(deleteDoc(doc(db('alice'), `${S}/answers/alice`)));
  });

  it('answers must cover every question and carry nothing else', async () => {
    await seedInvite();
    await assertFails(answer('alice', ['alice'], { answer: { choices: choices(2) } }));
    await assertFails(answer('alice', ['alice'], { answer: { choices: choices(4) } }));
    await assertFails(answer('alice', ['alice'], { answer: { choices: 'nope' } }));
    await assertFails(answer('alice', ['alice'], { answer: { score: 100 } }));
    await assertSucceeds(answer('alice', ['alice']));
  });

  it('the inviter can remind once a day, only while unrevealed; the partner cannot', async () => {
    await seedInvite();
    await assertFails(updateDoc(doc(db('bob'), S), { remindedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('alice'), S), { remindedAt: Timestamp.fromMillis(1) }));
    await assertSucceeds(updateDoc(doc(db('alice'), S), { remindedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('alice'), S), { remindedAt: serverTimestamp() })); // too soon
    await seedInvite({ remindedAt: Timestamp.fromMillis(Date.now() - 25 * 3600_000) });
    await assertSucceeds(updateDoc(doc(db('alice'), S), { remindedAt: serverTimestamp() }));
    await seedInvite({ revealed: true, answeredBy: ['alice', 'bob'] });
    await assertFails(updateDoc(doc(db('alice'), S), { remindedAt: serverTimestamp() }));
  });

  it('the inviter can withdraw an invite nobody has answered; not after, and not the partner', async () => {
    await seedInvite();
    await assertFails(deleteDoc(doc(db('bob'), S)));
    await assertSucceeds(deleteDoc(doc(db('alice'), S)));
    await seedAliceAnswered();
    await assertFails(deleteDoc(doc(db('alice'), S)));
  });

  it('the invite fields cannot be rewritten', async () => {
    await seedInvite();
    await assertFails(updateDoc(doc(db('alice'), S), { quizId: 'other' }));
    await assertFails(updateDoc(doc(db('alice'), S), { invitedBy: 'bob' }));
    await assertFails(updateDoc(doc(db('bob'), S), { questionCount: 1 }));
  });

  it('outsiders and ended couples see nothing', async () => {
    await seedAliceAnswered();
    await assertFails(getDoc(doc(db('carol'), S)));
    await assertFails(getDoc(doc(db('carol'), `${S}/answers/alice`)));
    await assertFails(getDocs(collection(db('carol'), 'couples/c1/quizSessions')));
    await assertFails(getDoc(doc(anon(), S)));
    await env.withSecurityRulesDisabled((ctx) => updateDoc(doc(ctx.firestore(), 'couples/c1'), { status: 'ended' }));
    await assertFails(getDoc(doc(db('alice'), S)));
  });

  it('published quizzes: any signed-in user reads, nobody writes', async () => {
    await seed((a) => setDoc(doc(a, 'quizzes/deep_talk_v1'), { title: 'Deep talk', questions: [] }));
    await assertSucceeds(getDoc(doc(db('carol'), 'quizzes/deep_talk_v1')));
    await assertSucceeds(getDocs(collection(db('alice'), 'quizzes')));
    await assertFails(getDoc(doc(anon(), 'quizzes/deep_talk_v1')));
    await assertFails(setDoc(doc(db('alice'), 'quizzes/x'), { title: 'x' }));
    await assertFails(updateDoc(doc(db('alice'), 'quizzes/deep_talk_v1'), { title: 'hacked' }));
    await assertFails(deleteDoc(doc(db('alice'), 'quizzes/deep_talk_v1')));
  });

  it('published game packs: any signed-in user reads, nobody writes', async () => {
    await seed((a) => setDoc(doc(a, 'gamePacks/wyr'), { prompts: { wr001: { a: 'Tea', b: 'Coffee' } } }));
    await assertSucceeds(getDoc(doc(db('carol'), 'gamePacks/wyr')));
    await assertSucceeds(getDocs(collection(db('alice'), 'gamePacks')));
    await assertFails(getDoc(doc(anon(), 'gamePacks/wyr')));
    await assertFails(getDocs(collection(anon(), 'gamePacks')));
    await assertFails(setDoc(doc(db('alice'), 'gamePacks/likely'), { prompts: {} }));
    await assertFails(updateDoc(doc(db('alice'), 'gamePacks/wyr'), { retired: ['w01'] }));
    await assertFails(deleteDoc(doc(db('alice'), 'gamePacks/wyr')));
  });
});

describe('game sessions (Together Mode)', () => {
  const G = 'couples/c1/gameSessions/g1';
  const game = (over = {}) => ({
    kind: 'wyr', packId: 'wyr_v1', promptIds: ['a', 'b', 'c'], roundCount: 3, invitedBy: 'alice',
    progress: {}, status: 'open', createdAt: serverTimestamp(), ...over,
  });
  const seedGame = (extra = {}) => seed((a) => setDoc(doc(a, G), { ...game({ createdAt: Timestamp.now() }), ...extra }));
  /** One round for [uid]: the pick and the counter bump together, as the app writes them. */
  const play = (uid, round, over = {}) => {
    const d = db(uid);
    const b = writeBatch(d);
    b.update(doc(d, G), { [`progress.${uid}`]: round + 1, ...over.session });
    b.set(doc(d, `${G}/picks/${round}_${uid}`), { value: 1, createdAt: serverTimestamp(), ...over.pick });
    return b.commit();
  };
  const seedPick = async (a, uid, round, value = 0) => {
    await setDoc(doc(a, `${G}/picks/${round}_${uid}`), { value, createdAt: Timestamp.now() });
  };

  it('a member starts a game as themself; it begins empty and open', async () => {
    await seed();
    await assertSucceeds(setDoc(doc(db('alice'), G), game()));
    await seed();
    await assertFails(setDoc(doc(db('alice'), G), game({ invitedBy: 'bob' })));
    await assertFails(setDoc(doc(db('alice'), G), game({ progress: { alice: 1 } })));
    await assertFails(setDoc(doc(db('alice'), G), game({ status: 'ended' })));
    await assertSucceeds(setDoc(doc(db('alice'), G), game({ kind: 'likely', packId: 'likely_v1' })));
    await seed();
    await assertFails(setDoc(doc(db('alice'), G), game({ kind: 'poker' })));
    await assertFails(setDoc(doc(db('alice'), G), game({ roundCount: 0, promptIds: [] })));
    await assertFails(setDoc(doc(db('alice'), G), game({ roundCount: 31, promptIds: Array(31).fill('a') })));
    await assertFails(setDoc(doc(db('alice'), G), game({ roundCount: 2 })));
    await assertFails(setDoc(doc(db('alice'), G), game({ score: 3 })));
    await assertFails(setDoc(doc(db('alice'), G), game({ createdAt: Timestamp.fromMillis(1) })));
    await assertFails(setDoc(doc(db('carol'), G), game({ invitedBy: 'carol' })));
  });

  it('only the couple can read a game and its picks', async () => {
    await seedGame();
    await assertSucceeds(getDoc(doc(db('bob'), G)));
    await assertFails(getDoc(doc(db('carol'), G)));
    await assertFails(getDoc(doc(anon(), G)));
  });

  it('rounds are played in order, one pick per round, with the counter moving by one', async () => {
    await seedGame();
    await assertSucceeds(play('alice', 0));
    await assertSucceeds(play('alice', 1));
    await assertFails(play('alice', 1)); // already answered
    await assertFails(play('alice', 3)); // skipping ahead
    await assertSucceeds(play('bob', 0)); // the other person has their own counter
  });

  it('cannot skip a round, answer past the last one, or fake the counter', async () => {
    await seedGame();
    await assertFails(play('alice', 2));
    await assertFails(play('alice', 0, { session: { 'progress.alice': 2 } }));
    await assertFails(play('alice', 0, { session: { 'progress.bob': 1 } }));
    await assertFails(play('alice', 0, { pick: { value: 2 } }));
    await assertFails(play('alice', 0, { pick: { value: 'a' } }));
    await assertFails(play('alice', 0, { pick: { extra: 1 } }));
    await assertFails(play('alice', 0, { pick: { createdAt: Timestamp.fromMillis(1) } }));
    await seedGame({ progress: { alice: 3 } });
    await assertFails(play('alice', 3));
  });

  it("one batch can't smuggle in a pick for a later round next to the current one", async () => {
    await seedGame();
    const d = db('alice');
    const b = writeBatch(d);
    b.update(doc(d, G), { 'progress.alice': 1 });
    b.set(doc(d, `${G}/picks/0_alice`), { value: 1, createdAt: serverTimestamp() });
    b.set(doc(d, `${G}/picks/2_alice`), { value: 1, createdAt: serverTimestamp() });
    await assertFails(b.commit());
  });

  it("a pick can't be written without bumping the counter, nor as someone else", async () => {
    await seedGame();
    await assertFails(setDoc(doc(db('alice'), `${G}/picks/0_alice`), { value: 1, createdAt: serverTimestamp() }));
    const d = db('alice');
    const b = writeBatch(d);
    b.update(doc(d, G), { 'progress.alice': 1 });
    b.set(doc(d, `${G}/picks/0_bob`), { value: 1, createdAt: serverTimestamp() });
    await assertFails(b.commit());
    await assertFails(play('carol', 0));
  });

  it("a partner's pick for a round is hidden until you have picked that round", async () => {
    await seedGame({ progress: { alice: 2 } });
    await env.withSecurityRulesDisabled(async (ctx) => {
      await seedPick(ctx.firestore(), 'alice', 0);
      await seedPick(ctx.firestore(), 'alice', 1);
    });
    await assertSucceeds(getDoc(doc(db('alice'), `${G}/picks/0_alice`)));
    await assertFails(getDoc(doc(db('bob'), `${G}/picks/0_alice`)));
    await assertSucceeds(play('bob', 0));
    await assertSucceeds(getDoc(doc(db('bob'), `${G}/picks/0_alice`)));
    await assertFails(getDoc(doc(db('bob'), `${G}/picks/1_alice`))); // round 1 is still hidden
    await assertFails(getDoc(doc(db('carol'), `${G}/picks/0_alice`)));
  });

  it('picks are final', async () => {
    await seedGame({ progress: { alice: 1 } });
    await env.withSecurityRulesDisabled(async (ctx) => seedPick(ctx.firestore(), 'alice', 0));
    await assertFails(updateDoc(doc(db('alice'), `${G}/picks/0_alice`), { value: 0 }));
    await assertFails(deleteDoc(doc(db('alice'), `${G}/picks/0_alice`)));
  });

  it('either person can end an open game, and nothing more can be played after', async () => {
    await seedGame();
    const end = (uid, over = {}) => updateDoc(doc(db(uid), G), { status: 'ended', endedAt: serverTimestamp(), endedBy: uid, ...over });
    await assertFails(end('bob', { endedBy: 'alice' }));
    await assertFails(end('carol'));
    await assertSucceeds(end('bob'));
    await assertFails(play('alice', 0));
    await assertFails(end('alice')); // already over
  });

  it('the inviter withdraws a game nobody has played; after play starts it stays', async () => {
    await seedGame();
    await assertFails(deleteDoc(doc(db('bob'), G)));
    await assertSucceeds(deleteDoc(doc(db('alice'), G)));
    await seedGame({ progress: { bob: 1 } });
    await assertFails(deleteDoc(doc(db('alice'), G)));
  });
});

describe('game sessions: free-text games (Finish My Sentence)', () => {
  const G = 'couples/c1/gameSessions/g1';
  const game = (over = {}) => ({
    kind: 'sentence', packId: 'sentence_v1', promptIds: ['a', 'b'], roundCount: 2, invitedBy: 'alice',
    progress: {}, status: 'open', createdAt: Timestamp.now(), ...over,
  });
  const seedSentence = (extra = {}) => seed((a) => setDoc(doc(a, G), game(extra)));
  const say = (uid, round, pick = { text: 'your smile' }) => {
    const d = db(uid);
    const b = writeBatch(d);
    b.update(doc(d, G), { [`progress.${uid}`]: round + 1 });
    b.set(doc(d, `${G}/picks/${round}_${uid}`), { ...pick, createdAt: serverTimestamp() });
    return b.commit();
  };

  it('a member can start a sentence game', async () => {
    await seed();
    await assertSucceeds(setDoc(doc(db('alice'), G), game({ createdAt: serverTimestamp() })));
  });

  it('answers are written words of 1 to 280 characters, nothing else', async () => {
    await seedSentence();
    await assertSucceeds(say('alice', 0));
    await seedSentence();
    await assertFails(say('alice', 0, { text: '' }));
    await assertFails(say('alice', 0, { text: 'x'.repeat(281) }));
    await assertFails(say('alice', 0, { text: 42 }));
    await assertFails(say('alice', 0, { value: 1 })); // a choice is not an answer here
    await assertFails(say('alice', 0, { text: 'hi', value: 1 }));
    await assertFails(say('alice', 0, { text: 'hi', extra: 'x' }));
    await seedSentence();
    await assertSucceeds(say('alice', 0, { text: 'x'.repeat(280) }));
  });

  it('choice games still refuse written answers', async () => {
    await seed((a) => setDoc(doc(a, G), game({ kind: 'wyr', packId: 'wyr_v1' })));
    await assertFails(say('alice', 0, { text: 'hello' }));
    await assertSucceeds(say('alice', 0, { value: 1 }));
  });

  it("a partner's written answer stays hidden until you have answered that round", async () => {
    await seedSentence({ progress: { alice: 1 } });
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), `${G}/picks/0_alice`), { text: 'secret words', createdAt: Timestamp.now() });
    });
    await assertSucceeds(getDoc(doc(db('alice'), `${G}/picks/0_alice`)));
    await assertFails(getDoc(doc(db('bob'), `${G}/picks/0_alice`)));
    await assertSucceeds(say('bob', 0, { text: 'mine too' }));
    await assertSucceeds(getDoc(doc(db('bob'), `${G}/picks/0_alice`)));
    await assertFails(getDoc(doc(db('carol'), `${G}/picks/0_alice`)));
  });
});

describe('game sessions: Couple Trivia (four options)', () => {
  const G = 'couples/c1/gameSessions/g1';
  const trivia = (over = {}) => ({
    kind: 'trivia', packId: 'trivia_v1', promptIds: ['a', 'b'], roundCount: 2, invitedBy: 'alice',
    progress: {}, status: 'open', createdAt: Timestamp.now(), ...over,
  });
  const answer = (uid, round, value) => {
    const d = db(uid);
    const b = writeBatch(d);
    b.update(doc(d, G), { [`progress.${uid}`]: round + 1 });
    b.set(doc(d, `${G}/picks/${round}_${uid}`), { value, createdAt: serverTimestamp() });
    return b.commit();
  };

  it('a member can start a trivia game', async () => {
    await seed();
    await assertSucceeds(setDoc(doc(db('alice'), G), trivia({ createdAt: serverTimestamp() })));
  });

  it('options 0 to 3 are valid, anything else is not', async () => {
    for (const value of [0, 1, 2, 3]) {
      await seed((a) => setDoc(doc(a, G), trivia()));
      await assertSucceeds(answer('alice', 0, value));
    }
    for (const value of [4, -1, 1.5, '2']) {
      await seed((a) => setDoc(doc(a, G), trivia()));
      await assertFails(answer('alice', 0, value));
    }
  });

  it('the subject and the guesser both answer, and the reveal is mutual', async () => {
    await seed((a) => setDoc(doc(a, G), trivia({ progress: { alice: 1 } })));
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), `${G}/picks/0_alice`), { value: 2, createdAt: Timestamp.now() });
    });
    await assertFails(getDoc(doc(db('bob'), `${G}/picks/0_alice`)));
    await assertSucceeds(answer('bob', 0, 3));
    await assertSucceeds(getDoc(doc(db('bob'), `${G}/picks/0_alice`)));
  });

  it('the other games still only take two options', async () => {
    await seed((a) => setDoc(doc(a, G), trivia({ kind: 'wyr', packId: 'wyr_v1' })));
    await assertFails(answer('alice', 0, 2));
    await seed((a) => setDoc(doc(a, G), trivia({ kind: 'likely', packId: 'likely_v1' })));
    await assertFails(answer('alice', 0, 3));
    await assertSucceeds(answer('alice', 0, 1));
  });
});

describe('game sessions: Draw & Guess (live)', () => {
  const G = 'couples/c1/gameSessions/g1';
  const R = (r) => `${G}/rounds/${r}`;
  const ago = (sec) => Timestamp.fromMillis(Date.now() - sec * 1000);
  const draw = (over = {}) => ({
    kind: 'draw', packId: 'draw_v1', promptIds: [], roundCount: 4, invitedBy: 'alice',
    progress: {}, status: 'open', createdAt: Timestamp.now(), ...over,
  });
  /** Seeds a draw game by alice; `rounds` maps round number -> fields (alice draws even rounds, bob odd). */
  const seedDraw = (rounds = {}, session = {}) => seed(async (a) => {
    await setDoc(doc(a, G), draw(session));
    for (const [r, f] of Object.entries(rounds)) {
      const drawerId = Number(r) % 2 === 0 ? 'alice' : 'bob';
      await setDoc(doc(a, R(r)), { drawerId, status: 'drawing', startedAt: Timestamp.now(), ...f });
      await setDoc(doc(a, `${R(r)}/secret/word`), { word: 'a penguin on a bike' });
    }
  });
  const startRound = (uid, r, { round = {}, word = { word: 'a penguin on a bike' }, secret = true } = {}) => {
    const d = db(uid);
    const b = writeBatch(d);
    b.set(doc(d, R(r)), { drawerId: uid, status: 'drawing', startedAt: serverTimestamp(), ...round });
    if (secret) b.set(doc(d, `${R(r)}/secret/word`), word);
    return b.commit();
  };
  const stroke = (over = {}) => ({ n: 0, c: 1, w: 1, pts: [10, 10, 500, 500, 990, 20], createdAt: serverTimestamp(), ...over });
  const guess = (over = {}) => ({ authorId: 'bob', text: 'penguin', createdAt: serverTimestamp(), ...over });

  it('a member starts a live game with no prompts and an even number of rounds', async () => {
    await seed();
    await assertSucceeds(setDoc(doc(db('alice'), G), draw({ createdAt: serverTimestamp() })));
    for (const over of [{ promptIds: ['a'] }, { roundCount: 3 }, { roundCount: 14 }, { invitedBy: 'bob' }]) {
      await seed();
      await assertFails(setDoc(doc(db('alice'), G), draw({ createdAt: serverTimestamp(), ...over })));
    }
  });

  it('whoever started the game draws the even rounds, the other person the odd ones, each with a secret word', async () => {
    await seedDraw();
    await assertFails(startRound('bob', 0)); // not bob's round
    await assertFails(startRound('carol', 0));
    await assertFails(startRound('alice', 0, { secret: false })); // the word comes with the round
    await assertFails(startRound('alice', 0, { round: { drawerId: 'bob' } }));
    await assertFails(startRound('alice', 0, { round: { startedAt: Timestamp.fromMillis(1) } }));
    await assertFails(startRound('alice', 0, { word: { word: '' } }));
    await assertSucceeds(startRound('alice', 0));
    await assertFails(startRound('alice', 0)); // it exists now
  });

  it('the next round starts only after the previous one is over, in turn, and never past the last', async () => {
    await seedDraw({ 0: {} });
    await assertFails(startRound('bob', 1)); // round 0 is still running
    await seedDraw({ 0: { status: 'solved', solvedAt: Timestamp.now() } });
    await assertFails(startRound('alice', 1)); // bob's turn
    await assertSucceeds(startRound('bob', 1));
    await seedDraw({ 0: { status: 'timeout' }, 1: { status: 'solved' }, 2: { status: 'timeout' }, 3: { status: 'timeout' } });
    await assertFails(startRound('alice', 4)); // only 4 rounds
    await seedDraw({}, { status: 'ended' });
    await assertFails(startRound('alice', 0));
  });

  it('other games have no rounds', async () => {
    await seedDraw({}, { kind: 'wyr', packId: 'wyr_v1', promptIds: ['a', 'b', 'c', 'd'] });
    await assertFails(startRound('alice', 0));
  });

  it('only the drawer reads the word while the round runs; both after it is over; nobody outside', async () => {
    await seedDraw({ 0: {} });
    await assertSucceeds(getDoc(doc(db('alice'), `${R(0)}/secret/word`)));
    await assertFails(getDoc(doc(db('bob'), `${R(0)}/secret/word`)));
    await assertFails(getDoc(doc(db('carol'), `${R(0)}/secret/word`)));
    await seedDraw({ 0: { status: 'solved' } });
    await assertSucceeds(getDoc(doc(db('bob'), `${R(0)}/secret/word`)));
    await seedDraw({ 0: { status: 'timeout' } });
    await assertSucceeds(getDoc(doc(db('bob'), `${R(0)}/secret/word`)));
    await assertFails(getDoc(doc(db('carol'), `${R(0)}/secret/word`)));
  });

  it('the word can only be written with its round, and never changed', async () => {
    await seedDraw({ 0: {} });
    await assertFails(setDoc(doc(db('alice'), `${R(0)}/secret/word`), { word: 'new' }));
    await assertFails(updateDoc(doc(db('alice'), `${R(0)}/secret/word`), { word: 'new' }));
    await assertFails(deleteDoc(doc(db('alice'), `${R(0)}/secret/word`)));
    await seedDraw();
    const d = db('alice');
    const b = writeBatch(d);
    b.set(doc(d, R(0)), { drawerId: 'alice', status: 'drawing', startedAt: serverTimestamp() });
    b.set(doc(d, `${R(0)}/secret/other`), { word: 'x' });
    await assertFails(b.commit());
  });

  it('only the drawer draws, only valid strokes, only while the round runs', async () => {
    await seedDraw({ 0: {} });
    await assertSucceeds(setDoc(doc(db('alice'), `${R(0)}/strokes/0`), stroke()));
    await assertFails(setDoc(doc(db('bob'), `${R(0)}/strokes/1`), stroke({ n: 1 })));
    await assertFails(setDoc(doc(db('carol'), `${R(0)}/strokes/1`), stroke({ n: 1 })));
    for (const [id, over] of [
      ['1', { n: 2 }], ['1', { c: 6 }], ['1', { w: 3 }], ['1', { c: -1 }], ['1', { pts: [] }], ['1', { pts: [5, 5, 6] }],
      ['1', { pts: Array(802).fill(1) }], ['1', { extra: 1 }], ['1', { createdAt: Timestamp.fromMillis(1) }], ['200', { n: 200 }], ['x', { n: 0 }],
    ]) {
      await assertFails(setDoc(doc(db('alice'), `${R(0)}/strokes/${id}`), stroke({ n: Number(id), ...over })));
    }
    await assertSucceeds(setDoc(doc(db('alice'), `${R(0)}/strokes/1`), stroke({ n: 1, pts: Array(800).fill(5) })));
  });

  it('nothing is drawn after the round is over or its time (plus 5 seconds of slack) is up', async () => {
    await seedDraw({ 0: { startedAt: ago(100) } });
    await assertFails(setDoc(doc(db('alice'), `${R(0)}/strokes/0`), stroke()));
    await seedDraw({ 0: { startedAt: ago(78) } });
    await assertSucceeds(setDoc(doc(db('alice'), `${R(0)}/strokes/0`), stroke()));
    await seedDraw({ 0: { status: 'solved' } });
    await assertFails(setDoc(doc(db('alice'), `${R(0)}/strokes/0`), stroke()));
  });

  it('the drawer can undo a stroke, the guesser cannot touch the drawing, both see it', async () => {
    await seedDraw({ 0: {} });
    await env.withSecurityRulesDisabled(async (ctx) => setDoc(doc(ctx.firestore(), `${R(0)}/strokes/0`), { n: 0, c: 1, w: 1, pts: [1, 2], createdAt: Timestamp.now() }));
    await assertSucceeds(getDoc(doc(db('bob'), `${R(0)}/strokes/0`)));
    await assertFails(getDoc(doc(db('carol'), `${R(0)}/strokes/0`)));
    await assertFails(deleteDoc(doc(db('bob'), `${R(0)}/strokes/0`)));
    await assertFails(updateDoc(doc(db('alice'), `${R(0)}/strokes/0`), { c: 2 }));
    await assertSucceeds(deleteDoc(doc(db('alice'), `${R(0)}/strokes/0`)));
  });

  it('the other person guesses: short text, as themself, while the round runs; the drawer cannot', async () => {
    await seedDraw({ 0: {} });
    await assertSucceeds(setDoc(doc(db('bob'), `${R(0)}/guesses/g1`), guess()));
    await assertFails(setDoc(doc(db('alice'), `${R(0)}/guesses/g2`), guess({ authorId: 'alice' })));
    await assertFails(setDoc(doc(db('bob'), `${R(0)}/guesses/g3`), guess({ authorId: 'alice' })));
    await assertFails(setDoc(doc(db('bob'), `${R(0)}/guesses/g4`), guess({ text: '' })));
    await assertFails(setDoc(doc(db('bob'), `${R(0)}/guesses/g5`), guess({ text: 'x'.repeat(41) })));
    await assertFails(setDoc(doc(db('bob'), `${R(0)}/guesses/g6`), guess({ extra: 1 })));
    await assertFails(setDoc(doc(db('bob'), `${R(0)}/guesses/g7`), guess({ createdAt: Timestamp.fromMillis(1) })));
    await assertFails(setDoc(doc(db('carol'), `${R(0)}/guesses/g8`), guess({ authorId: 'carol' })));
    await assertSucceeds(getDoc(doc(db('alice'), `${R(0)}/guesses/g1`)));
    await assertFails(getDoc(doc(db('carol'), `${R(0)}/guesses/g1`)));
    await assertFails(updateDoc(doc(db('bob'), `${R(0)}/guesses/g1`), { text: 'x' }));
    await assertFails(deleteDoc(doc(db('bob'), `${R(0)}/guesses/g1`)));
  });

  it('no guesses after the round is solved or out of time', async () => {
    await seedDraw({ 0: { status: 'solved' } });
    await assertFails(setDoc(doc(db('bob'), `${R(0)}/guesses/g1`), guess()));
    await seedDraw({ 0: { startedAt: ago(100) } });
    await assertFails(setDoc(doc(db('bob'), `${R(0)}/guesses/g1`), guess()));
  });

  it('the drawer marks the round solved (once, in time); the guesser cannot', async () => {
    await seedDraw({ 0: {} });
    await assertFails(updateDoc(doc(db('bob'), R(0)), { status: 'solved', solvedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('alice'), R(0)), { status: 'solved' })); // no stamp
    await assertFails(updateDoc(doc(db('alice'), R(0)), { status: 'solved', solvedAt: Timestamp.fromMillis(1) }));
    await assertFails(updateDoc(doc(db('alice'), R(0)), { status: 'solved', solvedAt: serverTimestamp(), drawerId: 'bob' }));
    await assertSucceeds(updateDoc(doc(db('alice'), R(0)), { status: 'solved', solvedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('alice'), R(0)), { status: 'timeout', endedAt: serverTimestamp() })); // over
    await seedDraw({ 0: { startedAt: ago(100) } });
    await assertFails(updateDoc(doc(db('alice'), R(0)), { status: 'solved', solvedAt: serverTimestamp() })); // too late
  });

  it('a round times out for either of us once 75 seconds are up; the drawer can give up any time', async () => {
    await seedDraw({ 0: { startedAt: ago(10) } });
    await assertFails(updateDoc(doc(db('bob'), R(0)), { status: 'timeout', endedAt: serverTimestamp() })); // too early
    await assertFails(updateDoc(doc(db('carol'), R(0)), { status: 'timeout', endedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(db('alice'), R(0)), { status: 'timeout', endedAt: serverTimestamp() })); // gives up
    await seedDraw({ 0: { startedAt: ago(80) } });
    await assertSucceeds(updateDoc(doc(db('bob'), R(0)), { status: 'timeout', endedAt: serverTimestamp() }));
    await seedDraw({ 0: { startedAt: ago(80) } });
    await assertSucceeds(updateDoc(doc(db('alice'), R(0)), { status: 'timeout', endedAt: serverTimestamp() }));
    await seedDraw({ 0: { startedAt: ago(80) } });
    await assertFails(updateDoc(doc(db('bob'), R(0)), { status: 'timeout', endedAt: Timestamp.fromMillis(1) }));
    await assertFails(deleteDoc(doc(db('alice'), R(0))));
  });

  it("each of us stamps our own presence, only while the game is on, and never the other's", async () => {
    await seedDraw();
    await assertSucceeds(updateDoc(doc(db('alice'), G), { 'presence.alice': serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(db('alice'), G), { 'presence.alice': serverTimestamp() })); // again
    await assertFails(updateDoc(doc(db('alice'), G), { 'presence.bob': serverTimestamp() }));
    await assertFails(updateDoc(doc(db('alice'), G), { 'presence.alice': Timestamp.fromMillis(1) }));
    await assertFails(updateDoc(doc(db('carol'), G), { 'presence.carol': serverTimestamp() }));
    await assertFails(updateDoc(doc(db('alice'), G), { 'presence.alice': serverTimestamp(), roundCount: 2 }));
    await seedDraw({}, { kind: 'wyr', packId: 'wyr_v1', promptIds: ['a', 'b', 'c', 'd'] });
    await assertFails(updateDoc(doc(db('alice'), G), { 'presence.alice': serverTimestamp() }));
    await seedDraw({}, { finishedAt: Timestamp.now() });
    await assertFails(updateDoc(doc(db('alice'), G), { 'presence.alice': serverTimestamp() }));
  });

  it('the game is finished once the last round is over, by either of us, once', async () => {
    const finish = (uid) => updateDoc(doc(db(uid), G), { finishedAt: serverTimestamp() });
    await seedDraw({ 0: { status: 'solved' } });
    await assertFails(finish('alice')); // round 3 does not exist
    await seedDraw({ 3: { status: 'drawing' } });
    await assertFails(finish('bob')); // still running
    await seedDraw({ 3: { status: 'timeout' } });
    await assertFails(updateDoc(doc(db('bob'), G), { finishedAt: Timestamp.fromMillis(1) }));
    await assertFails(finish('carol'));
    await assertSucceeds(finish('bob'));
    await assertFails(finish('alice')); // already finished
    await seedDraw({ 3: { status: 'solved' } });
    await assertSucceeds(finish('alice'));
  });

  it('a live game can be ended early, and withdrawn only before any round started', async () => {
    await seedDraw();
    await assertSucceeds(updateDoc(doc(db('bob'), G), { status: 'ended', endedAt: serverTimestamp(), endedBy: 'bob' }));
    await seedDraw();
    await assertFails(deleteDoc(doc(db('bob'), G)));
    await assertSucceeds(deleteDoc(doc(db('alice'), G)));
    await seedDraw({ 0: {} });
    await assertFails(deleteDoc(doc(db('alice'), G)));
  });

  it('a live game takes no picks', async () => {
    await seedDraw();
    const d = db('alice');
    const b = writeBatch(d);
    b.update(doc(d, G), { 'progress.alice': 1 });
    b.set(doc(d, `${G}/picks/0_alice`), { value: 1, createdAt: serverTimestamp() });
    await assertFails(b.commit());
  });
});

describe('bucket list', () => {
  const B = 'couples/c1/bucketItems/b1';
  const photo = (n = 1) => `https://res.cloudinary.com/demo/image/upload/v123/couples/c1/albums/a1/p${n}.jpg`;
  const item = (over = {}) => ({
    title: 'See the northern lights', category: 'places', note: null, done: false, photoUrls: [],
    createdBy: 'alice', createdAt: serverTimestamp(), ...over,
  });
  const seedItem = (over = {}) => seed((a) => setDoc(doc(a, B), item({ createdAt: Timestamp.now(), ...over })));

  it('either of us adds an item as themself, open, with a valid shape', async () => {
    await seed();
    await assertSucceeds(setDoc(doc(db('alice'), B), item()));
    await seed();
    await assertSucceeds(setDoc(doc(db('bob'), B), item({ createdBy: 'bob', note: 'In winter', category: 'dreams' })));
    for (const over of [
      { createdBy: 'bob' }, { done: true, doneAt: serverTimestamp(), doneBy: 'alice' }, { title: '' }, { title: 'x'.repeat(81) },
      { category: 'money' }, { note: 'x'.repeat(501) }, { photoUrls: 'a' }, { extra: 1 }, { createdAt: Timestamp.fromMillis(1) },
      { doneAt: serverTimestamp() },
    ]) {
      await seed();
      await assertFails(setDoc(doc(db('alice'), B), item(over)));
    }
    await seed();
    await assertFails(setDoc(doc(db('carol'), B), item({ createdBy: 'carol' })));
  });

  it('photos are this couple\'s album photos, at most 4', async () => {
    await seed();
    await assertSucceeds(setDoc(doc(db('alice'), B), item({ photoUrls: [photo(1), photo(2), photo(3), photo(4)] })));
    for (const urls of [
      [photo(1), photo(2), photo(3), photo(4), photo(5)],
      ['https://evil.example/x.jpg'],
      [photo(1), 'https://res.cloudinary.com/demo/image/upload/v1/couples/OTHER/albums/a1/p.jpg'],
      [photo(1), photo(2), photo(3), 'https://res.cloudinary.com/demo/image/upload/v1/couples/c1/moments/m/media'],
      [photo(1), photo(2), photo(3), photo(4).replace('c1', 'c2')],
      [42],
    ]) {
      await seed();
      await assertFails(setDoc(doc(db('alice'), B), item({ photoUrls: urls })));
    }
  });

  it('only the couple reads the list', async () => {
    await seedItem();
    await assertSucceeds(getDoc(doc(db('bob'), B)));
    await assertFails(getDoc(doc(db('carol'), B)));
    await assertFails(getDoc(doc(anon(), B)));
  });

  it('either of us can edit the words and photos; nothing else about it', async () => {
    await seedItem();
    await assertSucceeds(updateDoc(doc(db('bob'), B), { title: 'Chase the northern lights', category: 'dreams', note: 'Iceland?', photoUrls: [photo(1)] }));
    await assertFails(updateDoc(doc(db('bob'), B), { createdBy: 'bob' }));
    await assertFails(updateDoc(doc(db('bob'), B), { createdAt: Timestamp.now() }));
    await assertFails(updateDoc(doc(db('bob'), B), { title: '' }));
    await assertFails(updateDoc(doc(db('bob'), B), { photoUrls: ['https://evil.example/x.jpg'] }));
    await assertFails(updateDoc(doc(db('carol'), B), { title: 'hijack' }));
  });

  it('ticking off is stamped with the time and by me, and un-ticking clears it', async () => {
    await seedItem();
    await assertFails(updateDoc(doc(db('bob'), B), { done: true })); // no stamp
    await assertFails(updateDoc(doc(db('bob'), B), { done: true, doneAt: Timestamp.fromMillis(1), doneBy: 'bob' }));
    await assertFails(updateDoc(doc(db('bob'), B), { done: true, doneAt: serverTimestamp(), doneBy: 'alice' }));
    await assertSucceeds(updateDoc(doc(db('bob'), B), { done: true, doneAt: serverTimestamp(), doneBy: 'bob' }));
    await assertFails(updateDoc(doc(db('alice'), B), { doneBy: 'alice' })); // the stamp is not rewritten while done
    await assertFails(updateDoc(doc(db('alice'), B), { doneAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(db('alice'), B), { title: 'Done, and renamed' })); // other edits keep the stamp
    await assertFails(updateDoc(doc(db('alice'), B), { done: false })); // an open item has no stamp
    await assertSucceeds(updateDoc(doc(db('alice'), B), { done: false, doneAt: deleteField(), doneBy: deleteField() }));
  });

  it('an open item cannot carry a done stamp', async () => {
    await seedItem();
    await assertFails(updateDoc(doc(db('bob'), B), { doneAt: serverTimestamp(), doneBy: 'bob' }));
  });

  it('either of us can remove an item, nobody else', async () => {
    await seedItem();
    await assertFails(deleteDoc(doc(db('carol'), B)));
    await assertSucceeds(deleteDoc(doc(db('bob'), B)));
  });
});

describe('weekly wrapped reads', () => {
  // The exact queries the app runs for one week (see WrappedRepository): single-field ranges only.
  const from = Timestamp.fromMillis(Date.UTC(2026, 11, 14));
  const to = Timestamp.fromMillis(Date.UTC(2026, 11, 21));
  const at = Timestamp.fromMillis(Date.UTC(2026, 11, 16, 10));
  const week = (d, path, field) => getDocs(query(collection(d, path), where(field, '>=', from), where(field, '<', to), limit(300)));
  const queries = (uid) => {
    const d = db(uid);
    return [
      getDocs(query(collection(d, 'couples/c1/questions'), where(documentId(), '>=', '2026-10-22'), where(documentId(), '<=', '2026-12-20'), limit(60))),
      week(d, 'couples/c1/moments', 'createdAt'),
      week(d, 'couples/c1/gameSessions', 'createdAt'),
      week(d, 'couples/c1/quizSessions', 'createdAt'),
      week(d, 'couples/c1/milestones', 'createdAt'),
      week(d, 'couples/c1/bucketItems', 'doneAt'),
      getDocs(collection(d, 'couples/c1/gameSessions/g1/rounds')),
    ];
  };

  it('both of us can run every query, and see the right documents', async () => {
    await seed(async (a) => {
      await setDoc(doc(a, 'couples/c1/questions/2026-12-19'), { text: 'q', revealed: true, answeredBy: ['alice', 'bob'], createdAt: at });
      await setDoc(doc(a, 'couples/c1/questions/2026-12-25'), { text: 'later', revealed: false, answeredBy: [], createdAt: at });
      await setDoc(doc(a, 'couples/c1/moments/m1'), { authorId: 'alice', createdAt: at, reactions: {} });
      await setDoc(doc(a, 'couples/c1/moments/m2'), { authorId: 'bob', createdAt: Timestamp.fromMillis(Date.UTC(2026, 11, 1)), reactions: {} });
      await setDoc(doc(a, 'couples/c1/gameSessions/g1'), { kind: 'draw', createdAt: at });
      await setDoc(doc(a, 'couples/c1/gameSessions/g1/rounds/0'), { drawerId: 'alice', status: 'solved', startedAt: at });
      await setDoc(doc(a, 'couples/c1/bucketItems/b1'), { title: 'x', done: true, doneAt: at, createdAt: at });
    });
    for (const uid of ['alice', 'bob']) {
      const [q, m, g, quiz, ms, b, rounds] = await Promise.all(queries(uid).map((p) => assertSucceeds(p)));
      assert.deepEqual(q.docs.map((x) => x.id), ['2026-12-19']); // not past the week's end
      assert.deepEqual(m.docs.map((x) => x.id), ['m1']); // the other one is outside the week
      assert.equal(g.size, 1);
      assert.equal(quiz.size, 0);
      assert.equal(ms.size, 0);
      assert.equal(b.size, 1);
      assert.equal(rounds.size, 1);
    }
  });

  it('nobody outside the couple can read any of it', async () => {
    await seed();
    for (const p of queries('carol')) await assertFails(p);
    for (const p of queries('dave')) await assertFails(p);
  });
});

describe('game sessions: date nights', () => {
  const D = 'couples/c1/gameSessions/d1';
  const date = (over = {}) => ({
    kind: 'date', packId: 'cozy_v1', promptIds: [], roundCount: 6, invitedBy: 'alice', progress: {},
    status: 'open', createdAt: serverTimestamp(), step: 0, children: {}, ...over,
  });
  const child = (over = {}) => ({
    kind: 'wyr', packId: 'wyr_v1', promptIds: ['w01', 'w02', 'w03'], roundCount: 3, invitedBy: 'bob', progress: {},
    status: 'open', createdAt: serverTimestamp(), partOf: 'd1', ...over,
  });
  const seedDate = (over = {}, extra) => seed(async (a) => {
    await setDoc(doc(a, D), { ...date(over), createdAt: Timestamp.now() });
    if (extra) await extra(a);
  });
  /** Creates the step's game and attaches it to the date in one write, as the app does. */
  const startStep = (uid, { id = 'c1g', key = '0', game = {}, attach = true, create = true, dateId = 'd1' } = {}) => {
    const d = db(uid);
    const b = writeBatch(d);
    if (create) b.set(doc(d, `couples/c1/gameSessions/${id}`), child({ invitedBy: uid, partOf: dateId, ...game }));
    if (attach) b.update(doc(d, `couples/c1/gameSessions/${dateId}`), { [`children.${key}`]: id });
    return b.commit();
  };

  it('a member starts a date night at its first step, with nothing attached', async () => {
    await seed();
    await assertSucceeds(setDoc(doc(db('alice'), D), date()));
    for (const over of [
      { step: 1 }, { children: { 0: 'x' } }, { promptIds: ['a'] }, { roundCount: 1 }, { roundCount: 13 },
      { partOf: 'd0' }, { invitedBy: 'bob' },
    ]) {
      await seed();
      await assertFails(setDoc(doc(db('alice'), D), date(over)));
    }
    await seed();
    const { step, ...noStep } = date();
    await assertFails(setDoc(doc(db('alice'), D), noStep));
  });

  it('only a date has steps', async () => {
    await seed();
    const { partOf, ...plain } = child({ invitedBy: 'alice' });
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/gameSessions/w1'), { ...plain, step: 0 }));
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/gameSessions/w1'), { ...plain, children: {} }));
    await assertSucceeds(setDoc(doc(db('alice'), 'couples/c1/gameSessions/w1'), plain));
  });

  it("a step's game is created and attached to the date in one write", async () => {
    await seedDate();
    await assertSucceeds(startStep('bob'));
    await seedDate();
    await assertFails(startStep('bob', { attach: false })); // a game can't claim a date on its own
    await seedDate();
    await assertFails(startStep('bob', { create: false })); // nor can a date point at a game that isn't there
    await seedDate();
    await assertFails(startStep('bob', { key: '1' })); // not the step we're on
    await seedDate();
    await assertFails(startStep('bob', { game: { kind: 'date' } }));
    await assertFails(startStep('carol'));
  });

  it('a step gets one game: a second one is refused', async () => {
    await seedDate({ children: { 0: 'first' } });
    await assertFails(startStep('bob', { id: 'second' }));
  });

  it('a game can only be part of an open date', async () => {
    await seedDate({ status: 'ended' });
    await assertFails(startStep('bob'));
    const { partOf, ...notADate } = child();
    await seedDate({}, (a) => setDoc(doc(a, 'couples/c1/gameSessions/w9'), { ...notADate, createdAt: Timestamp.now(), children: {} }));
    await assertFails(startStep('bob', { dateId: 'w9' })); // not a date
  });

  it('either of us moves on one step at a time; the last step finishes the date', async () => {
    await seedDate();
    await assertSucceeds(updateDoc(doc(db('bob'), D), { step: 1 }));
    await assertFails(updateDoc(doc(db('bob'), D), { step: 3 }));
    await assertFails(updateDoc(doc(db('bob'), D), { step: 0 }));
    await assertFails(updateDoc(doc(db('bob'), D), { step: 2, finishedAt: serverTimestamp() })); // not the last
    await assertFails(updateDoc(doc(db('carol'), D), { step: 2 }));
    await seedDate({ step: 5 });
    await assertFails(updateDoc(doc(db('alice'), D), { step: 6 })); // the last one must finish it
    await assertFails(updateDoc(doc(db('alice'), D), { step: 6, finishedAt: Timestamp.fromMillis(1) }));
    await assertSucceeds(updateDoc(doc(db('alice'), D), { step: 6, finishedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('alice'), D), { step: 7 }));
  });

  it('nothing changes on a finished date, except that it shows as finished', async () => {
    await seedDate({ step: 6, finishedAt: Timestamp.now() });
    await assertFails(updateDoc(doc(db('alice'), D), { 'presence.alice': serverTimestamp() }));
    await assertFails(startStep('bob', { key: '6' }));
  });

  it('each of us stamps presence on a date', async () => {
    await seedDate();
    await assertSucceeds(updateDoc(doc(db('alice'), D), { 'presence.alice': serverTimestamp() }));
    await assertFails(updateDoc(doc(db('alice'), D), { 'presence.bob': serverTimestamp() }));
  });

  it('a date can be withdrawn before any game was attached, and ended any time', async () => {
    await seedDate();
    await assertSucceeds(deleteDoc(doc(db('alice'), D)));
    await seedDate({ children: { 0: 'g' } });
    await assertFails(deleteDoc(doc(db('alice'), D)));
    await assertSucceeds(updateDoc(doc(db('bob'), D), { status: 'ended', endedAt: serverTimestamp(), endedBy: 'bob' }));
  });
});

describe('chat messages', () => {
  const M = 'couples/c1/messages';
  const mediaPath = (uid = 'alice', id = 'p1', cid = 'c1') => `couples/${cid}/chat/${uid}/${id}`;
  const textMsg = (over = {}) => ({ authorId: 'alice', kind: 'text', text: 'hello', createdAt: serverTimestamp(), ...over });
  const photoMsg = (over = {}, id = 'p1') => ({
    authorId: 'alice', kind: 'photo', mediaPath: mediaPath('alice', id),
    mediaUrl: `https://res.cloudinary.com/demo/image/upload/v1700000000/${mediaPath('alice', id)}.jpg`,
    width: 1200, height: 800, createdAt: serverTimestamp(), ...over,
  });
  const without = (o, ...keys) => Object.fromEntries(Object.entries(o).filter(([k]) => !keys.includes(k)));
  const send = (uid, id, data) => setDoc(doc(db(uid), `${M}/${id}`), data);
  beforeEach(() => seed());

  it('a member sends a text message as themself, and the partner can read it', async () => {
    await assertSucceeds(send('alice', 'm1', textMsg()));
    await assertSucceeds(getDoc(doc(db('bob'), `${M}/m1`)));
    await assertSucceeds(send('bob', 'm2', textMsg({ authorId: 'bob', text: 'hi back' })));
    await assertSucceeds(send('alice', 'm3', textMsg({ text: 'x'.repeat(2000) })));
  });

  it('text messages are refused when forged, blank, too long, edited-in, or built wrong', async () => {
    await assertFails(send('alice', 'a1', textMsg({ authorId: 'bob' }))); // as the partner
    await assertFails(send('alice', 'a2', textMsg({ createdAt: Timestamp.fromMillis(1) }))); // client clock
    await assertFails(send('alice', 'a3', textMsg({ text: '' })));
    await assertFails(send('alice', 'a4', textMsg({ text: '   \n\t ' }))); // only whitespace
    await assertFails(send('alice', 'a5', textMsg({ text: 'x'.repeat(2001) })));
    await assertFails(send('alice', 'a6', textMsg({ text: 42 })));
    await assertFails(send('alice', 'a7', without(textMsg(), 'text')));
    await assertFails(send('alice', 'a8', without(textMsg(), 'kind')));
    await assertFails(send('alice', 'a9', textMsg({ kind: 'voice' })));
    await assertFails(send('alice', 'b1', textMsg({ seen: true }))); // extra field
    await assertFails(send('alice', 'b2', textMsg({ mediaUrl: 'https://res.cloudinary.com/demo/image/upload/x.jpg' }))); // media on a text message
    await assertFails(send('alice', 'b3', textMsg({ width: 10 })));
  });

  it('the length limit counts UTF-16 code units, exactly like Dart\'s String.length: an emoji counts as two', async () => {
    await assertSucceeds(send('alice', 'e1', textMsg({ text: 'a'.repeat(2000) })));
    await assertSucceeds(send('alice', 'e2', textMsg({ text: 'অ'.repeat(2000) }))); // Bengali: one unit per letter
    await assertSucceeds(send('alice', 'e3', textMsg({ text: '💞'.repeat(1000) }))); // 1000 emoji = 2000 units
    await assertFails(send('alice', 'e4', textMsg({ text: '💞'.repeat(1001) })));
    await assertFails(send('alice', 'e5', textMsg({ text: 'a'.repeat(2001) })));
  });

  it('outsiders, guests and ended couples cannot send or read', async () => {
    await assertFails(send('carol', 'c1', textMsg({ authorId: 'carol' })));
    await assertFails(setDoc(doc(anon(), `${M}/c2`), textMsg()));
    await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), `${M}/old`), { authorId: 'bob', kind: 'text', text: 'hey', createdAt: Timestamp.now() }));
    await assertFails(getDoc(doc(db('carol'), `${M}/old`)));
    await assertFails(getDoc(doc(anon(), `${M}/old`)));
    await assertFails(getDocs(collection(db('carol'), M)));
    await env.withSecurityRulesDisabled((ctx) => updateDoc(doc(ctx.firestore(), 'couples/c1'), { status: 'ended' }));
    await assertFails(send('alice', 'c3', textMsg()));
    await assertFails(getDoc(doc(db('alice'), `${M}/old`)));
    await assertFails(deleteDoc(doc(db('bob'), `${M}/old`)));
  });

  it('a photo message must carry its own Cloudinary path, URL and size', async () => {
    await assertSucceeds(send('alice', 'p1', photoMsg()));
    await assertSucceeds(send('alice', 'p2', photoMsg({ mediaUrl: `https://res.cloudinary.com/demo/image/upload/${mediaPath('alice', 'p2')}` }, 'p2'))); // no version, no extension
    await assertSucceeds(send('alice', 'p3', photoMsg({ mediaUrl: `https://res.cloudinary.com/demo/image/authenticated/v9/${mediaPath('alice', 'p3')}.jpg` }, 'p3'))); // private media
    await assertFails(send('alice', 'p4', photoMsg({ mediaUrl: `https://res.cloudinary.com/demo/image/authenticated/s--Ab12Cd34--/v9/${mediaPath('alice', 'p4')}.jpg` }, 'p4'))); // never a signed URL
  });

  it('photo messages are refused with someone else\'s path, a foreign URL, bad sizes, or extra text', async () => {
    await assertFails(send('alice', 'p1', photoMsg({ mediaPath: mediaPath('bob', 'p1') }))); // the partner's folder
    await assertFails(send('alice', 'p1', photoMsg({ mediaPath: mediaPath('alice', 'other') }))); // another message's file
    await assertFails(send('alice', 'p1', photoMsg({ mediaPath: mediaPath('alice', 'p1', 'c2') }))); // another couple
    await assertFails(send('alice', 'p1', photoMsg({ mediaUrl: 'https://evil.example/x.jpg' })));
    await assertFails(send('alice', 'p1', photoMsg({ mediaUrl: `https://res.cloudinary.com/demo/image/upload/v1/${mediaPath('alice', 'other')}.jpg` }))); // URL of a different file
    await assertFails(send('alice', 'p1', photoMsg({ mediaUrl: `https://res.cloudinary.com/demo/video/upload/v1/${mediaPath('alice', 'p1')}.mp4` }))); // video, not image
    await assertFails(send('alice', 'p1', photoMsg({ mediaUrl: `http://res.cloudinary.com/demo/image/upload/v1/${mediaPath('alice', 'p1')}.jpg` }))); // not https
    await assertFails(send('alice', 'p1', without(photoMsg(), 'width')));
    await assertFails(send('alice', 'p1', without(photoMsg(), 'height')));
    await assertFails(send('alice', 'p1', photoMsg({ width: 0 })));
    await assertFails(send('alice', 'p1', photoMsg({ height: 10001 })));
    await assertFails(send('alice', 'p1', photoMsg({ width: 12.5 })));
    await assertFails(send('alice', 'p1', photoMsg({ text: 'a caption' }))); // no captions in v1
    await assertFails(send('alice', 'p1', photoMsg({ authorId: 'bob' })));
    await assertFails(send('alice', 'p1', photoMsg({ createdAt: Timestamp.fromMillis(1) })));
    // The message id is part of the media path, so it must look like one.
    await assertFails(send('alice', 'bad-id', photoMsg({ mediaPath: mediaPath('alice', 'bad-id'), mediaUrl: `https://res.cloudinary.com/demo/image/upload/v1/${mediaPath('alice', 'bad-id')}.jpg` })));
    await assertFails(send('alice', 'x'.repeat(41), photoMsg({ mediaPath: mediaPath('alice', 'x'.repeat(41)), mediaUrl: `https://res.cloudinary.com/demo/image/upload/v1/${mediaPath('alice', 'x'.repeat(41))}.jpg` })));
  });

  it('a message can never be edited, by anyone, and cannot be replaced by a re-send', async () => {
    await assertSucceeds(send('alice', 'm1', textMsg()));
    await assertFails(updateDoc(doc(db('alice'), `${M}/m1`), { text: 'changed' }));
    await assertFails(updateDoc(doc(db('alice'), `${M}/m1`), { authorId: 'bob' }));
    await assertFails(updateDoc(doc(db('bob'), `${M}/m1`), { text: 'forged' }));
    await assertFails(setDoc(doc(db('alice'), `${M}/m1`), textMsg({ text: 'rewritten' }))); // overwrite = update
    await assertSucceeds(send('alice', 'p1', photoMsg()));
    await assertFails(updateDoc(doc(db('alice'), `${M}/p1`), { width: 5 }));
  });

  it('only the author can unsend; the partner and outsiders cannot', async () => {
    await assertSucceeds(send('alice', 'm1', textMsg()));
    await assertFails(deleteDoc(doc(db('bob'), `${M}/m1`)));
    await assertFails(deleteDoc(doc(db('carol'), `${M}/m1`)));
    await assertFails(deleteDoc(doc(anon(), `${M}/m1`)));
    await assertSucceeds(deleteDoc(doc(db('alice'), `${M}/m1`)));
    const gone = await getDoc(doc(db('bob'), `${M}/m1`));
    if (gone.exists()) throw new Error('an unsent message must be gone for the partner');
  });

  it('the live "latest 30" query is allowed for members, refused for outsiders', async () => {
    await seed(async (a) => {
      for (let i = 0; i < 3; i++) await setDoc(doc(a, `${M}/m${i}`), { authorId: 'bob', kind: 'text', text: `t${i}`, createdAt: Timestamp.fromMillis(1_000_000 + i) });
    });
    const latest = (uid) => getDocs(query(collection(db(uid), M), orderBy('createdAt', 'desc'), limit(30)));
    const page = await assertSucceeds(latest('alice'));
    if (page.docs.map((d) => d.id).join() !== 'm2,m1,m0') throw new Error('newest first');
    await assertSucceeds(latest('bob'));
    await assertFails(latest('carol'));
    await assertFails(getDocs(query(collection(anon(), M), orderBy('createdAt', 'desc'), limit(30))));
  });
});

describe('chat state', () => {
  const S = (uid) => `couples/c1/chatState/${uid}`;
  beforeEach(() => seed());

  it('you write your own read time (server time) and mute; the partner can read both', async () => {
    await assertSucceeds(setDoc(doc(db('alice'), S('alice')), { lastReadAt: serverTimestamp() }));
    await assertSucceeds(setDoc(doc(db('alice'), S('alice')), { muted: true }, { merge: true }));
    await assertSucceeds(updateDoc(doc(db('alice'), S('alice')), { lastReadAt: serverTimestamp(), muted: false }));
    const seen = await getDoc(doc(db('bob'), S('alice')));
    if (seen.data().muted !== false || !seen.data().lastReadAt) throw new Error('the partner sees Seen and mute');
    await assertSucceeds(setDoc(doc(db('bob'), S('bob')), { muted: true })); // a fresh document without a read time
  });

  it('you cannot write the partner\'s state, a made-up read time, extra fields, or a non-boolean mute', async () => {
    await assertFails(setDoc(doc(db('alice'), S('bob')), { lastReadAt: serverTimestamp() })); // pretending bob read it
    await assertFails(setDoc(doc(db('alice'), S('bob')), { muted: true }));
    await assertFails(setDoc(doc(db('alice'), S('alice')), { lastReadAt: Timestamp.now() })); // client clock
    await assertFails(setDoc(doc(db('alice'), S('alice')), { lastReadAt: Timestamp.fromMillis(Date.now() + 3600_000) })); // the future
    await assertFails(setDoc(doc(db('alice'), S('alice')), { lastReadAt: serverTimestamp(), lastMessageId: 'm9' }));
    await assertFails(setDoc(doc(db('alice'), S('alice')), { muted: 'yes' }));
    await assertFails(setDoc(doc(db('alice'), S('alice')), { muted: null }));
    await assertSucceeds(setDoc(doc(db('alice'), S('alice')), { lastReadAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('alice'), S('alice')), { lastReadAt: Timestamp.fromMillis(5) })); // moving it back
    await assertFails(updateDoc(doc(db('alice'), S('alice')), { lastReadAt: deleteField() })); // clearing it
    await assertFails(updateDoc(doc(db('bob'), S('alice')), { muted: true })); // the partner muting for you
    await assertFails(deleteDoc(doc(db('alice'), S('alice'))));
  });

  it('outsiders, guests and ended couples have no access', async () => {
    await assertSucceeds(setDoc(doc(db('alice'), S('alice')), { muted: true }));
    await assertFails(getDoc(doc(db('carol'), S('alice'))));
    await assertFails(getDoc(doc(anon(), S('alice'))));
    await assertFails(setDoc(doc(db('carol'), S('carol')), { muted: true }));
    await env.withSecurityRulesDisabled((ctx) => updateDoc(doc(ctx.firestore(), 'couples/c1'), { status: 'ended' }));
    await assertFails(getDoc(doc(db('alice'), S('alice'))));
    await assertFails(setDoc(doc(db('alice'), S('alice')), { muted: false }));
  });
});

describe('chat unread count from the live latest-30 page', () => {
  // The app shows an unread badge without any extra index or counter: it counts, in the latest 30
  // messages it already listens to, the partner's messages newer than my lastReadAt ("30+" if all 30 are).
  // Unsend deletes the document with no placeholder, so a deleted message must simply drop out of the page.
  // This is the contract the repository in the app implements (and tests again on its own).
  const M = 'couples/c1/messages';
  const T0 = 1_700_000_000_000;
  const at = (i) => Timestamp.fromMillis(T0 + i * 1000);
  function unreadInPage(docs, me, lastReadMillis) {
    const count = docs.filter((d) => d.authorId !== me && d.createdAt.toMillis() > lastReadMillis).length;
    return { count, capped: docs.length === 30 && count === 30 };
  }
  const latest30 = async (uid) => (await getDocs(query(collection(db(uid), M), orderBy('createdAt', 'desc'), limit(30)))).docs.map((d) => ({ id: d.id, ...d.data() }));
  // 35 messages from bob (m0 oldest … m34 newest) and, as if alice had read up to m9, her marker.
  const seedChat = (author = () => 'bob') => seed(async (a) => {
    for (let i = 0; i < 35; i++) await setDoc(doc(a, `${M}/m${i}`), { authorId: author(i), kind: 'text', text: `t${i}`, createdAt: at(i) });
  });
  const readUpToM9 = T0 + 9 * 1000 + 500;

  it('counts the partner\'s newer messages in the page, and ignores my own', async () => {
    await seedChat((i) => (i % 5 === 0 ? 'alice' : 'bob')); // every fifth is mine
    const page = await latest30('alice');
    if (page.length !== 30 || page[0].id !== 'm34') throw new Error('page is the newest 30');
    // unread = bob's messages among m10..m34 (25) minus alice's own among them (m10,m15,m20,m25,m30 = 5)
    if (unreadInPage(page, 'alice', readUpToM9).count !== 20) throw new Error('expected 20 unread');
  });

  it('unsending an unread message in the page lowers the badge by exactly one (no phantom)', async () => {
    await seedChat();
    if (unreadInPage(await latest30('alice'), 'alice', readUpToM9).count !== 25) throw new Error('25 unread before');
    await assertSucceeds(deleteDoc(doc(db('bob'), `${M}/m20`)));
    const after = await latest30('alice');
    if (after.some((d) => d.id === 'm20')) throw new Error('deleted message must be gone from the page');
    if (after.length !== 30) throw new Error('the page refills from older messages');
    // m4 (read) entered the page from below: the badge must be 24, not 25 and not 26.
    if (unreadInPage(after, 'alice', readUpToM9).count !== 24) throw new Error('expected 24 after unsend');
  });

  it('unsending the newest unread message, then all of them, ends at zero', async () => {
    await seedChat();
    await assertSucceeds(deleteDoc(doc(db('bob'), `${M}/m34`)));
    if (unreadInPage(await latest30('alice'), 'alice', readUpToM9).count !== 24) throw new Error('expected 24');
    for (let i = 10; i <= 33; i++) await assertSucceeds(deleteDoc(doc(db('bob'), `${M}/m${i}`)));
    const page = await latest30('alice');
    if (unreadInPage(page, 'alice', readUpToM9).count !== 0) throw new Error('nothing unread is left, so the badge is 0');
    if (page.length !== 10) throw new Error('only m0..m9 remain');
  });

  it('when more than 30 are unread the badge stays "30+" after one is unsent, and drops only once fewer remain', async () => {
    await seedChat();
    const longAgo = T0 - 1000; // alice has read nothing
    let page = await latest30('alice');
    if (!unreadInPage(page, 'alice', longAgo).capped) throw new Error('30+ before');
    await assertSucceeds(deleteDoc(doc(db('bob'), `${M}/m30`)));
    page = await latest30('alice');
    if (!unreadInPage(page, 'alice', longAgo).capped) throw new Error('an older unread message refills the page: still 30+');
    for (const i of [31, 32, 33, 34]) await assertSucceeds(deleteDoc(doc(db('bob'), `${M}/m${i}`)));
    for (let i = 0; i < 4; i++) await assertSucceeds(deleteDoc(doc(db('bob'), `${M}/m${i}`)));
    page = await latest30('alice'); // 35 - 9 = 26 left, all unread
    const r = unreadInPage(page, 'alice', longAgo);
    if (r.count !== 26 || r.capped) throw new Error('26 left, no longer capped');
  });

  it('unsending my own message never changes my badge, and a partner cannot unsend mine', async () => {
    await seedChat((i) => (i === 25 ? 'alice' : 'bob'));
    const before = unreadInPage(await latest30('alice'), 'alice', readUpToM9).count; // 24 (m25 is mine)
    await assertFails(deleteDoc(doc(db('bob'), `${M}/m25`))); // bob cannot remove alice's message
    await assertSucceeds(deleteDoc(doc(db('alice'), `${M}/m25`)));
    const after = unreadInPage(await latest30('alice'), 'alice', readUpToM9).count;
    if (before !== 24 || after !== 24) throw new Error(`own messages are not unread: ${before} → ${after}`);
  });

  it('"Seen" does not depend on messages that were unsent', async () => {
    await seedChat();
    await assertSucceeds(setDoc(doc(db('alice'), 'couples/c1/chatState/alice'), { lastReadAt: serverTimestamp() }));
    await assertSucceeds(deleteDoc(doc(db('bob'), `${M}/m34`)));
    const state = await getDoc(doc(db('bob'), 'couples/c1/chatState/alice'));
    if (!state.data().lastReadAt) throw new Error('the read marker is untouched by an unsend');
  });
});

describe('calls', () => {
  const C = 'couples/c1/calls';
  const offer = 'v=0\r\no=- 1 2 IN IP4 127.0.0.1\r\ns=-\r\n';
  const cand = (n) => Array.from({ length: n }, (_, i) => ({ candidate: `candidate:${i} 1 udp 1 10.0.0.1 9 typ host`, sdpMid: '0', sdpMLineIndex: 0 }));
  const newCall = (over = {}) => ({
    callerId: 'alice', calleeId: 'bob', type: 'video', status: 'ringing', offer, createdAt: serverTimestamp(), ...over,
  });
  const without = (o, ...keys) => Object.fromEntries(Object.entries(o).filter(([k]) => !keys.includes(k)));
  const start = (uid, id, data) => setDoc(doc(db(uid), `${C}/${id}`), data);
  const ref = (uid, id = 'k1') => doc(db(uid), `${C}/${id}`);
  /** Seeds call k1 from alice to bob in the given state. */
  const seedCall = (over = {}) => seed((a) => setDoc(doc(a, `${C}/k1`), {
    callerId: 'alice', calleeId: 'bob', type: 'audio', status: 'ringing', offer, createdAt: Timestamp.now(), ...over,
  }));
  const accepted = { status: 'accepted', answer: offer, answeredAt: Timestamp.now() };
  const end = (uid, status, extra = {}) => updateDoc(ref(uid), { status, endedAt: serverTimestamp(), endedBy: uid, ...extra });

  describe('starting a call', () => {
    beforeEach(() => seed());
    it('a member calls the partner, audio or video, and both can read it', async () => {
      await assertSucceeds(start('alice', 'k1', newCall()));
      await assertSucceeds(start('bob', 'k2', newCall({ callerId: 'bob', calleeId: 'alice', type: 'audio', callerCandidates: cand(3) })));
      await assertSucceeds(getDoc(doc(db('bob'), `${C}/k1`)));
      await assertSucceeds(getDoc(doc(db('alice'), `${C}/k2`)));
      await assertSucceeds(getDocs(query(collection(db('bob'), C), orderBy('createdAt', 'desc'), limit(20))));
    });
    it('refuses forged, self, outsider, unknown-type, non-ringing, client-clock and malformed calls', async () => {
      await assertFails(start('alice', 'a1', newCall({ callerId: 'bob', calleeId: 'alice' }))); // as the partner
      await assertFails(start('alice', 'a2', newCall({ calleeId: 'alice' }))); // calling yourself
      await assertFails(start('alice', 'a3', newCall({ calleeId: 'carol' }))); // not in the couple
      await assertFails(start('alice', 'a4', newCall({ type: 'screen' })));
      await assertFails(start('alice', 'a5', newCall({ status: 'accepted' })));
      await assertFails(start('alice', 'a6', newCall({ createdAt: Timestamp.now() })));
      await assertFails(start('alice', 'a7', without(newCall(), 'offer')));
      await assertFails(start('alice', 'a8', newCall({ offer: '' })));
      await assertFails(start('alice', 'a9', newCall({ offer: 'x'.repeat(20001) })));
      await assertFails(start('alice', 'b1', newCall({ answer: offer }))); // the callee's field
      await assertFails(start('alice', 'b2', newCall({ calleeCandidates: cand(1) })));
      await assertFails(start('alice', 'b3', newCall({ callerCandidates: cand(61) })));
      await assertFails(start('alice', 'b4', newCall({ callerCandidates: 'x' })));
      await assertFails(start('alice', 'b5', newCall({ endedAt: serverTimestamp() })));
      await assertFails(start('alice', 'bad-id!', newCall()));
    });
    it('outsiders, guests and ended couples cannot call or read calls', async () => {
      await assertFails(start('carol', 'c1', newCall({ callerId: 'carol' })));
      await assertFails(setDoc(doc(anon(), `${C}/c2`), newCall()));
      await assertSucceeds(start('alice', 'k1', newCall()));
      await assertFails(getDoc(doc(db('carol'), `${C}/k1`)));
      await assertFails(getDocs(collection(db('carol'), C)));
      await env.withSecurityRulesDisabled((ctx) => updateDoc(doc(ctx.firestore(), 'couples/c1'), { status: 'ended' }));
      await assertFails(start('alice', 'k3', newCall()));
      await assertFails(getDoc(doc(db('alice'), `${C}/k1`)));
      await assertFails(updateDoc(ref('bob'), { status: 'declined', endedAt: serverTimestamp(), endedBy: 'bob' }));
    });
  });

  describe('while ringing', () => {
    beforeEach(() => seedCall());
    it('the callee answers with their answer and candidates; the caller adds candidates', async () => {
      await assertSucceeds(updateDoc(ref('alice'), { callerCandidates: cand(5) }));
      await assertSucceeds(updateDoc(ref('bob'), { status: 'accepted', answer: offer, answeredAt: serverTimestamp(), calleeCandidates: cand(2) }));
    });
    it('only the callee can answer, with a server time and nothing else', async () => {
      await assertFails(updateDoc(ref('alice'), { status: 'accepted', answer: offer, answeredAt: serverTimestamp() })); // the caller
      await assertFails(updateDoc(ref('bob'), { status: 'accepted', answer: offer, answeredAt: Timestamp.now() }));
      await assertFails(updateDoc(ref('bob'), { status: 'accepted', answeredAt: serverTimestamp() })); // no answer
      await assertFails(updateDoc(ref('bob'), { status: 'accepted', answer: offer, answeredAt: serverTimestamp(), type: 'video' }));
      await assertFails(updateDoc(ref('bob'), { status: 'accepted', answer: offer, answeredAt: serverTimestamp(), offer: 'v=1' }));
      await assertFails(updateDoc(ref('bob'), { status: 'ended', answer: offer, answeredAt: serverTimestamp() }));
    });
    it('each side writes only its own signalling fields', async () => {
      await assertFails(updateDoc(ref('bob'), { callerCandidates: cand(1) }));
      await assertFails(updateDoc(ref('bob'), { offer: 'v=1' }));
      await assertFails(updateDoc(ref('alice'), { calleeCandidates: cand(1) }));
      await assertFails(updateDoc(ref('alice'), { answer: offer }));
      await assertFails(updateDoc(ref('bob'), { answer: offer })); // not before accepting
      await assertFails(updateDoc(ref('alice'), { callerCandidates: cand(61) }));
      await assertFails(updateDoc(ref('alice'), { calleeId: 'alice' }));
      await assertFails(updateDoc(ref('carol'), { callerCandidates: cand(1) }));
    });
    it('the callee declines or is busy; the caller cancels or gives up', async () => {
      await assertSucceeds(end('bob', 'declined'));
      for (const [uid, status] of [['bob', 'busy'], ['alice', 'cancelled'], ['alice', 'missed']]) {
        await seedCall();
        await assertSucceeds(end(uid, status));
      }
    });
    it('refuses the wrong person, the wrong status, client clocks and someone else as endedBy', async () => {
      await assertFails(end('alice', 'declined'));
      await assertFails(end('alice', 'busy'));
      await assertFails(end('bob', 'cancelled'));
      await assertFails(end('bob', 'missed'));
      await assertFails(end('alice', 'ended', { endReason: 'hangup' })); // never answered
      await assertFails(end('carol', 'cancelled'));
      await assertFails(updateDoc(ref('bob'), { status: 'declined', endedAt: Timestamp.now(), endedBy: 'bob' }));
      await assertFails(updateDoc(ref('bob'), { status: 'declined', endedAt: serverTimestamp(), endedBy: 'alice' }));
      await assertFails(updateDoc(ref('bob'), { status: 'declined', endedAt: serverTimestamp(), endedBy: 'bob', endReason: 'hangup' }));
      await assertFails(updateDoc(ref('bob'), { status: 'ringing', endedAt: serverTimestamp(), endedBy: 'bob' }));
    });
  });

  describe('during a call', () => {
    beforeEach(() => seedCall(accepted));
    it('both sides keep sending candidates; the caller can re-offer and the callee re-answer (ICE restart)', async () => {
      await assertSucceeds(updateDoc(ref('alice'), { callerCandidates: cand(8), offer: 'v=0\r\nrestart' }));
      await assertSucceeds(updateDoc(ref('bob'), { calleeCandidates: cand(8), answer: 'v=0\r\nrestart' }));
      await assertFails(updateDoc(ref('bob'), { answer: '' }));
      await assertFails(updateDoc(ref('bob'), { answeredAt: serverTimestamp() }));
    });
    it('either partner hangs up with a known reason', async () => {
      await assertSucceeds(end('alice', 'ended', { endReason: 'hangup' }));
      await seedCall(accepted);
      await assertSucceeds(end('bob', 'ended', { endReason: 'network' }));
    });
    it('refuses ending without a reason, with an unknown one, or as a not-answered status', async () => {
      await assertFails(end('bob', 'ended'));
      await assertFails(end('bob', 'ended', { endReason: 'bored' }));
      await assertFails(end('bob', 'declined'));
      await assertFails(end('alice', 'cancelled'));
      await assertFails(end('carol', 'ended', { endReason: 'hangup' }));
    });
  });

  describe('after the call', () => {
    it('a finished call is a frozen log entry: no more signalling, no status changes, never deleted', async () => {
      await seedCall({ ...accepted, status: 'ended', endedAt: Timestamp.now(), endedBy: 'alice', endReason: 'hangup' });
      await assertFails(updateDoc(ref('alice'), { callerCandidates: cand(1) }));
      await assertFails(updateDoc(ref('bob'), { calleeCandidates: cand(1) }));
      await assertFails(end('bob', 'ended', { endReason: 'hangup' }));
      await assertFails(deleteDoc(ref('alice')));
      await assertFails(deleteDoc(ref('bob')));
      await seedCall({ status: 'declined', endedAt: Timestamp.now(), endedBy: 'bob' });
      await assertFails(updateDoc(ref('bob'), { status: 'accepted', answer: offer, answeredAt: serverTimestamp() }));
      await assertFails(updateDoc(ref('alice'), { callerCandidates: cand(1) }));
      await assertFails(deleteDoc(ref('alice')));
    });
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

describe('hardening', () => {
  const Q = 'couples/c1/questions/2026-12-11';
  beforeEach(() => seed((a) => Promise.all([
    setDoc(doc(a, Q), { text: 'Q?', answeredBy: ['alice'], revealed: false, createdAt: Timestamp.now() }),
    setDoc(doc(a, `${Q}/answers/alice`), { text: 'secret', createdAt: Timestamp.now() }),
    setDoc(doc(a, 'couples/c1/letters/L1'), { authorId: 'alice', recipientId: 'bob', title: 't', unlockType: 'mood', status: 'opened', createdAt: Timestamp.now() }),
    setDoc(doc(a, 'couples/c1/letters/L2'), { authorId: 'alice', recipientId: 'bob', title: 't', unlockType: 'mood', status: 'sealed', createdAt: Timestamp.now() }),
    setDoc(doc(a, 'couples/c1/letterContents/L1'), { authorId: 'alice', body: 'original' }),
    setDoc(doc(a, 'couples/c1/letterContents/L2'), { authorId: 'alice', body: 'original' }),
    // An envelope whose body doc is missing: a body must not be attachable to it later.
    setDoc(doc(a, 'couples/c1/letters/L3'), { authorId: 'alice', recipientId: 'bob', title: 't', unlockType: 'mood', status: 'opened', createdAt: Timestamp.now() }),
  ])));

  it('S3: an empty answer is refused', async () => {
    const d = db('bob');
    const b = writeBatch(d);
    b.update(doc(d, Q), { answeredBy: ['alice', 'bob'], revealed: true });
    b.set(doc(d, `${Q}/answers/bob`), { text: '', createdAt: serverTimestamp() });
    await assertFails(b.commit());
  });
  it('S2: over-long answers and question text are refused', async () => {
    const d = db('bob');
    const b = writeBatch(d);
    b.update(doc(d, Q), { answeredBy: ['alice', 'bob'], revealed: true });
    b.set(doc(d, `${Q}/answers/bob`), { text: 'x'.repeat(2001), createdAt: serverTimestamp() });
    await assertFails(b.commit());
    await seed();
    const d2 = db('alice');
    const b2 = writeBatch(d2);
    b2.set(doc(d2, Q), { text: 'x'.repeat(301), answeredBy: ['alice'], revealed: false, createdAt: serverTimestamp() });
    b2.set(doc(d2, `${Q}/answers/alice`), { text: 'ok', createdAt: serverTimestamp() });
    await assertFails(b2.commit());
  });
  it('S11: client-chosen createdAt is refused on answers, taps, moments, letters', async () => {
    const d = db('bob');
    const b = writeBatch(d);
    b.update(doc(d, Q), { answeredBy: ['alice', 'bob'], revealed: true });
    b.set(doc(d, `${Q}/answers/bob`), { text: 'hi', createdAt: Timestamp.now() });
    await assertFails(b.commit());
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/taps/t9'), { fromUid: 'alice', createdAt: Timestamp.now() }));
    const a = db('alice');
    const l = writeBatch(a);
    l.set(doc(a, 'couples/c1/letters/L9'), {
      authorId: 'alice', recipientId: 'bob', title: 't', unlockType: 'mood', unlockAt: null, status: 'sealed', createdAt: Timestamp.now(),
    });
    l.set(doc(a, 'couples/c1/letterContents/L9'), { authorId: 'alice', body: 'b' });
    await assertFails(l.commit());
  });
  it('S4: a letter body can never be deleted alone or rewritten; it goes only with an unopened envelope', async () => {
    const d = db('alice');
    await assertFails(deleteDoc(doc(d, 'couples/c1/letterContents/L1')));
    await assertFails(deleteDoc(doc(d, 'couples/c1/letterContents/L2')));
    await assertFails(setDoc(doc(d, 'couples/c1/letterContents/L2'), { authorId: 'alice', body: 'rewritten' }));
    const opened = writeBatch(d);
    opened.delete(doc(d, 'couples/c1/letters/L1'));
    opened.delete(doc(d, 'couples/c1/letterContents/L1'));
    await assertFails(opened.commit());
    const sealed = writeBatch(d);
    sealed.delete(doc(d, 'couples/c1/letters/L2'));
    sealed.delete(doc(d, 'couples/c1/letterContents/L2'));
    await assertSucceeds(sealed.commit());
  });
  it('S4: a body cannot be added to an envelope that already exists (e.g. to rewrite an opened letter)', async () => {
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/letterContents/L3'), { authorId: 'alice', body: 'rewritten after opening' }));
  });
  it('S4: a body cannot be attached to someone else\'s existing envelope', async () => {
    await assertFails(setDoc(doc(db('bob'), 'couples/c1/letterContents/L2'), { authorId: 'bob', body: 'forged' }));
  });
  it('S1/S2: users reject unknown fields, bad types and out-of-range values', async () => {
    const me = doc(db('alice'), 'users/alice');
    await assertFails(updateDoc(me, { anything: 'x' }));
    await assertFails(updateDoc(me, { displayName: '' }));
    await assertFails(updateDoc(me, { displayName: 'x'.repeat(61) }));
    await assertFails(updateDoc(me, { utcOffsetMinutes: 99999 }));
    await assertFails(updateDoc(me, { utcOffsetMinutes: 'UTC' }));
    await assertFails(updateDoc(me, { sleepStartMinutes: 1440 }));
    await assertFails(updateDoc(me, { sleepEndMinutes: -1 }));
    await assertFails(updateDoc(me, { fcmTokens: 'not-a-list' }));
    await assertFails(updateDoc(me, { lastActiveAt: Timestamp.now() }));
    await assertFails(updateDoc(me, { inviteCode: 'bad' }));
    await assertFails(setDoc(doc(db('erin'), 'users/erin'), { displayName: 'Erin', isAdmin: true }));
  });
  it('users: everything the app writes is still accepted', async () => {
    const me = doc(db('alice'), 'users/alice');
    await assertSucceeds(updateDoc(me, { utcOffsetMinutes: 330, lastActiveAt: serverTimestamp() }));
    await assertFails(setDoc(me, { fcmTokens: ['tok2'] }, { merge: true })); // tokens live in /devices now
    await assertSucceeds(updateDoc(me, { displayName: 'Ali', sleepStartMinutes: 1380, sleepEndMinutes: 420 }));
    await assertSucceeds(updateDoc(me, { fcmTokens: deleteField() }));
    await assertSucceeds(setDoc(doc(db('erin'), 'users/erin'), {
      displayName: 'Erin', utcOffsetMinutes: -300, createdAt: serverTimestamp(), lastActiveAt: serverTimestamp(),
    }));
  });
  // Each write gets a fresh moment id so a refusal is always a validation refusal, never "doc already exists".
  let n = 0;
  const momentWrite = (over = {}, urlFor) => {
    const id = `mm${++n}`;
    const a = db('alice');
    return setDoc(doc(a, `couples/c1/moments/${id}`), {
      authorId: 'alice', type: 'photo', storagePath: `couples/c1/moments/${id}/media`, reactions: {}, caption: 'hi',
      localDateKey: '2026-12-11', localMinutes: 60, createdAt: serverTimestamp(),
      mediaUrl: urlFor ? urlFor(id) : `https://res.cloudinary.com/demo/image/upload/v1/couples/c1/moments/${id}/media.jpg`,
      ...over,
    });
  };
  it('moments: mediaUrl must be this moment\'s own Cloudinary asset', async () => {
    await assertSucceeds(momentWrite());
    await assertSucceeds(momentWrite({ type: 'video' }, (id) => `https://res.cloudinary.com/demo/video/upload/couples/c1/moments/${id}/media.mp4`));
    // Private media: the unsigned locator is fine, a signed (viewable) URL must never be stored.
    await assertSucceeds(momentWrite({}, (id) => `https://res.cloudinary.com/demo/image/authenticated/v1712/couples/c1/moments/${id}/media.jpg`));
    await assertSucceeds(momentWrite({ type: 'video' }, (id) => `https://res.cloudinary.com/demo/video/authenticated/v1/couples/c1/moments/${id}/media.mp4`));
    await assertFails(momentWrite({}, (id) => `https://res.cloudinary.com/demo/image/authenticated/s--Ab12Cd34--/v1712/couples/c1/moments/${id}/media.jpg`));
    await assertFails(momentWrite({}, () => 'https://res.cloudinary.com/demo/image/upload/v1/couples/c1/moments/OTHER/media.jpg'));
    await assertFails(momentWrite({}, (id) => `https://res.cloudinary.com/demo/image/upload/v1/couples/c2/moments/${id}/media.jpg`));
    await assertFails(momentWrite({}, (id) => `https://res.cloudinary.com.evil.example/demo/image/upload/v1/couples/c1/moments/${id}/media.jpg`));
    await assertFails(momentWrite({}, (id) => `https://res.cloudinary.com/demo/image/upload/v1/couples/c1/moments/${id}/media.jpg?x=1`));
    await assertFails(momentWrite({}, () => 'https://evil.example/x.jpg'));
  });
  it('moments: caption/day/minute/timestamp/extra-field checks', async () => {
    await assertSucceeds(momentWrite({ caption: null }));
    await assertSucceeds(momentWrite({ caption: 'x'.repeat(200) }));
    await assertFails(momentWrite({ caption: 'x'.repeat(201) }));
    await assertFails(momentWrite({ caption: 5 }));
    await assertFails(momentWrite({ localDateKey: 'yesterday' }));
    await assertFails(momentWrite({ localMinutes: 1440 }));
    await assertFails(momentWrite({ localMinutes: 1.5 }));
    await assertFails(momentWrite({ createdAt: Timestamp.now() }));
    await assertFails(momentWrite({ extra: 1 }));
  });
  it('moments: reaction value must be a short string; caption edit is bounded', async () => {
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'couples/c1/moments/m1'), {
      authorId: 'alice', type: 'photo', storagePath: 'couples/c1/moments/m1/media', mediaUrl: 'https://res.cloudinary.com/d/image/upload/couples/c1/moments/m1/media',
      reactions: {}, localDateKey: '2026-12-11', localMinutes: 1, createdAt: Timestamp.now(),
    }));
    const bob = doc(db('bob'), 'couples/c1/moments/m1');
    await assertFails(updateDoc(bob, { 'reactions.bob': 'x'.repeat(17) }));
    await assertFails(updateDoc(bob, { 'reactions.bob': 5 }));
    await assertSucceeds(updateDoc(bob, { 'reactions.bob': '❤️' }));
    await assertSucceeds(updateDoc(bob, { 'reactions.bob': deleteField() }));
    await assertFails(updateDoc(doc(db('alice'), 'couples/c1/moments/m1'), { caption: 'x'.repeat(201) }));
  });
  it('letters: unknown fields, bad titles and mood letters with a date are refused', async () => {
    const make = (over) => {
      const d = db('alice');
      const b = writeBatch(d);
      b.set(doc(d, 'couples/c1/letters/L9'), {
        authorId: 'alice', recipientId: 'bob', title: 'Hi', unlockType: 'mood', unlockAt: null, status: 'sealed', createdAt: serverTimestamp(), ...over,
      });
      b.set(doc(d, 'couples/c1/letterContents/L9'), { authorId: 'alice', body: 'b' });
      return b.commit();
    };
    await assertSucceeds(make({}));
    await seed();
    await assertFails(make({ extra: 1 }));
    await assertFails(make({ title: '' }));
    await assertFails(make({ title: 'x'.repeat(121) }));
    await assertFails(make({ unlockAt: hours(5) }));
    const a = db('alice');
    const empty = writeBatch(a);
    empty.set(doc(a, 'couples/c1/letters/L8'), {
      authorId: 'alice', recipientId: 'bob', title: 'Hi', unlockType: 'mood', unlockAt: null, status: 'sealed', createdAt: serverTimestamp(),
    });
    empty.set(doc(a, 'couples/c1/letterContents/L8'), { authorId: 'alice', body: '' });
    await assertFails(empty.commit());
  });
  it('couples: visit/anniversary must be a timestamp or null', async () => {
    const c = doc(db('alice'), 'couples/c1');
    await assertFails(updateDoc(c, { nextVisitAt: 'tomorrow' }));
    await assertSucceeds(updateDoc(c, { nextVisitAt: null }));
    await assertSucceeds(updateDoc(c, { nextVisitAt: hours(24) }));
  });
  it('taps: unknown fields are refused', async () => {
    await assertFails(setDoc(doc(db('alice'), 'couples/c1/taps/t1'), { fromUid: 'alice', createdAt: serverTimestamp(), note: 'x' }));
  });
  it('D8: once a couple has ended, members lose all access immediately', async () => {
    await env.withSecurityRulesDisabled(async (c) => {
      await updateDoc(doc(c.firestore(), 'couples/c1'), { status: 'ended' });
      await setDoc(doc(c.firestore(), 'couples/c1/taps/t1'), { fromUid: 'alice', createdAt: Timestamp.now() });
      await setDoc(doc(c.firestore(), 'couples/c1/moments/m1'), { authorId: 'alice' });
    });
    await assertFails(getDoc(doc(db('alice'), 'couples/c1')));
    await assertFails(getDoc(doc(db('bob'), 'couples/c1/taps/t1')));
    await assertFails(getDoc(doc(db('alice'), 'couples/c1/moments/m1')));
    await assertFails(deleteDoc(doc(db('alice'), 'couples/c1/moments/m1')));
    await assertFails(getDoc(doc(db('alice'), 'couples/c1/letterContents/L1')));
  });
});

// S8: push tokens live in users/{uid}/devices/{token}, private to the owner (the Worker reads them as admin).
describe('device tokens (S8)', () => {
  beforeEach(() => seed());
  // The exact shape UserRepository.registerDevice writes.
  const device = (token = 'tokA', over = {}) => ({ token, platform: 'android', updatedAt: serverTimestamp(), ...over });

  it('owner registers, refreshes, reads and removes their own devices', async () => {
    const d = db('alice');
    await assertSucceeds(setDoc(doc(d, 'users/alice/devices/tokA'), device('tokA')));
    await assertSucceeds(setDoc(doc(d, 'users/alice/devices/tokA'), device('tokA', { platform: 'ios' })));
    await assertSucceeds(getDoc(doc(d, 'users/alice/devices/tokA')));
    await assertSucceeds(getDocs(collection(d, 'users/alice/devices')));
    await assertSucceeds(deleteDoc(doc(d, 'users/alice/devices/tokA')));
  });
  it("the partner, strangers and guests can neither read nor write someone's devices", async () => {
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'users/alice/devices/tokA'), { token: 'tokA', platform: 'android', updatedAt: Timestamp.now() }));
    for (const who of [db('bob'), db('carol'), anon()]) {
      await assertFails(getDoc(doc(who, 'users/alice/devices/tokA')));
      await assertFails(getDocs(collection(who, 'users/alice/devices')));
      await assertFails(deleteDoc(doc(who, 'users/alice/devices/tokA')));
    }
    await assertFails(setDoc(doc(db('bob'), 'users/alice/devices/tokB'), device('tokB')));
  });
  it('rejects a token that does not match its id, bad platforms, extra fields and client timestamps', async () => {
    const d = db('alice');
    await assertFails(setDoc(doc(d, 'users/alice/devices/tokA'), device('other')));
    await assertFails(setDoc(doc(d, 'users/alice/devices/tokA'), device('tokA', { platform: 'windows' })));
    await assertFails(setDoc(doc(d, 'users/alice/devices/tokA'), device('tokA', { extra: 1 })));
    await assertFails(setDoc(doc(d, 'users/alice/devices/tokA'), device('tokA', { updatedAt: Timestamp.now() })));
  });
  it('the partner reads a user profile but it no longer carries tokens once migrated', async () => {
    await env.withSecurityRulesDisabled((c) => updateDoc(doc(c.firestore(), 'users/alice'), { fcmTokens: deleteField() }));
    const snap = await assertSucceeds(getDoc(doc(db('bob'), 'users/alice')));
    if ('fcmTokens' in snap.data()) throw new Error('tokens still on the profile');
  });
  it('a legacy fcmTokens array can be deleted by its owner but never added back', async () => {
    const me = doc(db('alice'), 'users/alice');
    await assertFails(updateDoc(me, { fcmTokens: ['x'] }));
    await assertSucceeds(updateDoc(me, { displayName: 'Ali' })); // legacy field present but untouched: other edits still work
    await assertSucceeds(updateDoc(me, { fcmTokens: deleteField() }));
    await assertFails(setDoc(doc(db('erin'), 'users/erin'), { displayName: 'Erin', fcmTokens: ['x'] }));
  });
});
