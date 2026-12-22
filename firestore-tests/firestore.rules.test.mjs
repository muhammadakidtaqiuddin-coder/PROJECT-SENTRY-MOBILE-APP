
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { before, after, beforeEach, test } from 'node:test';

import {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} from '@firebase/rules-unit-testing';

import {
  doc,
  collection,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
  deleteDoc,
  writeBatch,
  serverTimestamp,
  Timestamp,
} from 'firebase/firestore';

// --------------------------------------------------
// Test environment configuration
// --------------------------------------------------

const PROJECT_ID = 'demo-project-sentry';
const EMULATOR_HOST = '127.0.0.1';
const EMULATOR_PORT = 8080;

const ALICE_UID = 'test-alice';
const BOB_UID = 'test-bob';
const CHARLIE_UID = 'test-charlie';

const ALICE_ID = 'SNT-ABCD-EFGH-JKLM';
const BOB_ID = 'SNT-NPQR-STUV-WXYZ';
const CHARLIE_ID = 'SNT-2345-6789-ABCD';

const CREATED_AT = Timestamp.fromDate(
  new Date('2026-12-01T08:00:00.000Z'),
);

let testEnv;

// --------------------------------------------------
// Reference helpers
// --------------------------------------------------

function profileRef(db, uid) {
  return doc(db, 'users', uid);
}

function directoryRef(db, sentryId) {
  return doc(db, 'userDirectory', sentryId);
}

function contactRef(db, ownerUid, contactUid) {
  return doc(db, 'users', ownerUid, 'contacts', contactUid);
}

function contactsRef(db, ownerUid) {
  return collection(db, 'users', ownerUid, 'contacts');
}

function authenticatedDb(uid) {
  return testEnv.authenticatedContext(uid).firestore();
}

function unauthenticatedDb() {
  return testEnv.unauthenticatedContext().firestore();
}

// --------------------------------------------------
// Test data helpers
// --------------------------------------------------

function legacyProfile(displayName) {
  return {
    displayName,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
}

function sentryProfile(displayName, sentryId) {
  return {
    ...legacyProfile(displayName),
    sentryId,
  };
}

function directoryEntry(uid, displayName) {
  return {
    uid,
    displayName,
    createdAt: serverTimestamp(),
  };
}

function contactData(sentryId) {
  return {
    sentryId,
    addedAt: serverTimestamp(),
  };
}

async function seedIdentity(uid, sentryId, displayName) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    const batch = writeBatch(db);

    batch.set(profileRef(db, uid), {
      displayName,
      sentryId,
      createdAt: CREATED_AT,
      updatedAt: CREATED_AT,
    });

    batch.set(directoryRef(db, sentryId), {
      uid,
      displayName,
      createdAt: CREATED_AT,
    });

    await batch.commit();
  });
}

async function seedLegacyProfile(uid, displayName) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();

    await setDoc(profileRef(db, uid), {
      displayName,
      createdAt: CREATED_AT,
      updatedAt: CREATED_AT,
    });
  });
}

async function seedContact(ownerUid, contactUid, sentryId) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();

    await setDoc(contactRef(db, ownerUid, contactUid), {
      sentryId,
      addedAt: CREATED_AT,
    });
  });
}

function registerIdentity(db, uid, sentryId, displayName) {
  const batch = writeBatch(db);

  batch.set(
    profileRef(db, uid),
    sentryProfile(displayName, sentryId),
  );

  batch.set(
    directoryRef(db, sentryId),
    directoryEntry(uid, displayName),
  );

  return batch.commit();
}

async function seedAliceAndBob() {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');
  await seedIdentity(BOB_UID, BOB_ID, 'Bob');
}

// --------------------------------------------------
// Test lifecycle
// --------------------------------------------------

before(async () => {
  const rules = readFileSync(
    new URL('../firestore.rules', import.meta.url),
    'utf8',
  );

  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host: EMULATOR_HOST,
      port: EMULATOR_PORT,
      rules,
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

after(async () => {
  if (testEnv) {
    await testEnv.cleanup();
  }
});

// ==================================================
// CATEGORY A: Profile access and identity lifecycle
// ==================================================

test('CS-T01: Unauthenticated profile access is denied', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = unauthenticatedDb();

  await assertFails(
    getDoc(profileRef(db, ALICE_UID)),
  );
});

test('CS-T02: Owner can read own profile', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);

  const snapshot = await assertSucceeds(
    getDoc(profileRef(db, ALICE_UID)),
  );

  assert.equal(snapshot.exists(), true);
  assert.equal(snapshot.data().sentryId, ALICE_ID);
});

