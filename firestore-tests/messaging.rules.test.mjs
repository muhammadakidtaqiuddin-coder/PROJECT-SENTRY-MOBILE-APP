
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { before, beforeEach, after, test } from 'node:test';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import {
  collection, doc, getDoc, getDocs, setDoc, updateDoc, deleteDoc,
  query, where, orderBy, documentId, limit, startAfter,
  writeBatch, serverTimestamp, Timestamp,
} from 'firebase/firestore';

// Local, disposable emulator only. This suite clears demo-project-sentry.
const PROJECT_ID = 'demo-project-sentry';
const HOST = '127.0.0.1';
const PORT = 8080;
const A = { uid: 'test-alice', id: 'SNT-ABCD-EFGH-JKLM', name: 'Alice' };
const B = { uid: 'test-bob', id: 'SNT-NPQR-STUV-WXYZ', name: 'Bob' };
const C = { uid: 'test-charlie', id: 'SNT-2345-6789-ABCD', name: 'Charlie' };
const FIXTURE_TIME = Timestamp.fromDate(new Date('2026-12-01T08:00:00Z'));
let env;

function sortedPair(a, b) {
  return [a, b].sort((x, y) => x.id < y.id ? -1 : x.id > y.id ? 1 : 0);
}
function pairId(a, b) { return sortedPair(a, b).map(p => p.id).join('_'); }
const AB = pairId(A, B);
const AC = pairId(A, C);
const dbFor = p => env.authenticatedContext(p.uid).firestore();
const guest = () => env.unauthenticatedContext().firestore();
const conv = (db, id = AB) => doc(db, 'conversations', id);
const msg = (db, id = 'message-01', cid = AB) => doc(db, 'conversations', cid, 'messages', id);
const history = (db, cid = AB) => collection(db, 'conversations', cid, 'messages');
const contact = (db, a, b) => doc(db, 'users', a.uid, 'contacts', b.uid);

function conversation(a, b, creator) {
  const pair = sortedPair(a, b);
  return {
    participantUids: pair.map(p => p.uid),
    participantSentryIds: pair.map(p => p.id),
    createdBy: creator.uid,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    lastMessageId: null,
  };
}
function message(sender, text = 'Hello from the local emulator') {
  return { senderUid: sender.uid, text, type: 'text', createdAt: serverTimestamp() };
}
async function createAB() {
  await assertSucceeds(setDoc(conv(dbFor(A)), conversation(A, B, A)));
}
function send(db, sender, id = 'message-01', text, cid = AB) {
  const batch = writeBatch(db);
  batch.set(msg(db, id, cid), message(sender, text));
  batch.update(conv(db, cid), { lastMessageId: id, updatedAt: serverTimestamp() });
  return batch.commit();
}
function ownConversations(db, member, n = 30) {
  return query(collection(db, 'conversations'), where('participantUids', 'array-contains', member.uid),
    orderBy('updatedAt', 'desc'), orderBy(documentId(), 'desc'), limit(n));
}
function orderedHistory(db, cid = AB, n = 50) {
  return query(history(db, cid), orderBy('createdAt', 'desc'), orderBy(documentId(), 'desc'), limit(n));
}
async function assertEmptyConversation() {
  const db = dbFor(A);
  const parent = await assertSucceeds(getDoc(conv(db)));
  assert.equal(parent.data().lastMessageId, null);
  const children = await assertSucceeds(getDocs(orderedHistory(db)));
  assert.equal(children.size, 0);
}

before(async () => {
  const rules = readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8');
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { host: HOST, port: PORT, rules },
  });
});
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async context => {
    const db = context.firestore();
    const batch = writeBatch(db);
    for (const p of [A, B, C]) {
      batch.set(doc(db, 'users', p.uid), {
        displayName: p.name, sentryId: p.id, createdAt: FIXTURE_TIME, updatedAt: FIXTURE_TIME,
      });
      batch.set(doc(db, 'userDirectory', p.id), {
        uid: p.uid, displayName: p.name, createdAt: FIXTURE_TIME,
      });
    }
    batch.set(contact(db, A, B), { sentryId: B.id, addedAt: FIXTURE_TIME });
    batch.set(contact(db, C, A), { sentryId: A.id, addedAt: FIXTURE_TIME });
    await batch.commit();
  });
});
after(async () => { if (env) await env.cleanup(); });

// MS-A: creation and eligibility (MI-01–06, MI-13).
test('MS-T01: eligible one-way contact creates canonical empty conversation', async () => {
  await createAB();
  const snap = await assertSucceeds(getDoc(conv(dbFor(A))));
  const data = snap.data();
  assert.deepEqual(data.participantUids, [A.uid, B.uid]);
  assert.deepEqual(data.participantSentryIds, [A.id, B.id]);
  assert.equal(data.createdBy, A.uid);
  assert.equal(data.lastMessageId, null);
  assert.ok(data.createdAt instanceof Timestamp);
  assert.ok(data.createdAt.isEqual(data.updatedAt));
});
test('MS-T02: recipient can initiate the same pair once their own contact exists', async () => {
  const db = dbFor(B);
  await assertSucceeds(setDoc(contact(db, B, A), { sentryId: A.id, addedAt: serverTimestamp() }));
  await assertSucceeds(setDoc(conv(db), conversation(B, A, B)));
  const snap = await assertSucceeds(getDoc(conv(dbFor(A))));
  assert.equal(snap.id, AB);
  assert.equal(snap.data().createdBy, B.uid);
});
test('MS-T03: digit-leading SENTRY segment follows ordinal pair ordering', async () => {
  const db = dbFor(C);
  await assertSucceeds(setDoc(conv(db, AC), conversation(C, A, C)));
  const snap = await assertSucceeds(getDoc(conv(dbFor(A), AC)));
  assert.deepEqual(snap.data().participantSentryIds, [C.id, A.id]);
});
test('MS-T04: initiating without own saved contact is denied', async () => {
  const db = dbFor(B);
  await assertFails(setDoc(conv(db), conversation(B, A, B)));
  // The eligible initiator still has a valid creation path.
  await createAB();
});
test('MS-T05: guest cannot create conversation', async () => {
  await assertFails(setDoc(conv(guest()), conversation(A, B, A)));
});
test('MS-T06: unrelated account cannot create a pair that excludes itself', async () => {
  await assertFails(setDoc(conv(dbFor(C)), conversation(A, B, C)));
});
test('MS-T07: invalid participant cardinality is denied', async () => {
  const data = conversation(A, B, A);
  data.participantUids = [A.uid];
  await assertFails(setDoc(conv(dbFor(A)), data));
});
test('MS-T08: creator must be authenticated initiator', async () => {
  await assertFails(setDoc(conv(dbFor(A)), conversation(A, B, B)));
});
test('MS-T09: conversation cannot be created with an extra field', async () => {
  await assertFails(setDoc(conv(dbFor(A)), { ...conversation(A, B, A), unexpected: true }));
});
test('MS-T10: conversation initial timestamp must be server-authoritative', async () => {
  await assertFails(setDoc(conv(dbFor(A)), { ...conversation(A, B, A), createdAt: FIXTURE_TIME }));
});

