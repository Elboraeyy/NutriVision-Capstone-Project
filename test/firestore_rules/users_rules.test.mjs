// Firestore Security Rules tests for users/{uid}, run against the local
// Firestore emulator only (project "demo-nutrivision"; demo- projects never
// reach a real Firebase project). No npm packages: the emulator's REST API
// is called with Node's built-in fetch and test runner.
//
// Run (Java 21+ required by the emulator):
//   firebase emulators:exec --only firestore --project demo-nutrivision \
//     "node --test test/firestore_rules/users_rules.test.mjs"
//
// Writes mirror the app (FirestoreUserProfileRemoteDataSource):
//   set(payload, SetOptions(merge: true)) with FieldValue.serverTimestamp()
// == REST commit with an updateMask (merge, upsert) and
//    updateTransforms setToServerValue: REQUEST_TIME (server timestamp).

import { test, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { execSync } from 'node:child_process';

const PROJECT = 'demo-nutrivision';
const HOST = process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080';
const ROOT = `projects/${PROJECT}/databases/(default)/documents`;
const BASE = `http://${HOST}/v1/${ROOT}`;

if (!PROJECT.startsWith('demo-')) throw new Error('Emulator-only project expected.');

// --- Auth: unsigned ID tokens, accepted only by the emulator -------------
const b64url = (value) =>
  Buffer.from(JSON.stringify(value)).toString('base64url');

function idToken(uid, email) {
  const now = Math.floor(Date.now() / 1000);
  const payload = {
    iss: `https://securetoken.google.com/${PROJECT}`,
    aud: PROJECT,
    auth_time: now,
    user_id: uid,
    sub: uid,
    iat: now,
    exp: now + 3600,
    email,
    email_verified: true,
    firebase: { identities: { email: [email] }, sign_in_provider: 'password' },
  };
  return `${b64url({ alg: 'none', typ: 'JWT' })}.${b64url(payload)}.`;
}

const alice = { uid: 'alice-uid', email: 'alice@example.com' };
const bob = { uid: 'bob-uid', email: 'bob@example.com' };
const tokenFor = (user) => idToken(user.uid, user.email);

// --- REST helpers --------------------------------------------------------
async function call(method, url, { token, body } = {}) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const response = await fetch(url, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await response.text();
  return { status: response.status, body: text ? JSON.parse(text) : null };
}

const str = (value) => ({ stringValue: value });
const ts = (iso) => ({ timestampValue: iso });
const emptyMap = { mapValue: { fields: {} } };

/**
 * Merge write like the app's set(..., merge: true).
 * [fields]: field name -> Firestore value. [serverTime]: fields set to the
 * request time. [remove]: fields listed in the mask without a value
 * (deleted by the write).
 */
function mergeWrite(user, docUid, { fields = {}, serverTime = [], remove = [] }) {
  return call('POST', `http://${HOST}/v1/${ROOT}:commit`, {
    token: user ? tokenFor(user) : undefined,
    body: {
      writes: [
        {
          update: { name: `${ROOT}/users/${docUid}`, fields },
          updateMask: { fieldPaths: [...Object.keys(fields), ...remove] },
          updateTransforms: serverTime.map((fieldPath) => ({
            fieldPath,
            setToServerValue: 'REQUEST_TIME',
          })),
        },
      ],
    },
  });
}

/** The payload the app writes for a new account (toWritePayload). */
function newProfile(user, { fullName = 'Alice', terms = true, extra = {} } = {}) {
  return mergeWrite(user, user.uid, {
    fields: {
      uid: str(user.uid),
      email: str(user.email),
      ...(fullName === null ? {} : { fullName: str(fullName) }),
      preferences: emptyMap,
      ...extra,
    },
    serverTime: ['createdAt', 'updatedAt', ...(terms ? ['termsAcceptedAt'] : [])],
  });
}

/** The payload the app writes on a later sign-in (existing document). */
function refresh(user, { extra = {}, serverTime = [], remove = [] } = {}) {
  return mergeWrite(user, user.uid, {
    fields: { uid: str(user.uid), email: str(user.email), ...extra },
    serverTime: ['updatedAt', ...serverTime],
    remove,
  });
}

const getDoc = (user, docUid) =>
  call('GET', `${BASE}/users/${docUid}`, { token: user ? tokenFor(user) : undefined });

// Admin read that bypasses rules (emulator "owner" token).
const adminGet = (docUid) =>
  call('GET', `${BASE}/users/${docUid}`, { token: 'owner' });

const ALLOWED = 200;
const DENIED = 403;
const expectAllowed = (response, label) =>
  assert.equal(response.status, ALLOWED, `${label}: ${JSON.stringify(response.body)}`);
const expectDenied = (response, label) =>
  assert.equal(response.status, DENIED, `${label}: expected PERMISSION_DENIED, got ${response.status}`);

beforeEach(async () => {
  const cleared = await call(
    'DELETE',
    `http://${HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`,
  );
  assert.equal(cleared.status, 200, 'emulator data reset');
});

// --- The 14 cases --------------------------------------------------------

test('01 authenticated user creates their own users/{uid}', async () => {
  expectAllowed(await newProfile(alice), 'create own');
  const stored = (await adminGet(alice.uid)).body.fields;
  assert.ok(stored.createdAt.timestampValue);
  assert.equal(stored.createdAt.timestampValue, stored.updatedAt.timestampValue);
});

test('02 the same user reads their own document', async () => {
  expectAllowed(await newProfile(alice), 'setup');
  const response = await getDoc(alice, alice.uid);
  expectAllowed(response, 'get own');
  assert.equal(response.body.fields.email.stringValue, alice.email);
});

test('03 the same user updates allowed fields', async () => {
  expectAllowed(await newProfile(alice, { terms: false }), 'setup');
  const before = (await adminGet(alice.uid)).body.fields;

  // A later sign-in: updatedAt refresh plus filling missing values.
  expectAllowed(
    await refresh(alice, {
      extra: {
        photoUrl: str('https://example.invalid/alice.png'),
        preferences: { mapValue: { fields: { units: str('metric') } } },
      },
    }),
    'update allowed fields',
  );
  const after = (await adminGet(alice.uid)).body.fields;
  assert.equal(after.createdAt.timestampValue, before.createdAt.timestampValue);
  assert.equal(after.photoUrl.stringValue, 'https://example.invalid/alice.png');
});

test('04 user A cannot read or write user B', async () => {
  expectAllowed(await newProfile(bob, { fullName: 'Bob' }), 'setup bob');
  expectDenied(await getDoc(alice, bob.uid), 'alice reads bob');
  expectDenied(
    await mergeWrite(alice, bob.uid, {
      fields: { uid: str(bob.uid), email: str(bob.email), fullName: str('Hacked') },
      serverTime: ['updatedAt'],
    }),
    'alice updates bob',
  );
  expectDenied(
    await mergeWrite(alice, 'carol-uid', {
      fields: { uid: str('carol-uid'), email: str(alice.email), preferences: emptyMap },
      serverTime: ['createdAt', 'updatedAt'],
    }),
    'alice creates a document for someone else',
  );
  assert.equal((await adminGet(bob.uid)).body.fields.fullName.stringValue, 'Bob');
});

test('05 unauthenticated users cannot access user documents', async () => {
  expectAllowed(await newProfile(alice), 'setup');
  expectDenied(await getDoc(null, alice.uid), 'anonymous read');
  expectDenied(
    await mergeWrite(null, alice.uid, {
      fields: { uid: str(alice.uid), email: str(alice.email) },
      serverTime: ['updatedAt'],
    }),
    'anonymous write',
  );
});

test('06 listing users is denied', async () => {
  expectAllowed(await newProfile(alice), 'setup');
  expectDenied(
    await call('GET', `${BASE}/users`, { token: tokenFor(alice) }),
    'list users',
  );
  expectDenied(
    await call('POST', `${BASE}:runQuery`, {
      token: tokenFor(alice),
      body: { structuredQuery: { from: [{ collectionId: 'users' }] } },
    }),
    'query users',
  );
  expectDenied(
    await call('POST', `${BASE}:runQuery`, {
      token: tokenFor(alice),
      body: {
        structuredQuery: { from: [{ collectionId: 'users', allDescendants: true }] },
      },
    }),
    'collection group query',
  );
});

test('07 only the owner can delete their user document', async () => {
  expectAllowed(await newProfile(alice), 'setup');
  expectDenied(
    await call('DELETE', `${BASE}/users/${alice.uid}`, { token: tokenFor(bob) }),
    'bob deletes alice',
  );
  expectDenied(
    await call('DELETE', `${BASE}/users/${alice.uid}`),
    'anonymous delete',
  );
  assert.equal((await adminGet(alice.uid)).status, 200, 'still exists');
  // Account deletion (Phase 7) deletes the document last.
  expectAllowed(
    await call('DELETE', `${BASE}/users/${alice.uid}`, { token: tokenFor(alice) }),
    'owner deletes',
  );
  assert.equal((await adminGet(alice.uid)).status, 404, 'deleted');
});

test('08 a mismatched email is denied', async () => {
  expectDenied(
    await mergeWrite(alice, alice.uid, {
      fields: {
        uid: str(alice.uid),
        email: str('someone-else@example.com'),
        preferences: emptyMap,
      },
      serverTime: ['createdAt', 'updatedAt'],
    }),
    'create with another email',
  );
  expectAllowed(await newProfile(alice), 'setup');
  expectDenied(
    await mergeWrite(alice, alice.uid, {
      fields: { uid: str(alice.uid), email: str('someone-else@example.com') },
      serverTime: ['updatedAt'],
    }),
    'update to another email',
  );
});

test('09 a forged or old termsAcceptedAt is denied', async () => {
  const forged = { termsAcceptedAt: ts('2020-01-01T00:00:00Z') };
  const future = { termsAcceptedAt: ts('2099-01-01T00:00:00Z') };
  expectDenied(
    await newProfile(alice, { terms: false, extra: forged }),
    'create with an old termsAcceptedAt',
  );
  expectDenied(
    await newProfile(alice, { terms: false, extra: future }),
    'create with a future termsAcceptedAt',
  );
  expectAllowed(await newProfile(alice, { terms: false }), 'setup without terms');
  expectDenied(await refresh(alice, { extra: forged }), 'add an old termsAcceptedAt');
});

test('10 a server-time termsAcceptedAt is accepted when first added', async () => {
  // On create (Sign Up / Google with the terms accepted).
  expectAllowed(await newProfile(alice, { terms: true }), 'create with server time');
  // On update (an existing document without it).
  expectAllowed(await newProfile(bob, { terms: false, fullName: 'Bob' }), 'setup bob');
  expectAllowed(
    await refresh(bob, { serverTime: ['termsAcceptedAt'] }),
    'add server-time termsAcceptedAt later',
  );
  assert.ok((await adminGet(bob.uid)).body.fields.termsAcceptedAt.timestampValue);
});

test('11 an existing termsAcceptedAt cannot be changed or removed', async () => {
  expectAllowed(await newProfile(alice, { terms: true }), 'setup');
  const original = (await adminGet(alice.uid)).body.fields.termsAcceptedAt;
  await new Promise((resolve) => setTimeout(resolve, 20));

  expectDenied(
    await refresh(alice, { serverTime: ['termsAcceptedAt'] }),
    'overwrite with a new server time',
  );
  expectDenied(
    await refresh(alice, { extra: { termsAcceptedAt: ts('2020-01-01T00:00:00Z') } }),
    'overwrite with an old time',
  );
  expectDenied(await refresh(alice, { remove: ['termsAcceptedAt'] }), 'remove it');
  // createdAt is protected the same way.
  expectDenied(await refresh(alice, { serverTime: ['createdAt'] }), 'overwrite createdAt');

  assert.deepEqual(
    (await adminGet(alice.uid)).body.fields.termsAcceptedAt,
    original,
  );
});

test('12 Arabic fullName values up to 100 characters are accepted', async () => {
  const arabic100 = 'م'.repeat(100);
  const arabicWithSpaces = ('مريم ' .repeat(20)).trim(); // 99 characters
  assert.equal(arabic100.length, 100);
  expectAllowed(await newProfile(alice, { fullName: arabic100 }), 'arabic 100');
  expectAllowed(
    await refresh(alice, { extra: { fullName: str(arabicWithSpaces) } }),
    'arabic with spaces',
  );
  assert.equal(
    (await adminGet(alice.uid)).body.fields.fullName.stringValue,
    arabicWithSpaces,
  );
});

test('13 fullName values over 100 characters are rejected', async () => {
  expectDenied(await newProfile(alice, { fullName: 'a'.repeat(101) }), 'latin 101');
  expectDenied(await newProfile(alice, { fullName: 'م'.repeat(101) }), 'arabic 101');
  expectAllowed(await newProfile(alice, { fullName: 'a'.repeat(100) }), 'latin 100');
  expectDenied(
    await refresh(alice, { extra: { fullName: str('a'.repeat(150)) } }),
    'update to 150',
  );
});

test('14 Google names after fitFullName() are accepted; raw long ones are not', async () => {
  const output = execSync('dart run tool/fit_full_name_fixtures.dart', {
    encoding: 'utf8',
  });
  const fixtures = JSON.parse(output.trim().split(/\r?\n/).pop());
  for (const [name, { input, fitted }] of Object.entries(fixtures)) {
    const user = { uid: `google-${name}`, email: `${name}@gmail.com` };
    expectDenied(
      await newProfile(user, { fullName: input }),
      `${name}: raw Google name (${input.length} units)`,
    );
    expectAllowed(
      await newProfile(user, { fullName: fitted }),
      `${name}: fitFullName() result (${fitted.length} units)`,
    );
  }
});