test('CS-T03: Another user cannot read private profile', async () => {
  await seedAliceAndBob();

  const db = authenticatedDb(BOB_UID);

  await assertFails(
    getDoc(profileRef(db, ALICE_UID)),
  );
});

test('CS-T04: Valid legacy profile creation is allowed', async () => {
  const db = authenticatedDb(ALICE_UID);

  await assertSucceeds(
    setDoc(
      profileRef(db, ALICE_UID),
      legacyProfile('Alice'),
    ),
  );
});

test('CS-T05: Atomic SENTRY identity creation is allowed', async () => {
  const db = authenticatedDb(ALICE_UID);

  await assertSucceeds(
    registerIdentity(db, ALICE_UID, ALICE_ID, 'Alice'),
  );

  const profile = await assertSucceeds(
    getDoc(profileRef(db, ALICE_UID)),
  );

  const directory = await assertSucceeds(
    getDoc(directoryRef(db, ALICE_ID)),
  );

  assert.equal(profile.data().sentryId, ALICE_ID);
  assert.equal(directory.data().uid, ALICE_UID);
  assert.equal(directory.data().displayName, 'Alice');
});

test('CS-T06: SENTRY profile without directory entry is denied', async () => {
  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    setDoc(
      profileRef(db, ALICE_UID),
      sentryProfile('Alice', ALICE_ID),
    ),
  );
});

test('CS-T07: Directory entry without matching profile is denied', async () => {
  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    setDoc(
      directoryRef(db, ALICE_ID),
      directoryEntry(ALICE_UID, 'Alice'),
    ),
  );
});

test('CS-T08: Duplicate SENTRY ID allocation is denied', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(BOB_UID);

  await assertFails(
    registerIdentity(db, BOB_UID, ALICE_ID, 'Bob'),
  );
});

test('CS-T09: Existing SENTRY ID cannot be modified', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);
  const batch = writeBatch(db);

  batch.update(profileRef(db, ALICE_UID), {
    sentryId: CHARLIE_ID,
    updatedAt: serverTimestamp(),
  });

  batch.set(
    directoryRef(db, CHARLIE_ID),
    directoryEntry(ALICE_UID, 'Alice'),
  );

  await assertFails(batch.commit());
});

test('CS-T10: Valid legacy profile migration is allowed', async () => {
  await seedLegacyProfile(ALICE_UID, 'Alice');

  const db = authenticatedDb(ALICE_UID);
  const batch = writeBatch(db);

  batch.update(profileRef(db, ALICE_UID), {
    sentryId: ALICE_ID,
    updatedAt: serverTimestamp(),
  });

  batch.set(
    directoryRef(db, ALICE_ID),
    directoryEntry(ALICE_UID, 'Alice'),
  );

  await assertSucceeds(batch.commit());

  const profile = await assertSucceeds(
    getDoc(profileRef(db, ALICE_UID)),
  );

  assert.equal(profile.data().sentryId, ALICE_ID);
  assert.equal(
    profile.data().createdAt.toMillis(),
    CREATED_AT.toMillis(),
  );
});

test('CS-T11: Migration cannot change original creation timestamp', async () => {
  await seedLegacyProfile(ALICE_UID, 'Alice');

  const db = authenticatedDb(ALICE_UID);
  const batch = writeBatch(db);

  batch.update(profileRef(db, ALICE_UID), {
    sentryId: ALICE_ID,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  });

  batch.set(
    directoryRef(db, ALICE_ID),
    directoryEntry(ALICE_UID, 'Alice'),
  );

  await assertFails(batch.commit());
});

test('CS-T12: Migration cannot simultaneously change display name', async () => {
  await seedLegacyProfile(ALICE_UID, 'Alice');

  const db = authenticatedDb(ALICE_UID);
  const batch = writeBatch(db);

  batch.update(profileRef(db, ALICE_UID), {
    sentryId: ALICE_ID,
    displayName: 'Alice Changed',
    updatedAt: serverTimestamp(),
  });

  batch.set(
    directoryRef(db, ALICE_ID),
    directoryEntry(ALICE_UID, 'Alice Changed'),
  );

  await assertFails(batch.commit());
});