// MS-B/C: access, bounded queries and preservation (MI-07–09, MI-16).
test('MS-T11: both participants can retrieve existing conversation', async () => {
  await createAB();
  for (const p of [A, B]) assert.ok((await assertSucceeds(getDoc(conv(dbFor(p))))).exists());
});
test('MS-T12: guest and unrelated account cannot retrieve conversation', async () => {
  await createAB();
  for (const db of [guest(), dbFor(C)]) await assertFails(getDoc(conv(db)));
});
test('MS-T13: own membership query returns only matching conversations', async () => {
  await createAB();
  await assertSucceeds(setDoc(conv(dbFor(C), AC), conversation(C, A, C)));
  for (const [p, expected] of [[A, [AB, AC]], [B, [AB]], [C, [AC]]]) {
    const snaps = await assertSucceeds(getDocs(ownConversations(dbFor(p), p)));
    assert.deepEqual(snaps.docs.map(d => d.id).sort(), [...expected].sort());
  }
});
test('MS-T14: own membership query can be empty', async () => {
  const snaps = await assertSucceeds(getDocs(ownConversations(dbFor(B), B)));
  assert.equal(snaps.size, 0);
});
test('MS-T15: participant cannot delete conversation', async () => {
  await createAB();
  await assertFails(deleteDoc(conv(dbFor(A))));
  assert.ok((await assertSucceeds(getDoc(conv(dbFor(B))))).exists());
});

// MS-D/E/F: message access, schema and atomic activity (MI-10–15).
test('MS-T16: first atomic message persists with matching activity reference', async () => {
  await createAB();
  await assertSucceeds(send(dbFor(A), A));
  const db = dbFor(B);
  const parent = (await assertSucceeds(getDoc(conv(db)))).data();
  const child = (await assertSucceeds(getDoc(msg(db)))).data();
  assert.equal(parent.lastMessageId, 'message-01');
  assert.equal(child.senderUid, A.uid);
  assert.equal(child.type, 'text');
  assert.equal(child.text, 'Hello from the local emulator');
  assert.ok(child.createdAt instanceof Timestamp);
  assert.ok(child.createdAt.isEqual(parent.updatedAt));
  assert.ok(parent.createdAt.toMillis() <= parent.updatedAt.toMillis());
});
test('MS-T17: recipient replies without reciprocal contact', async () => {
  await createAB();
  await assertSucceeds(send(dbFor(A), A, 'message-01'));
  await assertSucceeds(send(dbFor(B), B, 'message-02', 'Reply from Bob'));
  const db = dbFor(A);
  const snaps = await assertSucceeds(getDocs(orderedHistory(db)));
  assert.deepEqual(snaps.docs.map(d => d.id), ['message-02', 'message-01']);
  assert.equal(snaps.docs[0].data().senderUid, B.uid);
  assert.equal((await assertSucceeds(getDoc(conv(db)))).data().lastMessageId, 'message-02');
});
test('MS-T18: unrelated and guest message retrieval is denied', async () => {
  await createAB();
  await assertSucceeds(send(dbFor(A), A));
  for (const db of [guest(), dbFor(C)]) {
    await assertFails(getDoc(msg(db)));
    await assertFails(getDocs(orderedHistory(db)));
  }
});
test('MS-T19: unrelated account cannot send to conversation', async () => {
  await createAB();
  await assertFails(send(dbFor(C), C));
  await assertEmptyConversation();
});
test('MS-T20: empty message rejected without state change', async () => {
  await createAB();
  await assertFails(send(dbFor(A), A, 'message-01', ''));
  await assertEmptyConversation();
});
test('MS-T21: whitespace-only message rejected without state change', async () => {
  await createAB();
  await assertFails(send(dbFor(A), A, 'message-01', ' \t\n '));
  await assertEmptyConversation();
});
test('MS-T22: 2000 ASCII characters accepted', async () => {
  await createAB();
  const text = 'a'.repeat(2000);
  await assertSucceeds(send(dbFor(A), A, 'message-01', text));
  assert.equal((await assertSucceeds(getDoc(msg(dbFor(B))))).data().text, text);
});
test('MS-T23: 2001 ASCII characters rejected', async () => {
  await createAB();
  await assertFails(send(dbFor(A), A, 'message-01', 'a'.repeat(2001)));
  await assertEmptyConversation();
});
test('MS-T24: multilingual text survives storage', async () => {
  await createAB();
  const text = 'Selamat pagi — café — 你好 — 🙂';
  await assertSucceeds(send(dbFor(B), B, 'message-01', text));
  assert.equal((await assertSucceeds(getDoc(msg(dbFor(A))))).data().text, text);
});
test('MS-T25: committed message cannot be edited or deleted', async () => {
  await createAB();
  const db = dbFor(A);
  await assertSucceeds(send(db, A));
  await assertFails(updateDoc(msg(db), { text: 'Changed text' }));
  await assertFails(deleteDoc(msg(db)));
  assert.equal((await assertSucceeds(getDoc(msg(db)))).data().text, 'Hello from the local emulator');
});
test('MS-T26: standalone message write is denied', async () => {
  await createAB();
  const db = dbFor(A);
  await assertFails(setDoc(msg(db), message(A)));
  await assertEmptyConversation();
});
test('MS-T27: standalone activity update is denied', async () => {
  await createAB();
  const db = dbFor(A);
  await assertFails(updateDoc(conv(db), { lastMessageId: 'message-01', updatedAt: serverTimestamp() }));
  await assertEmptyConversation();
});