test('CS-T13: Atomic profile and directory name update is allowed', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);
  const batch = writeBatch(db);

  batch.update(profileRef(db, ALICE_UID), {
    displayName: 'Alice Updated',
    updatedAt: serverTimestamp(),
  });

  batch.update(directoryRef(db, ALICE_ID), {
    displayName: 'Alice Updated',
  });

  await assertSucceeds(batch.commit());

  const profile = await assertSucceeds(
    getDoc(profileRef(db, ALICE_UID)),
  );

  const directory = await assertSucceeds(
    getDoc(directoryRef(db, ALICE_ID)),
  );

  assert.equal(profile.data().displayName, 'Alice Updated');
  assert.equal(directory.data().displayName, 'Alice Updated');
});

test('CS-T14: Inconsistent profile name update is denied', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    updateDoc(profileRef(db, ALICE_UID), {
      displayName: 'Alice Updated',
      updatedAt: serverTimestamp(),
    }),
  );
});

// ==================================================
// CATEGORY B: User directory security
// ==================================================

test('CS-T15: Authenticated exact SENTRY ID lookup is allowed', async () => {
  await seedAliceAndBob();

  const db = authenticatedDb(ALICE_UID);

  const snapshot = await assertSucceeds(
    getDoc(directoryRef(db, BOB_ID)),
  );

  assert.equal(snapshot.exists(), true);
  assert.equal(snapshot.data().uid, BOB_UID);
  assert.equal(snapshot.data().displayName, 'Bob');

  assert.deepEqual(
    Object.keys(snapshot.data()).sort(),
    ['createdAt', 'displayName', 'uid'].sort(),
  );
});

test('CS-T16: Unauthenticated directory lookup is denied', async () => {
  await seedIdentity(BOB_UID, BOB_ID, 'Bob');

  const db = unauthenticatedDb();

  await assertFails(
    getDoc(directoryRef(db, BOB_ID)),
  );
});

test('CS-T17: Directory collection queries are denied', async () => {
  await seedAliceAndBob();

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    getDocs(collection(db, 'userDirectory')),
  );
});

test('CS-T18: Directory identity impersonation is denied', async () => {
  await seedAliceAndBob();

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    setDoc(
      directoryRef(db, CHARLIE_ID),
      directoryEntry(BOB_UID, 'Bob'),
    ),
  );
});

test('CS-T19: Directory entry deletion is denied', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    deleteDoc(directoryRef(db, ALICE_ID)),
  );
});

// ==================================================
// CATEGORY C: Contact management and access isolation
// ==================================================

test('CS-T20: Valid contact creation is allowed', async () => {
  await seedAliceAndBob();

  const db = authenticatedDb(ALICE_UID);

  await assertSucceeds(
    setDoc(
      contactRef(db, ALICE_UID, BOB_UID),
      contactData(BOB_ID),
    ),
  );

  const snapshot = await assertSucceeds(
    getDoc(contactRef(db, ALICE_UID, BOB_UID)),
  );

  assert.equal(snapshot.exists(), true);
  assert.equal(snapshot.data().sentryId, BOB_ID);

  // Contact relationships must remain unidirectional.
  const bobDb = authenticatedDb(BOB_UID);

  const reciprocal = await assertSucceeds(
    getDoc(contactRef(bobDb, BOB_UID, ALICE_UID)),
  );

  assert.equal(reciprocal.exists(), false);
});


test('CS-T21: Self-contact creation is denied', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);
  const reference = contactRef(db, ALICE_UID, ALICE_UID);

  const beforeSnapshot = await assertSucceeds(
    getDoc(reference),
  );

  assert.equal(beforeSnapshot.exists(), false);

  await assertFails(
    setDoc(reference, contactData(ALICE_ID)),
  );

  const afterSnapshot = await assertSucceeds(
    getDoc(reference),
  );

  assert.equal(afterSnapshot.exists(), false);
});


test('CS-T22: Duplicate contact creation is denied', async () => {
  await seedAliceAndBob();
  await seedContact(ALICE_UID, BOB_UID, BOB_ID);

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    setDoc(
      contactRef(db, ALICE_UID, BOB_UID),
      contactData(BOB_ID),
    ),
  );
});

test('CS-T23: Mismatched contact UID and SENTRY ID are denied', async () => {
  await seedAliceAndBob();
  await seedIdentity(CHARLIE_UID, CHARLIE_ID, 'Charlie');

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    setDoc(
      contactRef(db, ALICE_UID, BOB_UID),
      contactData(CHARLIE_ID),
    ),
  );
});

test('CS-T24: Contact with nonexistent directory entry is denied', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    setDoc(
      contactRef(db, ALICE_UID, CHARLIE_UID),
      contactData(CHARLIE_ID),
    ),
  );
});

test('CS-T25: Owner can list own contacts', async () => {
  await seedAliceAndBob();
  await seedContact(ALICE_UID, BOB_UID, BOB_ID);

  const db = authenticatedDb(ALICE_UID);

  const snapshot = await assertSucceeds(
    getDocs(contactsRef(db, ALICE_UID)),
  );

  assert.equal(snapshot.size, 1);
  assert.equal(snapshot.docs[0].id, BOB_UID);
});

test('CS-T26: Another user cannot list private contacts', async () => {
  await seedAliceAndBob();
  await seedContact(ALICE_UID, BOB_UID, BOB_ID);

  const db = authenticatedDb(BOB_UID);

  await assertFails(
    getDocs(contactsRef(db, ALICE_UID)),
  );
});


test('CS-T27: Another user cannot create contacts for an owner', async () => {
  await seedAliceAndBob();
  await seedIdentity(CHARLIE_UID, CHARLIE_ID, 'Charlie');

  const aliceDb = authenticatedDb(ALICE_UID);
  const ownerReference = contactRef(
    aliceDb,
    ALICE_UID,
    CHARLIE_UID,
  );

  const beforeSnapshot = await assertSucceeds(
    getDoc(ownerReference),
  );

  assert.equal(beforeSnapshot.exists(), false);

  const bobDb = authenticatedDb(BOB_UID);

  await assertFails(
    setDoc(
      contactRef(bobDb, ALICE_UID, CHARLIE_UID),
      contactData(CHARLIE_ID),
    ),
  );

  const afterSnapshot = await assertSucceeds(
    getDoc(ownerReference),
  );

  assert.equal(afterSnapshot.exists(), false);
});

test('CS-T28: Existing contact modification is denied', async () => {
  await seedAliceAndBob();
  await seedContact(ALICE_UID, BOB_UID, BOB_ID);

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    updateDoc(contactRef(db, ALICE_UID, BOB_UID), {
      addedAt: serverTimestamp(),
    }),
  );
});

test('CS-T29: Owner can remove own contact', async () => {
  await seedAliceAndBob();
  await seedContact(ALICE_UID, BOB_UID, BOB_ID);

  const db = authenticatedDb(ALICE_UID);

  await assertSucceeds(
    deleteDoc(contactRef(db, ALICE_UID, BOB_UID)),
  );

  const snapshot = await assertSucceeds(
    getDoc(contactRef(db, ALICE_UID, BOB_UID)),
  );

  assert.equal(snapshot.exists(), false);
});

test('CS-T30: Another user cannot remove private contacts', async () => {
  await seedAliceAndBob();
  await seedContact(ALICE_UID, BOB_UID, BOB_ID);

  const db = authenticatedDb(BOB_UID);

  await assertFails(
    deleteDoc(contactRef(db, ALICE_UID, BOB_UID)),
  );
});

// ==================================================
// CATEGORY D: Data integrity and validation
// ==================================================


test('CS-T31: Invalid SENTRY ID format is denied', async () => {
  const db = authenticatedDb(ALICE_UID);

  const beforeSnapshot = await assertSucceeds(
    getDoc(profileRef(db, ALICE_UID)),
  );

  assert.equal(beforeSnapshot.exists(), false);

  await assertFails(
    registerIdentity(
      db,
      ALICE_UID,
      'INVALID-ID',
      'Alice',
    ),
  );

  const afterSnapshot = await assertSucceeds(
    getDoc(profileRef(db, ALICE_UID)),
  );

  assert.equal(afterSnapshot.exists(), false);

  await testEnv.withSecurityRulesDisabled(async (context) => {
    const adminDb = context.firestore();

    const directorySnapshot = await getDoc(
      directoryRef(adminDb, 'INVALID-ID'),
    );

    assert.equal(directorySnapshot.exists(), false);
  });
});

test('CS-T32: Unexpected document fields are denied', async () => {
  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    setDoc(profileRef(db, ALICE_UID), {
      ...legacyProfile('Alice'),
      unexpectedField: 'not-allowed',
    }),
  );

  await seedAliceAndBob();

  await assertFails(
    setDoc(contactRef(db, ALICE_UID, BOB_UID), {
      ...contactData(BOB_ID),
      unexpectedField: 'not-allowed',
    }),
  );
});