// MS-G: compatibility and contact lifecycle (MI-05, MI-17).
test('MS-T28: contact removal preserves conversation and reply access', async () => {
  await createAB();
  const alice = dbFor(A);
  await assertSucceeds(send(alice, A, 'message-01'));
  await assertSucceeds(deleteDoc(contact(alice, A, B)));
  assert.equal((await assertSucceeds(getDoc(contact(alice, A, B)))).exists(), false);
  await assertSucceeds(send(dbFor(B), B, 'message-02'));
  await assertSucceeds(send(alice, A, 'message-03'));
  const snaps = await assertSucceeds(getDocs(orderedHistory(alice)));
  assert.equal(snaps.size, 3);
});
test('MS-T29: messaging membership does not grant private profile access', async () => {
  await createAB();
  await assertFails(getDoc(doc(dbFor(A), 'users', B.uid)));
  await assertFails(getDoc(doc(dbFor(B), 'users', A.uid)));
});


// ==================================================
// PHASE 3.6.2-C2: CANONICAL CONVERSATION IDENTITY
// MI-02, MI-06, MI-07, MI-08
// Disposable local emulator only.
// ==================================================

test('MS-T30: canonical conversation document identifier is enforced', async () => {
  assert.equal(pairId(A, B), pairId(B, A));
  assert.equal(AB.length, 37);

  await createAB();

  const snap = await assertSucceeds(getDoc(conv(dbFor(A))));

  assert.equal(snap.id, AB);
  assert.deepEqual(snap.data().participantUids, [A.uid, B.uid]);
  assert.deepEqual(snap.data().participantSentryIds, [A.id, B.id]);

  const conversations = await assertSucceeds(
    getDocs(ownConversations(dbFor(A), A)),
  );

  assert.equal(conversations.size, 1);
});

test('MS-T31: canonical participant ordering is consistent', async () => {
  const forward = sortedPair(A, B);
  const reverse = sortedPair(B, A);

  assert.deepEqual(forward, reverse);
  assert.deepEqual(
    forward.map(p => p.id),
    [A.id, B.id],
  );

  assert.equal(pairId(A, B), pairId(B, A));

  await createAB();

  const snap = await assertSucceeds(
    getDoc(conv(dbFor(B))),
  );

  assert.deepEqual(snap.data().participantUids, [A.uid, B.uid]);
  assert.deepEqual(snap.data().participantSentryIds, [A.id, B.id]);
});

test('MS-T32: conversation contains two distinct registered identities', async () => {
  await createAB();

  const snap = await assertSucceeds(
    getDoc(conv(dbFor(A))),
  );

  const data = snap.data();

  assert.equal(data.participantUids.length, 2);
  assert.equal(data.participantSentryIds.length, 2);
  assert.equal(new Set(data.participantUids).size, 2);
  assert.equal(new Set(data.participantSentryIds).size, 2);

  assert.deepEqual(data.participantUids, [A.uid, B.uid]);
  assert.deepEqual(data.participantSentryIds, [A.id, B.id]);
});

test('MS-T33: repeated conversation initialization preserves existing state', async () => {
  await createAB();

  const db = dbFor(A);

  await assertSucceeds(
    send(db, A, 'message-01', 'Existing conversation history'),
  );

  const before = await assertSucceeds(
    getDoc(conv(db)),
  );

  const result = await assertSucceeds(
    getDocs(ownConversations(db, A)),
  );

  assert.equal(result.size, 1);
  assert.equal(result.docs[0].id, AB);

  const after = await assertSucceeds(
    getDoc(conv(db)),
  );

  assert.deepEqual(after.data(), before.data());

  const messages = await assertSucceeds(
    getDocs(orderedHistory(db)),
  );

  assert.equal(messages.size, 1);
  assert.equal(
    messages.docs[0].data().text,
    'Existing conversation history',
  );
});

test('MS-T34: concurrent conversation initialization resolves one canonical conversation', async () => {
  const alice = dbFor(A);
  const bob = dbFor(B);

  // Both participants have valid saved contact relationships.
  await assertSucceeds(
    setDoc(contact(bob, B, A), {
      sentryId: A.id,
      addedAt: serverTimestamp(),
    }),
  );

  assert.equal(pairId(A, B), pairId(B, A));

  const results = await Promise.allSettled([
    setDoc(conv(alice), conversation(A, B, A)),
    setDoc(conv(bob), conversation(B, A, B)),
  ]);

  const successful = results.filter(
    result => result.status === 'fulfilled',
  );

  const rejected = results.filter(
    result => result.status === 'rejected',
  );

  assert.equal(successful.length, 1);
  assert.equal(rejected.length, 1);

  assert.equal(
    rejected[0].reason.code,
    'permission-denied',
  );

  const aliceResult = await assertSucceeds(
    getDocs(ownConversations(alice, A)),
  );

  const bobResult = await assertSucceeds(
    getDocs(ownConversations(bob, B)),
  );

  assert.equal(aliceResult.size, 1);
  assert.equal(bobResult.size, 1);

  assert.equal(aliceResult.docs[0].id, AB);
  assert.equal(bobResult.docs[0].id, AB);

  assert.deepEqual(
    aliceResult.docs[0].data(),
    bobResult.docs[0].data(),
  );

  assert.ok(
    [A.uid, B.uid].includes(
      aliceResult.docs[0].data().createdBy,
    ),
  );
});

test('MS-T35: missing conversation is handled without broad read authorization', async () => {
  const alice = dbFor(A);
  const bob = dbFor(B);

  const aliceResult = await assertSucceeds(
    getDocs(ownConversations(alice, A)),
  );

  const bobResult = await assertSucceeds(
    getDocs(ownConversations(bob, B)),
  );

  assert.equal(aliceResult.size, 0);
  assert.equal(bobResult.size, 0);

  // Eligible initialization remains available.
  await createAB();

  const snap = await assertSucceeds(
    getDoc(conv(alice)),
  );

  assert.ok(snap.exists());
  assert.equal(snap.id, AB);
});