test('CS-T33: Fabricated contact timestamp is denied', async () => {
  await seedAliceAndBob();

  const db = authenticatedDb(ALICE_UID);
  const reference = contactRef(db, ALICE_UID, BOB_UID);

  const beforeSnapshot = await assertSucceeds(
    getDoc(reference),
  );

  assert.equal(beforeSnapshot.exists(), false);

  await assertFails(
    setDoc(reference, {
      sentryId: BOB_ID,
      addedAt: CREATED_AT,
    }),
  );

  const afterSnapshot = await assertSucceeds(
    getDoc(reference),
  );

  assert.equal(afterSnapshot.exists(), false);
});


test('CS-T34: Legacy profile cannot create contacts before migration', async () => {
  await seedLegacyProfile(ALICE_UID, 'Alice');
  await seedIdentity(BOB_UID, BOB_ID, 'Bob');

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    setDoc(
      contactRef(db, ALICE_UID, BOB_UID),
      contactData(BOB_ID),
    ),
  );
});

// ==================================================
// CATEGORY E: Default-deny enforcement
// ==================================================

test('CS-T35: Unspecified collections deny access', async () => {
  const db = authenticatedDb(ALICE_UID);

  const reference = doc(
    db,
    'unspecifiedCollection',
    'test-document',
  );

  await assertFails(getDoc(reference));

  await assertFails(
    setDoc(reference, {
      value: 'unauthorised',
    }),
  );
});


// ==================================================
// CATEGORY F: Supplementary security regression tests
// ==================================================

test('CS-T36: Legacy profile name update is allowed', async () => {
  await seedLegacyProfile(ALICE_UID, 'Alice');

  const db = authenticatedDb(ALICE_UID);

  await assertSucceeds(
    updateDoc(profileRef(db, ALICE_UID), {
      displayName: 'Alice Updated',
      updatedAt: serverTimestamp(),
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(profileRef(db, ALICE_UID)),
  );

  assert.equal(snapshot.data().displayName, 'Alice Updated');
  assert.equal(
    snapshot.data().createdAt.toMillis(),
    CREATED_AT.toMillis(),
  );
});

test('CS-T37: Registered profile downgrade is denied', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    setDoc(profileRef(db, ALICE_UID), {
      displayName: 'Alice',
      createdAt: CREATED_AT,
      updatedAt: serverTimestamp(),
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(profileRef(db, ALICE_UID)),
  );

  assert.equal(snapshot.data().sentryId, ALICE_ID);
});

test('CS-T38: Another user cannot update a private profile', async () => {
  await seedLegacyProfile(ALICE_UID, 'Alice');
  await seedIdentity(BOB_UID, BOB_ID, 'Bob');

  const bobDb = authenticatedDb(BOB_UID);

  await assertFails(
    updateDoc(profileRef(bobDb, ALICE_UID), {
      displayName: 'Alice Updated',
      updatedAt: serverTimestamp(),
    }),
  );

  const aliceDb = authenticatedDb(ALICE_UID);

  const snapshot = await assertSucceeds(
    getDoc(profileRef(aliceDb, ALICE_UID)),
  );

  assert.equal(snapshot.data().displayName, 'Alice');
});

test('CS-T39: Profile deletion is denied', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    deleteDoc(profileRef(db, ALICE_UID)),
  );

  const snapshot = await assertSucceeds(
    getDoc(profileRef(db, ALICE_UID)),
  );

  assert.equal(snapshot.exists(), true);
});

test('CS-T40: Profile collection enumeration is denied', async () => {
  await seedAliceAndBob();

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    getDocs(collection(db, 'users')),
  );
});

test('CS-T41: Valid unregistered SENTRY ID lookup is allowed', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);

  const snapshot = await assertSucceeds(
    getDoc(directoryRef(db, CHARLIE_ID)),
  );

  assert.equal(snapshot.exists(), false);
});

test('CS-T42: Invalid SENTRY ID lookup is denied', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    getDoc(directoryRef(db, 'INVALID-ID')),
  );
});

test('CS-T43: Directory-only name modification is denied', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    updateDoc(directoryRef(db, ALICE_ID), {
      displayName: 'Alice Updated',
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(directoryRef(db, ALICE_ID)),
  );

  assert.equal(snapshot.data().displayName, 'Alice');
});