test('MS-T36: both participants resolve the same existing conversation', async () => {
  await createAB();

  const alice = dbFor(A);
  const bob = dbFor(B);

  const aliceSnapshot = await assertSucceeds(
    getDoc(conv(alice)),
  );

  const bobSnapshot = await assertSucceeds(
    getDoc(conv(bob)),
  );

  assert.equal(aliceSnapshot.id, AB);
  assert.equal(bobSnapshot.id, AB);

  assert.deepEqual(
    aliceSnapshot.data(),
    bobSnapshot.data(),
  );

  const aliceList = await assertSucceeds(
    getDocs(ownConversations(alice, A)),
  );

  const bobList = await assertSucceeds(
    getDocs(ownConversations(bob, B)),
  );

  assert.equal(aliceList.size, 1);
  assert.equal(bobList.size, 1);
  assert.equal(aliceList.docs[0].id, bobList.docs[0].id);

  assert.ok(
    aliceSnapshot.data().createdAt.isEqual(
      bobSnapshot.data().createdAt,
    ),
  );
});


// ==================================================
// PHASE 3.6.2-C3: PARTICIPANT ISOLATION
// AND CONVERSATION IMMUTABILITY
// Disposable local emulator only.
// ==================================================

test('MS-T37: missing conversation direct read is denied', async () => {
  const alice = dbFor(A);

  await assertFails(getDoc(conv(alice)));

  const result = await assertSucceeds(
    getDocs(ownConversations(alice, A)),
  );

  assert.equal(result.size, 0);

  await createAB();

  const existing = await assertSucceeds(
    getDoc(conv(alice)),
  );

  assert.ok(existing.exists());
  assert.equal(existing.id, AB);
});

test('MS-T38: conversation requires the canonical document identifier', async () => {
  const alice = dbFor(A);

  await assertFails(
    setDoc(
      conv(alice, 'noncanonical-pair'),
      conversation(A, B, A),
    ),
  );

  const before = await assertSucceeds(
    getDocs(ownConversations(alice, A)),
  );

  assert.equal(before.size, 0);

  await createAB();

  const after = await assertSucceeds(
    getDocs(ownConversations(alice, A)),
  );

  assert.equal(after.size, 1);
  assert.equal(after.docs[0].id, AB);
});

test('MS-T39: invalid participant ordering and duplicate identities are denied', async () => {
  const alice = dbFor(A);

  const reversed = {
    ...conversation(A, B, A),
    participantUids: [B.uid, A.uid],
    participantSentryIds: [B.id, A.id],
  };

  await assertFails(
    setDoc(conv(alice, `${B.id}_${A.id}`), reversed),
  );

  const duplicateUid = {
    ...conversation(A, B, A),
    participantUids: [A.uid, A.uid],
  };

  await assertFails(
    setDoc(conv(alice), duplicateUid),
  );

  const duplicateSentryId = {
    ...conversation(A, B, A),
    participantSentryIds: [A.id, A.id],
  };

  await assertFails(
    setDoc(conv(alice), duplicateSentryId),
  );

  const before = await assertSucceeds(
    getDocs(ownConversations(alice, A)),
  );

  assert.equal(before.size, 0);

  await createAB();
});

test('MS-T40: membership is isolated between conversations', async () => {
  await createAB();

  const alice = dbFor(A);
  const bob = dbFor(B);
  const charlie = dbFor(C);

  await assertSucceeds(
    setDoc(
      conv(charlie, AC),
      conversation(C, A, C),
    ),
  );

  await assertSucceeds(
    send(alice, A, 'message-01', 'Alice and Bob', AB),
  );

  await assertSucceeds(
    send(charlie, C, 'message-01', 'Charlie and Alice', AC),
  );

  const aliceAB = await assertSucceeds(
    getDocs(orderedHistory(alice, AB)),
  );

  const aliceAC = await assertSucceeds(
    getDocs(orderedHistory(alice, AC)),
  );

  assert.equal(aliceAB.size, 1);
  assert.equal(aliceAC.size, 1);

  assert.equal(
    aliceAB.docs[0].data().text,
    'Alice and Bob',
  );

  assert.equal(
    aliceAC.docs[0].data().text,
    'Charlie and Alice',
  );

  await assertFails(getDoc(conv(bob, AC)));
  await assertFails(getDoc(conv(charlie, AB)));

  await assertFails(
    getDocs(orderedHistory(bob, AC)),
  );

  await assertFails(
    getDocs(orderedHistory(charlie, AB)),
  );

  const bobResult = await assertSucceeds(
    getDocs(ownConversations(bob, B)),
  );

  const charlieResult = await assertSucceeds(
    getDocs(ownConversations(charlie, C)),
  );

  assert.deepEqual(
    bobResult.docs.map(d => d.id),
    [AB],
  );

  assert.deepEqual(
    charlieResult.docs.map(d => d.id),
    [AC],
  );
});

// Verify that immutable conversation metadata remains
// unchanged even when accompanied by message activity.
async function assertImmutableConversationField(changes) {
  await createAB();

  const alice = dbFor(A);

  const before = await assertSucceeds(
    getDoc(conv(alice)),
  );

  const batch = writeBatch(alice);

  batch.set(
    msg(alice, 'message-01'),
    message(A, 'Local validation message'),
  );

  batch.update(conv(alice), {
    ...changes,
    lastMessageId: 'message-01',
    updatedAt: serverTimestamp(),
  });

  await assertFails(batch.commit());

  const after = await assertSucceeds(
    getDoc(conv(alice)),
  );

  assert.deepEqual(after.data(), before.data());

  const historyAfter = await assertSucceeds(
    getDocs(orderedHistory(alice)),
  );

  assert.equal(historyAfter.size, 0);

  // Positive control: ordinary message transmission
  // remains available after the rejected operation.
  await assertSucceeds(
    send(alice, A, 'message-01', 'Valid message'),
  );

  const finalParent = await assertSucceeds(
    getDoc(conv(alice)),
  );

  const finalMessage = await assertSucceeds(
    getDoc(msg(alice, 'message-01')),
  );

  assert.equal(
    finalParent.data().lastMessageId,
    'message-01',
  );

  assert.equal(
    finalMessage.data().text,
    'Valid message',
  );

  for (const field of [
    'participantUids',
    'participantSentryIds',
    'createdBy',
    'createdAt',
  ]) {
    assert.deepEqual(
      finalParent.data()[field],
      before.data()[field],
    );
  }
}

test('MS-T41: participant UID membership is immutable', async () => {
  await assertImmutableConversationField({
    participantUids: [A.uid, C.uid],
  });
});

test('MS-T42: participant SENTRY identities are immutable', async () => {
  await assertImmutableConversationField({
    participantSentryIds: [A.id, C.id],
  });
});

test('MS-T43: conversation creator is immutable', async () => {
  await assertImmutableConversationField({
    createdBy: B.uid,
  });
});

test('MS-T44: conversation creation timestamp is immutable', async () => {
  await assertImmutableConversationField({
    createdAt: FIXTURE_TIME,
  });
});


// ==================================================
// PHASE 3.6.2-C4: SENDER ATTRIBUTION
// AND MESSAGE INTEGRITY
// Disposable local emulator only.
// ==================================================

async function assertRejectedMessage(candidate) {
  await createAB();

  const alice = dbFor(A);

  const before = await assertSucceeds(
    getDoc(conv(alice)),
  );

  const batch = writeBatch(alice);

  batch.set(
    msg(alice, 'message-01'),
    candidate,
  );

  batch.update(conv(alice), {
    lastMessageId: 'message-01',
    updatedAt: serverTimestamp(),
  });

  await assertFails(batch.commit());

  const after = await assertSucceeds(
    getDoc(conv(alice)),
  );

  assert.deepEqual(
    after.data(),
    before.data(),
  );

  await assertEmptyConversation();

  // Positive control: valid message submission
  // remains available after validation rejection.
  await assertSucceeds(
    send(alice, A, 'message-01', 'Valid message'),
  );

  const saved = await assertSucceeds(
    getDoc(msg(alice, 'message-01')),
  );

  assert.equal(saved.data().senderUid, A.uid);
  assert.equal(saved.data().text, 'Valid message');
}

test('MS-T45: unauthenticated message submission is denied', async () => {
  await createAB();

  await assertFails(
    send(guest(), A, 'message-01', 'Guest message'),
  );

  await assertEmptyConversation();

  await assertSucceeds(
    send(dbFor(A), A, 'message-01', 'Authenticated message'),
  );
});

test('MS-T46: message sender UID must match authenticated participant', async () => {
  await assertRejectedMessage(
    message(B, 'Sender validation fixture'),
  );
});

test('MS-T47: all required message fields must be present', async () => {
  const candidate = message(A);

  delete candidate.text;

  await assertRejectedMessage(candidate);
});

test('MS-T48: unexpected message fields are denied', async () => {
  await assertRejectedMessage({
    ...message(A),
    unexpected: true,
  });
});

test('MS-T49: unsupported message types are denied', async () => {
  await assertRejectedMessage({
    ...message(A),
    type: 'unsupported',
  });
});

test('MS-T50: message text must be a string', async () => {
  await assertRejectedMessage({
    ...message(A),
    text: 12345,
  });
});

test('MS-T51: message creation timestamp must be server-authoritative', async () => {
  await assertRejectedMessage({
    ...message(A),
    createdAt: FIXTURE_TIME,
  });
});

test('MS-T52: valid messages preserve exact schema and sender attribution', async () => {
  await createAB();

  const alice = dbFor(A);
  const bob = dbFor(B);

  await assertSucceeds(
    send(alice, A, 'message-01', 'Message from Alice'),
  );

  const firstParent = await assertSucceeds(
    getDoc(conv(alice)),
  );

  const firstMessage = await assertSucceeds(
    getDoc(msg(bob, 'message-01')),
  );

  assert.ok(
    firstMessage.data().createdAt.isEqual(
      firstParent.data().updatedAt,
    ),
  );

  await assertSucceeds(
    send(bob, B, 'message-02', 'Message from Bob'),
  );

  const secondParent = await assertSucceeds(
    getDoc(conv(bob)),
  );

  const secondMessage = await assertSucceeds(
    getDoc(msg(alice, 'message-02')),
  );

  const expectedFields = [
    'senderUid',
    'text',
    'type',
    'createdAt',
  ].sort();

  for (const snapshot of [
    firstMessage,
    secondMessage,
  ]) {
    const data = snapshot.data();

    assert.deepEqual(
      Object.keys(data).sort(),
      expectedFields,
    );

    assert.equal(data.type, 'text');
    assert.ok(data.createdAt instanceof Timestamp);
    assert.equal(typeof data.text, 'string');
  }

  assert.equal(firstMessage.data().senderUid, A.uid);
  assert.equal(secondMessage.data().senderUid, B.uid);

  assert.equal(firstMessage.data().text, 'Message from Alice');
  assert.equal(secondMessage.data().text, 'Message from Bob');

  assert.equal(
    secondParent.data().lastMessageId,
    'message-02',
  );

  assert.ok(
    secondMessage.data().createdAt.isEqual(
      secondParent.data().updatedAt,
    ),
  );

  assert.ok(
    secondMessage.data().createdAt.toMillis() >=
      firstMessage.data().createdAt.toMillis(),
  );

  const messages = await assertSucceeds(
    getDocs(orderedHistory(alice)),
  );

  assert.equal(messages.size, 2);
});


// ==================================================
// PHASE 3.6.2-C5: ATOMIC CONSISTENCY
// AND CONCURRENT MESSAGE OPERATIONS
// Disposable local emulator only.
// ==================================================

test('MS-T53: sequential messages preserve activity consistency', async () => {
  await createAB();

  const alice = dbFor(A);

  await assertSucceeds(
    send(alice, A, 'message-01', 'First message'),
  );

  const first = await assertSucceeds(
    getDoc(msg(alice, 'message-01')),
  );

  await assertSucceeds(
    send(dbFor(B), B, 'message-02', 'Second message'),
  );

  const parent = await assertSucceeds(
    getDoc(conv(alice)),
  );

  const latest = await assertSucceeds(
    getDoc(msg(alice, 'message-02')),
  );

  assert.equal(parent.data().lastMessageId, 'message-02');

  assert.ok(
    parent.data().updatedAt.isEqual(
      latest.data().createdAt,
    ),
  );

  const original = await assertSucceeds(
    getDoc(msg(alice, 'message-01')),
  );

  assert.deepEqual(original.data(), first.data());

  const messages = await assertSucceeds(
    getDocs(orderedHistory(alice)),
  );

  assert.equal(messages.size, 2);
});