test('CS-T44: Directory creation timestamp cannot be modified', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    updateDoc(directoryRef(db, ALICE_ID), {
      createdAt: serverTimestamp(),
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(directoryRef(db, ALICE_ID)),
  );

  assert.equal(
    snapshot.data().createdAt.toMillis(),
    CREATED_AT.toMillis(),
  );
});

test('CS-T45: Another user cannot modify a directory entry', async () => {
  await seedAliceAndBob();

  const bobDb = authenticatedDb(BOB_UID);

  await assertFails(
    updateDoc(directoryRef(bobDb, ALICE_ID), {
      displayName: 'Alice',
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(directoryRef(bobDb, ALICE_ID)),
  );

  assert.equal(snapshot.data().uid, ALICE_UID);
  assert.equal(snapshot.data().displayName, 'Alice');
});

test('CS-T46: Unexpected directory fields are denied', async () => {
  await seedIdentity(ALICE_UID, ALICE_ID, 'Alice');

  const db = authenticatedDb(ALICE_UID);

  await assertFails(
    updateDoc(directoryRef(db, ALICE_ID), {
      unexpectedField: 'not-allowed',
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(directoryRef(db, ALICE_ID)),
  );

  assert.deepEqual(
    Object.keys(snapshot.data()).sort(),
    ['createdAt', 'displayName', 'uid'].sort(),
  );
});

test('CS-T47: Unauthenticated contact creation is denied', async () => {
  await seedAliceAndBob();

  const aliceDb = authenticatedDb(ALICE_UID);

  const beforeSnapshot = await assertSucceeds(
    getDoc(contactRef(aliceDb, ALICE_UID, BOB_UID)),
  );

  assert.equal(beforeSnapshot.exists(), false);

  const db = unauthenticatedDb();

  await assertFails(
    setDoc(
      contactRef(db, ALICE_UID, BOB_UID),
      contactData(BOB_ID),
    ),
  );

  const afterSnapshot = await assertSucceeds(
    getDoc(contactRef(aliceDb, ALICE_UID, BOB_UID)),
  );

  assert.equal(afterSnapshot.exists(), false);
});

test('CS-T48: Another user cannot read an individual private contact', async () => {
  await seedAliceAndBob();
  await seedContact(ALICE_UID, BOB_UID, BOB_ID);

  const aliceDb = authenticatedDb(ALICE_UID);

  const ownerSnapshot = await assertSucceeds(
    getDoc(contactRef(aliceDb, ALICE_UID, BOB_UID)),
  );

  assert.equal(ownerSnapshot.exists(), true);

  const bobDb = authenticatedDb(BOB_UID);

  await assertFails(
    getDoc(contactRef(bobDb, ALICE_UID, BOB_UID)),
  );
});

test('CS-T49: Contact creation with an inconsistent identity is denied', async () => {
  await seedAliceAndBob();

  // Simulate inconsistent backend data using
  // privileged test-fixture initialisation.
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();

    await updateDoc(directoryRef(db, BOB_ID), {
      displayName: 'Inconsistent Bob',
    });
  });

  const db = authenticatedDb(ALICE_UID);

  const beforeSnapshot = await assertSucceeds(
    getDoc(contactRef(db, ALICE_UID, BOB_UID)),
  );

  assert.equal(beforeSnapshot.exists(), false);

  await assertFails(
    setDoc(
      contactRef(db, ALICE_UID, BOB_UID),
      contactData(BOB_ID),
    ),
  );

  const afterSnapshot = await assertSucceeds(
    getDoc(contactRef(db, ALICE_UID, BOB_UID)),
  );

  assert.equal(afterSnapshot.exists(), false);
});

test('CS-T50: Removed contact can be added again', async () => {
  await seedAliceAndBob();

  const db = authenticatedDb(ALICE_UID);
  const reference = contactRef(db, ALICE_UID, BOB_UID);

  await assertSucceeds(
    setDoc(reference, contactData(BOB_ID)),
  );

  const initialSnapshot = await assertSucceeds(
    getDoc(reference),
  );

  assert.equal(initialSnapshot.exists(), true);

  await assertSucceeds(
    deleteDoc(reference),
  );

  const removedSnapshot = await assertSucceeds(
    getDoc(reference),
  );

  assert.equal(removedSnapshot.exists(), false);

  await assertSucceeds(
    setDoc(reference, contactData(BOB_ID)),
  );

  const restoredSnapshot = await assertSucceeds(
    getDoc(reference),
  );

  assert.equal(restoredSnapshot.exists(), true);
  assert.equal(restoredSnapshot.data().sentryId, BOB_ID);
});