test('MS-T54: repeated logical message submission preserves committed state', async () => {
  await createAB();

  const alice = dbFor(A);

  await assertSucceeds(
    send(alice, A, 'message-01', 'Original message'),
  );

  const original = await assertSucceeds(
    getDoc(msg(alice, 'message-01')),
  );

  await assertSucceeds(
    send(dbFor(B), B, 'message-02', 'Recipient reply'),
  );

  const parentBefore = await assertSucceeds(
    getDoc(conv(alice)),
  );

  // Reusing a committed logical message identifier
  // must not modify history or reset activity metadata.
  await assertFails(
    send(alice, A, 'message-01', 'Original message'),
  );

  const parentAfter = await assertSucceeds(
    getDoc(conv(alice)),
  );

  const originalAfter = await assertSucceeds(
    getDoc(msg(alice, 'message-01')),
  );

  assert.deepEqual(
    parentAfter.data(),
    parentBefore.data(),
  );

  assert.deepEqual(
    originalAfter.data(),
    original.data(),
  );

  const messages = await assertSucceeds(
    getDocs(orderedHistory(alice)),
  );

  assert.equal(messages.size, 2);
});

test('MS-T55: incomplete multi-message operation preserves empty conversation', async () => {
  await createAB();

  const alice = dbFor(A);

  const before = await assertSucceeds(
    getDoc(conv(alice)),
  );

  const batch = writeBatch(alice);

  batch.set(
    msg(alice, 'message-01'),
    message(A, 'First validation fixture'),
  );

  batch.set(
    msg(alice, 'message-02'),
    message(A, 'Second validation fixture'),
  );

  batch.update(conv(alice), {
    lastMessageId: 'message-02',
    updatedAt: serverTimestamp(),
  });

  await assertFails(batch.commit());

  const after = await assertSucceeds(
    getDoc(conv(alice)),
  );

  assert.deepEqual(after.data(), before.data());

  await assertEmptyConversation();

  // Positive control.
  await assertSucceeds(
    send(alice, A, 'message-01', 'Valid single message'),
  );
});

test('MS-T56: conversation initialization and first message remain separate operations', async () => {
  const alice = dbFor(A);

  const batch = writeBatch(alice);

  batch.set(conv(alice), {
    ...conversation(A, B, A),
    lastMessageId: 'message-01',
  });

  batch.set(
    msg(alice, 'message-01'),
    message(A, 'Initialization fixture'),
  );

  await assertFails(batch.commit());

  const conversations = await assertSucceeds(
    getDocs(ownConversations(alice, A)),
  );

  assert.equal(conversations.size, 0);

  // The approved initialization sequence remains valid.
  await createAB();

  await assertEmptyConversation();

  await assertSucceeds(
    send(alice, A, 'message-01', 'First valid message'),
  );
});

test('MS-T57: message creation requires an existing parent conversation', async () => {
  const alice = dbFor(A);

  await assertFails(
    setDoc(
      msg(alice, 'message-01'),
      message(A, 'Missing parent fixture'),
    ),
  );

  await createAB();

  // The rejected submission must not leave an orphan message.
  await assertEmptyConversation();

  await assertSucceeds(
    send(alice, A, 'message-01', 'Valid message'),
  );
});

test('MS-T58: concurrent bidirectional messages preserve both committed documents', async () => {
  await createAB();

  const alice = dbFor(A);
  const bob = dbFor(B);

  const results = await Promise.allSettled([
    send(alice, A, 'message-alice', 'Concurrent Alice message'),
    send(bob, B, 'message-bob', 'Concurrent Bob message'),
  ]);

  for (const result of results) {
    assert.equal(
      result.status,
      'fulfilled',
      result.status === 'rejected'
        ? String(result.reason)
        : undefined,
    );
  }

  const messages = await assertSucceeds(
    getDocs(orderedHistory(alice)),
  );

  assert.equal(messages.size, 2);

  assert.deepEqual(
    messages.docs.map(d => d.id).sort(),
    ['message-alice', 'message-bob'],
  );

  const aliceMessage = await assertSucceeds(
    getDoc(msg(bob, 'message-alice')),
  );

  const bobMessage = await assertSucceeds(
    getDoc(msg(alice, 'message-bob')),
  );

  assert.equal(aliceMessage.data().senderUid, A.uid);
  assert.equal(bobMessage.data().senderUid, B.uid);

  const parent = await assertSucceeds(
    getDoc(conv(alice)),
  );

  assert.ok(
    ['message-alice', 'message-bob'].includes(
      parent.data().lastMessageId,
    ),
  );

  const referencedMessage = await assertSucceeds(
    getDoc(
      msg(alice, parent.data().lastMessageId),
    ),
  );

  assert.ok(
    parent.data().updatedAt.isEqual(
      referencedMessage.data().createdAt,
    ),
  );

  for (const snapshot of [aliceMessage, bobMessage]) {
    const activity = parent.data().updatedAt;
    const created = snapshot.data().createdAt;

    assert.ok(
      activity.seconds > created.seconds ||
      (
        activity.seconds === created.seconds &&
        activity.nanoseconds >= created.nanoseconds
      ),
    );
  }
});

test('MS-T59: concurrent duplicate submissions persist one logical message', async () => {
  await createAB();

  const firstClient = dbFor(A);
  const secondClient = dbFor(A);

  const results = await Promise.allSettled([
    send(
      firstClient,
      A,
      'message-stable-id',
      'Single logical message',
    ),
    send(
      secondClient,
      A,
      'message-stable-id',
      'Single logical message',
    ),
  ]);

  const successful = results.filter(
    result => result.status === 'fulfilled',
  );

  const rejected = results.filter(
    result => result.status === 'rejected',
  );

  assert.equal(successful.length, 1);
  assert.equal(rejected.length, 1);

  assert.equal(
    rejected[0].reason.code,
    'permission-denied',
  );

  const messages = await assertSucceeds(
    getDocs(orderedHistory(firstClient)),
  );

  assert.equal(messages.size, 1);
  assert.equal(messages.docs[0].id, 'message-stable-id');

  assert.equal(
    messages.docs[0].data().text,
    'Single logical message',
  );

  const parent = await assertSucceeds(
    getDoc(conv(firstClient)),
  );

  assert.equal(
    parent.data().lastMessageId,
    'message-stable-id',
  );

  assert.ok(
    parent.data().updatedAt.isEqual(
      messages.docs[0].data().createdAt,
    ),
  );
});

test('MS-T60: concurrent activity remains isolated between conversations', async () => {
  await createAB();

  const alice = dbFor(A);
  const charlie = dbFor(C);

  await assertSucceeds(
    setDoc(
      conv(charlie, AC),
      conversation(C, A, C),
    ),
  );

  await Promise.all([
    assertSucceeds(
      send(alice, A, 'message-ab', 'AB conversation', AB),
    ),
    assertSucceeds(
      send(charlie, C, 'message-ac', 'AC conversation', AC),
    ),
  ]);

  const parentAB = await assertSucceeds(
    getDoc(conv(alice, AB)),
  );

  const parentAC = await assertSucceeds(
    getDoc(conv(alice, AC)),
  );

  assert.equal(parentAB.data().lastMessageId, 'message-ab');
  assert.equal(parentAC.data().lastMessageId, 'message-ac');

  const messagesAB = await assertSucceeds(
    getDocs(orderedHistory(alice, AB)),
  );

  const messagesAC = await assertSucceeds(
    getDocs(orderedHistory(alice, AC)),
  );

  assert.equal(messagesAB.size, 1);
  assert.equal(messagesAC.size, 1);

  assert.equal(messagesAB.docs[0].data().text, 'AB conversation');
  assert.equal(messagesAC.docs[0].data().text, 'AC conversation');

  assert.ok(
    parentAB.data().updatedAt.isEqual(
      messagesAB.docs[0].data().createdAt,
    ),
  );

  assert.ok(
    parentAC.data().updatedAt.isEqual(
      messagesAC.docs[0].data().createdAt,
    ),
  );
});



// ==================================================
// PHASE 3.6.2-C6: QUERY CONSTRAINTS
// AND MESSAGE TEXT BOUNDARIES
// Disposable local emulator only.
// ==================================================

test('MS-T61: conversation queries require membership constraints', async () => {
  await createAB();

  const alice = dbFor(A);

  const unrestricted = query(
    collection(alice, 'conversations'),
    limit(30),
  );

  await assertFails(getDocs(unrestricted));

  const permitted = await assertSucceeds(
    getDocs(ownConversations(alice, A)),
  );

  assert.equal(permitted.size, 1);
  assert.equal(permitted.docs[0].id, AB);
});

test('MS-T62: conversation queries enforce the maximum page size', async () => {
  await createAB();

  const alice = dbFor(A);

  const unbounded = query(
    collection(alice, 'conversations'),
    where('participantUids', 'array-contains', A.uid),
    orderBy('updatedAt', 'desc'),
    orderBy(documentId(), 'desc'),
  );

  await assertFails(getDocs(unbounded));

  await assertFails(
    getDocs(ownConversations(alice, A, 31)),
  );

  const bounded = await assertSucceeds(
    getDocs(ownConversations(alice, A, 30)),
  );

  assert.equal(bounded.size, 1);
  assert.equal(bounded.docs[0].id, AB);
});

test('MS-T63: membership queries respect the authenticated identity', async () => {
  await createAB();

  const alice = dbFor(A);
  const bob = dbFor(B);
  const charlie = dbFor(C);

  await assertSucceeds(
    setDoc(
      conv(charlie, AC),
      conversation(C, A, C),
    ),
  );

  const aliceResults = await assertSucceeds(
    getDocs(ownConversations(alice, A)),
  );

  const bobResults = await assertSucceeds(
    getDocs(ownConversations(bob, B)),
  );

  const charlieResults = await assertSucceeds(
    getDocs(ownConversations(charlie, C)),
  );

  assert.equal(aliceResults.size, 2);
  assert.deepEqual(
    bobResults.docs.map(d => d.id),
    [AB],
  );

  assert.deepEqual(
    charlieResults.docs.map(d => d.id),
    [AC],
  );

  await assertFails(
    getDocs(ownConversations(bob, A)),
  );

  await assertFails(
    getDocs(ownConversations(charlie, A)),
  );
});

test('MS-T64: message queries enforce the maximum page size', async () => {
  await createAB();

  const alice = dbFor(A);

  await assertSucceeds(
    send(alice, A, 'message-01', 'Page size fixture'),
  );

  const unbounded = query(
    history(alice),
    orderBy('createdAt', 'desc'),
    orderBy(documentId(), 'desc'),
  );

  await assertFails(getDocs(unbounded));

  await assertFails(
    getDocs(orderedHistory(alice, AB, 51)),
  );

  const bounded = await assertSucceeds(
    getDocs(orderedHistory(alice, AB, 50)),
  );

  assert.equal(bounded.size, 1);
  assert.equal(bounded.docs[0].id, 'message-01');
});

test('MS-T65: conversation cursor pagination preserves membership and ordering', async () => {
  await createAB();

  const alice = dbFor(A);
  const charlie = dbFor(C);

  await assertSucceeds(
    setDoc(
      conv(charlie, AC),
      conversation(C, A, C),
    ),
  );

  const full = await assertSucceeds(
    getDocs(ownConversations(alice, A)),
  );

  assert.equal(full.size, 2);

  const baseQuery = ownConversations(alice, A, 1);

  const firstPage = await assertSucceeds(
    getDocs(baseQuery),
  );

  assert.equal(firstPage.size, 1);

  const secondPage = await assertSucceeds(
    getDocs(
      query(
        baseQuery,
        startAfter(firstPage.docs[0]),
      ),
    ),
  );

  assert.equal(secondPage.size, 1);

  const finalPage = await assertSucceeds(
    getDocs(
      query(
        baseQuery,
        startAfter(secondPage.docs[0]),
      ),
    ),
  );

  assert.equal(finalPage.size, 0);

  const retrievedIds = [
    firstPage.docs[0].id,
    secondPage.docs[0].id,
  ];

  assert.equal(new Set(retrievedIds).size, 2);

  assert.deepEqual(
    retrievedIds,
    full.docs.map(d => d.id),
  );

  assert.deepEqual(
    [...retrievedIds].sort(),
    [AB, AC].sort(),
  );
});

test('MS-T66: message cursor pagination preserves complete history', async () => {
  await createAB();

  const alice = dbFor(A);
  const bob = dbFor(B);

  await assertSucceeds(
    send(alice, A, 'message-01', 'First'),
  );

  await assertSucceeds(
    send(bob, B, 'message-02', 'Second'),
  );

  await assertSucceeds(
    send(alice, A, 'message-03', 'Third'),
  );

  const full = await assertSucceeds(
    getDocs(orderedHistory(alice)),
  );

  assert.equal(full.size, 3);

  const baseQuery = orderedHistory(alice, AB, 2);

  const firstPage = await assertSucceeds(
    getDocs(baseQuery),
  );

  assert.equal(firstPage.size, 2);

  const secondPage = await assertSucceeds(
    getDocs(
      query(
        baseQuery,
        startAfter(firstPage.docs[1]),
      ),
    ),
  );

  assert.equal(secondPage.size, 1);

  const finalPage = await assertSucceeds(
    getDocs(
      query(
        baseQuery,
        startAfter(secondPage.docs[0]),
      ),
    ),
  );

  assert.equal(finalPage.size, 0);

  const retrievedIds = [
    ...firstPage.docs.map(d => d.id),
    ...secondPage.docs.map(d => d.id),
  ];

  assert.equal(new Set(retrievedIds).size, 3);

  assert.deepEqual(
    retrievedIds,
    full.docs.map(d => d.id),
  );

  assert.deepEqual(
    [...retrievedIds].sort(),
    ['message-01', 'message-02', 'message-03'],
  );
});

test('MS-T67: multibyte BMP text respects the 2000-character boundary', async () => {
  await createAB();

  const alice = dbFor(A);

  // Each character occupies multiple UTF-8 bytes,
  // but one UTF-16 code unit.
  const valid = '\u4E2D'.repeat(2000);
  const oversized = '\u4E2D'.repeat(2001);

  await assertSucceeds(
    send(alice, A, 'message-valid', valid),
  );

  const before = await assertSucceeds(
    getDoc(conv(alice)),
  );

  await assertFails(
    send(alice, A, 'message-oversized', oversized),
  );

  const after = await assertSucceeds(
    getDoc(conv(alice)),
  );

  assert.deepEqual(after.data(), before.data());

  const saved = await assertSucceeds(
    getDoc(msg(dbFor(B), 'message-valid')),
  );

  assert.equal(saved.data().text, valid);

  const rejected = await assertSucceeds(
    getDoc(msg(alice, 'message-oversized')),
  );

  assert.equal(rejected.exists(), false);
});

test('MS-T68: supplementary Unicode length semantics are characterized', async () => {
  await createAB();

  const alice = dbFor(A);

  const symbol = '\u{1F642}';
  const baseline = symbol.repeat(1000);
  const boundary = symbol.repeat(2000);
  const oversized = symbol.repeat(2001);

  // 1000 supplementary Unicode code points occupy
  // 2000 UTF-16 code units.
  await assertSucceeds(
    send(alice, A, 'message-1000', baseline),
  );

  const beforeBoundary = await assertSucceeds(
    getDoc(conv(alice)),
  );

  let boundaryAccepted = false;

  try {
    await send(
      alice,
      A,
      'message-2000',
      boundary,
    );

    boundaryAccepted = true;
  } catch (error) {
    assert.equal(error.code, 'permission-denied');
  }

  const afterBoundary = await assertSucceeds(
    getDoc(conv(alice)),
  );

  if (boundaryAccepted) {
    assert.equal(
      afterBoundary.data().lastMessageId,
      'message-2000',
    );

    const saved = await assertSucceeds(
      getDoc(msg(alice, 'message-2000')),
    );

    assert.equal(saved.data().text, boundary);
  } else {
    assert.deepEqual(
      afterBoundary.data(),
      beforeBoundary.data(),
    );

    const missing = await assertSucceeds(
      getDoc(msg(alice, 'message-2000')),
    );

    assert.equal(missing.exists(), false);
  }

  await assertFails(
    send(
      alice,
      A,
      'message-2001',
      oversized,
    ),
  );

  const finalParent = await assertSucceeds(
    getDoc(conv(alice)),
  );

  assert.deepEqual(
    finalParent.data(),
    afterBoundary.data(),
  );

  console.log(
    '[C6-UNICODE] 1000 supplementary code points: ACCEPTED',
  );

  console.log(
    '[C6-UNICODE] 2000 supplementary code points: ' +
      (boundaryAccepted ? 'ACCEPTED' : 'REJECTED'),
  );

  console.log(
    '[C6-UNICODE] 2001 supplementary code points: REJECTED',
  );

  const messages = await assertSucceeds(
    getDocs(orderedHistory(alice)),
  );

  assert.equal(
    messages.size,
    boundaryAccepted ? 2 : 1,
  );
});

test('MS-T69: nonblank text preserves submitted whitespace', async () => {
  await createAB();

  const alice = dbFor(A);

  const text = '  Selamat pagi\nPROJECT SENTRY\t  ';

  await assertSucceeds(
    send(alice, A, 'message-whitespace', text),
  );

  const saved = await assertSucceeds(
    getDoc(
      msg(
        dbFor(B),
        'message-whitespace',
      ),
    ),
  );

  assert.equal(saved.data().text, text);
  assert.ok(saved.data().text.trim().length > 0);
});

test('MS-T70: message retrieval requires an existing authorized parent', async () => {
  const alice = dbFor(A);

  await assertFails(
    getDoc(msg(alice, 'message-01')),
  );

  await assertFails(
    getDocs(orderedHistory(alice)),
  );

  await createAB();

  const empty = await assertSucceeds(
    getDocs(orderedHistory(alice)),
  );

  assert.equal(empty.size, 0);

  await assertSucceeds(
    send(alice, A, 'message-01', 'Valid history'),
  );

  const permitted = await assertSucceeds(
    getDocs(orderedHistory(dbFor(B))),
  );

  assert.equal(permitted.size, 1);

  await assertFails(
    getDocs(orderedHistory(dbFor(C))),
  );
});
