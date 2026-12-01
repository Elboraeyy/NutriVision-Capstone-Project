// Firestore Security Rules tests for per-user data under users/{uid}
// (preferences, savedRecipes, favoriteFoods, mealLogs, mealPlans, waterDays),
// run against the local Firestore emulator only (project "demo-nutrivision";
// demo- projects never reach a real Firebase project). No npm packages: the
// emulator's REST API is called with Node's built-in fetch and test runner.
// Specification: docs/user-data-architecture.md (sections 3 and 8).
//
// Run (Java 21+ required by the emulator):
//   firebase emulators:exec --only firestore --project demo-nutrivision \
//     "node --test test/firestore_rules/user_data_rules.test.mjs"
// With several rules files, add --test-concurrency=1: every file clears the
// emulator before each test, so files must not run in parallel.
//
// Writes mirror the planned data sources: set(..., SetOptions(merge: true))
// or mergeFields == a REST commit with an updateMask; serverTimestamp() ==
// setToServerValue REQUEST_TIME; FieldValue.increment == an increment
// transform; set() without merge == a commit without an updateMask.

import { test, beforeEach } from 'node:test';
import assert from 'node:assert/strict';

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
const tokenFor = (user) => (user ? idToken(user.uid, user.email) : undefined);

// --- Firestore values ----------------------------------------------------
/** A double even for whole numbers (Dart doubles such as 170.0). */
const dbl = (value) => ({ __double: value });

function v(value) {
  if (value === null) return { nullValue: null };
  if (value && typeof value === 'object' && '__double' in value) {
    return { doubleValue: value.__double };
  }
  if (value && typeof value === 'object' && '__timestamp' in value) {
    return { timestampValue: value.__timestamp };
  }
  if (typeof value === 'string') return { stringValue: value };
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'number') {
    return Number.isInteger(value)
      ? { integerValue: String(value) }
      : { doubleValue: value };
  }
  if (Array.isArray(value)) return { arrayValue: { values: value.map(v) } };
  return { mapValue: { fields: fieldsOf(value) } };
}

const ts = (iso) => ({ __timestamp: iso });

function fieldsOf(object) {
  return Object.fromEntries(Object.entries(object).map(([k, x]) => [k, v(x)]));
}

// --- REST helpers --------------------------------------------------------
async function call(method, url, { user, token, body } = {}) {
  const headers = { 'Content-Type': 'application/json' };
  const bearer = token ?? tokenFor(user);
  if (bearer) headers.Authorization = `Bearer ${bearer}`;
  const response = await fetch(url, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await response.text();
  return { status: response.status, body: text ? JSON.parse(text) : null };
}

const docPath = (uid, ...segments) => ['users', uid, ...segments].join('/');

/**
 * Writes [path] like the app.
 * [mask]: 'merge' (fields listed, like merge: true), an explicit list (like
 * mergeFields), or null (a full set without merge).
 * [serverTime]: fields set to the request time.
 * [increments]: field -> integer added with FieldValue.increment.
 */
function write(user, path, {
  fields = {},
  mask = 'merge',
  serverTime = [],
  increments = {},
} = {}) {
  const update = { name: `${ROOT}/${path}`, fields: fieldsOf(fields) };
  const transforms = [
    ...serverTime.map((fieldPath) => ({
      fieldPath,
      setToServerValue: 'REQUEST_TIME',
    })),
    ...Object.entries(increments).map(([fieldPath, amount]) => ({
      fieldPath,
      increment: v(amount),
    })),
  ];
  const writeOp = { update, updateTransforms: transforms };
  if (mask === 'merge') {
    writeOp.updateMask = { fieldPaths: Object.keys(fields) };
  } else if (Array.isArray(mask)) {
    writeOp.updateMask = { fieldPaths: mask };
  }
  return call('POST', `http://${HOST}/v1/${ROOT}:commit`, {
    user,
    body: { writes: [writeOp] },
  });
}

const getDoc = (user, path) => call('GET', `${BASE}/${path}`, { user });
const deleteDoc = (user, path) => call('DELETE', `${BASE}/${path}`, { user });
const adminGet = (path) => call('GET', `${BASE}/${path}`, { token: 'owner' });

/** Lists a subcollection with a query, like the app's snapshots(). */
function query(user, uid, collectionId, orderBy) {
  return call('POST', `${BASE}/users/${uid}:runQuery`, {
    user,
    body: {
      structuredQuery: {
        from: [{ collectionId }],
        ...(orderBy
          ? { orderBy: [{ field: { fieldPath: orderBy }, direction: 'DESCENDING' }] }
          : {}),
      },
    },
  });
}

// runQuery reports rule failures in the response, not only as an HTTP status.
function queryDenied(response) {
  if (response.status === 403) return true;
  return Array.isArray(response.body)
    && response.body.some((entry) => entry.error?.code === 403
      || entry.error?.status === 'PERMISSION_DENIED');
}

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

// --- Payloads the data layer will write ----------------------------------

/** OnboardingProfile.toJson() (nulls included, sets as lists). */
function onboarding(overrides = {}) {
  return {
    goal: 'lose_weight',
    age: 29,
    heightCm: dbl(170),
    weightKg: dbl(68.5),
    gender: 'female',
    activityLevel: 'moderate',
    dietaryPreferences: ['vegetarian'],
    favoriteFoods: ['Chicken', 'Rice'],
    excludedIngredients: [],
    allergies: ['Peanuts'],
    noAllergies: false,
    customTargets: {
      calories: 1900,
      proteinGrams: 110,
      carbsGrams: 210,
      fatGrams: 60,
      waterMl: 2500,
      isPersonalizedFromMetrics: false,
      isCustomOverride: true,
    },
    isCompleted: true,
    ...overrides,
  };
}

/** ProfileSettings.toJson() without pushPermissionStatus. */
function settings(overrides = {}) {
  return {
    mealReminders: true,
    waterReminders: true,
    weeklyInsights: true,
    reminderHour: 9,
    reminderMinute: 0,
    shareAnonymousAnalytics: false,
    allowAiContext: true,
    mealScheduleLabel: null,
    waterScheduleLabel: null,
    reminderSound: null,
    quietHoursLabel: null,
    ...overrides,
  };
}

const PREFS = (uid) => docPath(uid, 'preferences', 'current');

/** The onboarding feature's write: mergeFields onboarding + metadata. */
function writeOnboarding(user, uid, section, extra = {}) {
  return write(user, PREFS(uid), {
    fields: { schemaVersion: 1, onboarding: section, ...extra },
    mask: ['schemaVersion', 'onboarding', ...Object.keys(extra)],
    serverTime: ['updatedAt'],
  });
}

function writeSettings(user, uid, section) {
  return write(user, PREFS(uid), {
    fields: { schemaVersion: 1, settings: section },
    mask: ['schemaVersion', 'settings'],
    serverTime: ['updatedAt'],
  });
}

function saveRecipe(user, uid, recipeId, { fields, serverTime } = {}) {
  return write(user, docPath(uid, 'savedRecipes', recipeId), {
    fields: fields ?? { recipeId },
    mask: null,
    serverTime: serverTime ?? ['savedAt'],
  });
}

function addFavorite(user, uid, foodId, { fields, serverTime } = {}) {
  return write(user, docPath(uid, 'favoriteFoods', foodId), {
    fields: fields ?? { foodId },
    mask: null,
    serverTime: serverTime ?? ['createdAt'],
  });
}

/** LoggedMeal fields as stored (loggedAt as a timestamp). */
function mealLog(id, overrides = {}) {
  return {
    id,
    name: 'Chicken & quinoa bowl',
    category: 'Lunch',
    timeLabel: 'Today · 12:30 PM',
    servingLabel: '4 items · Logged at 12:30 PM',
    imageUrl: '',
    nutrition: { calories: 520, protein: '40 g', carbs: '42 g', fat: '14 g' },
    foods: [
      {
        name: 'Grilled chicken',
        amount: '100',
        unit: 'g',
        warning: false,
        caloriesPer100g: 165,
        proteinPer100g: 31,
        carbsPer100g: 0,
        fatPer100g: dbl(3.6),
        gramsPerServing: dbl(100),
        gramsPerPiece: dbl(100),
        allergens: [],
      },
    ],
    isEaten: true,
    loggedAt: ts('2026-12-01T12:30:00Z'),
    recipeId: 'b6d1c1c4-0f0a-4a53-9c2b-2f3b6a1e9d10',
    plannedMealId: null,
    ...overrides,
  };
}

/** A new meal: full set with createdAt and updatedAt from the server. */
function createMeal(user, uid, id, overrides = {}) {
  return write(user, docPath(uid, 'mealLogs', id), {
    fields: mealLog(id, overrides),
    mask: null,
    serverTime: ['createdAt', 'updatedAt'],
  });
}

/** An edit: merge without createdAt, so the stored one is kept. */
function updateMeal(user, uid, id, overrides = {}, serverTime = ['updatedAt']) {
  return write(user, docPath(uid, 'mealLogs', id), {
    fields: mealLog(id, overrides),
    mask: 'merge',
    serverTime,
  });
}

function plannedMeal(n) {
  return {
    id: `breakfast-${n}~ai1`,
    type: 'Breakfast',
    time: '08:00',
    title: 'Greek yogurt parfait',
    calories: 320,
    protein: '20 g',
    carbs: '35 g',
    fat: '9 g',
    imageUrl: 'https://example.invalid/parfait.png',
    allergens: 'Milk',
    tileColorHex: 4294309365,
    recipeId: null,
    isLogged: false,
  };
}

function mealPlan(date, overrides = {}) {
  return {
    date,
    meals: [plannedMeal(1), plannedMeal(2)],
    nutrition: {
      calories: 1850,
      targetCalories: 1900,
      proteinGrams: 105,
      targetProteinGrams: 110,
      carbsGrams: 200,
      targetCarbsGrams: 210,
      fatGrams: 58,
      targetFatGrams: 60,
      note: null,
    },
    statusNote: 'On track',
    ...overrides,
  };
}

function savePlan(user, uid, date, overrides = {}, serverTime = ['updatedAt']) {
  return write(user, docPath(uid, 'mealPlans', date), {
    fields: mealPlan(date, overrides),
    mask: null,
    serverTime,
  });
}

/** Adding water: merge date + goal, increment consumedMl, server updatedAt. */
function addWater(user, uid, date, amount, { goalMl = 2500, fields } = {}) {
  return write(user, docPath(uid, 'waterDays', date), {
    fields: fields ?? { date, goalMl },
    mask: 'merge',
    serverTime: ['updatedAt'],
    increments: { consumedMl: amount },
  });
}

// --- Preferences ---------------------------------------------------------

test('P1 the owner writes onboarding and settings sections independently', async () => {
  expectAllowed(
    await writeOnboarding(alice, alice.uid, onboarding()),
    'create with onboarding only',
  );
  expectAllowed(
    await writeSettings(alice, alice.uid, settings({ reminderHour: 7 })),
    'add settings section',
  );
  // Each section replaces only itself.
  expectAllowed(
    await writeOnboarding(alice, alice.uid, onboarding({ goal: 'gain_muscle' })),
    'replace onboarding section',
  );
  const stored = (await adminGet(PREFS(alice.uid))).body.fields;
  assert.equal(stored.onboarding.mapValue.fields.goal.stringValue, 'gain_muscle');
  assert.equal(stored.settings.mapValue.fields.reminderHour.integerValue, '7');

  const read = await getDoc(alice, PREFS(alice.uid));
  expectAllowed(read, 'owner reads preferences');
});

test('P2 a profile without metrics or targets (all optional fields null) is accepted', async () => {
  expectAllowed(
    await writeOnboarding(alice, alice.uid, onboarding({
      goal: null,
      age: null,
      heightCm: null,
      weightKg: null,
      gender: null,
      activityLevel: null,
      dietaryPreferences: [],
      favoriteFoods: [],
      allergies: [],
      noAllergies: true,
      customTargets: null,
      isCompleted: false,
    })),
    'draft profile',
  );
});

test('P3 pushPermissionStatus and unknown fields are rejected', async () => {
  expectDenied(
    await writeSettings(alice, alice.uid, settings({ pushPermissionStatus: 'granted' })),
    'device-only field in settings',
  );
  expectDenied(
    await writeOnboarding(alice, alice.uid, onboarding({ password: 'x' })),
    'unknown onboarding field',
  );
  expectDenied(
    await writeOnboarding(alice, alice.uid, onboarding(), { extra: 'x' }),
    'unknown top-level field',
  );
});

test('P4 invalid preference values are rejected', async () => {
  const cases = {
    'age as a string': onboarding({ age: '29' }),
    'age over 150': onboarding({ age: 200 }),
    'height as a string': onboarding({ heightCm: '170' }),
    'weight of 0': onboarding({ weightKg: 0 }),
    'more than 50 allergies': onboarding({
      allergies: Array.from({ length: 51 }, (_, i) => `a${i}`),
    }),
    'missing isCompleted': (() => {
      const o = onboarding();
      delete o.isCompleted;
      return o;
    })(),
    'goal over 100 characters': onboarding({ goal: 'g'.repeat(101) }),
    'targets without waterMl': onboarding({
      customTargets: { calories: 1900, proteinGrams: 110, carbsGrams: 210, fatGrams: 60 },
    }),
    'negative calories': onboarding({
      customTargets: { ...onboarding().customTargets, calories: -1 },
    }),
  };
  for (const [label, section] of Object.entries(cases)) {
    expectDenied(await writeOnboarding(alice, alice.uid, section), label);
  }
  expectDenied(
    await writeSettings(alice, alice.uid, settings({ reminderHour: 24 })),
    'reminderHour 24',
  );
  expectDenied(
    await writeSettings(alice, alice.uid, settings({ mealReminders: 'yes' })),
    'mealReminders as a string',
  );
});

test('P5 wrong document id, schema version, or client time is rejected', async () => {
  expectDenied(
    await write(alice, docPath(alice.uid, 'preferences', 'other'), {
      fields: { schemaVersion: 1, onboarding: onboarding() },
      serverTime: ['updatedAt'],
    }),
    'document id other than current',
  );
  expectDenied(
    await write(alice, PREFS(alice.uid), {
      fields: { schemaVersion: 2, onboarding: onboarding() },
      serverTime: ['updatedAt'],
    }),
    'schemaVersion 2',
  );
  expectDenied(
    await write(alice, PREFS(alice.uid), {
      fields: {
        schemaVersion: 1,
        onboarding: onboarding(),
        updatedAt: ts('2020-01-01T00:00:00Z'),
      },
    }),
    'client-set updatedAt',
  );
});

test('P6 other users and signed-out clients cannot access preferences', async () => {
  expectAllowed(await writeOnboarding(alice, alice.uid, onboarding()), 'setup');
  expectDenied(await getDoc(bob, PREFS(alice.uid)), 'bob reads alice');
  expectDenied(await getDoc(null, PREFS(alice.uid)), 'anonymous read');
  expectDenied(
    await writeOnboarding(bob, alice.uid, onboarding({ goal: 'hacked' })),
    'bob writes alice',
  );
  expectDenied(
    await writeOnboarding(null, alice.uid, onboarding()),
    'anonymous write',
  );
  expectDenied(await deleteDoc(bob, PREFS(alice.uid)), 'bob deletes alice');
  expectAllowed(await deleteDoc(alice, PREFS(alice.uid)), 'owner deletes');
});

// --- Saved recipes and favorite foods ------------------------------------

test('S1 the owner saves, lists, and unsaves a recipe', async () => {
  const id = 'b6d1c1c4-0f0a-4a53-9c2b-2f3b6a1e9d10';
  expectAllowed(await saveRecipe(alice, alice.uid, id), 'save');
  expectAllowed(await getDoc(alice, docPath(alice.uid, 'savedRecipes', id)), 'get');
  const listed = await query(alice, alice.uid, 'savedRecipes', 'savedAt');
  assert.equal(queryDenied(listed), false, JSON.stringify(listed.body));
  assert.equal(listed.body.filter((entry) => entry.document).length, 1);
  expectAllowed(await deleteDoc(alice, docPath(alice.uid, 'savedRecipes', id)), 'unsave');
});

test('S2 saved recipe writes must match the schema', async () => {
  const id = 'recipe-1';
  expectDenied(
    await saveRecipe(alice, alice.uid, id, { fields: { recipeId: 'recipe-2' } }),
    'recipeId differs from the document id',
  );
  expectDenied(
    await saveRecipe(alice, alice.uid, id, {
      fields: { recipeId: id, savedAt: ts('2020-01-01T00:00:00Z') },
      serverTime: [],
    }),
    'client-set savedAt',
  );
  expectDenied(
    await saveRecipe(alice, alice.uid, id, { fields: { recipeId: id, title: 'Copy' } }),
    'catalog data copied into the save',
  );
  expectDenied(await saveRecipe(alice, alice.uid, 'bad id!'), 'invalid id');
  expectAllowed(await saveRecipe(alice, alice.uid, id), 'setup');
  expectDenied(await saveRecipe(alice, alice.uid, id), 'update (saves are never edited)');
});

test('S3 other users cannot read, list, write, or delete saved recipes', async () => {
  expectAllowed(await saveRecipe(alice, alice.uid, 'recipe-1'), 'setup');
  expectDenied(await getDoc(bob, docPath(alice.uid, 'savedRecipes', 'recipe-1')), 'bob gets');
  assert.ok(queryDenied(await query(bob, alice.uid, 'savedRecipes')), 'bob lists');
  assert.ok(queryDenied(await query(null, alice.uid, 'savedRecipes')), 'anonymous lists');
  expectDenied(await saveRecipe(bob, alice.uid, 'recipe-2'), 'bob saves for alice');
  expectDenied(
    await deleteDoc(bob, docPath(alice.uid, 'savedRecipes', 'recipe-1')),
    'bob deletes',
  );
});

test('F1 favorite foods follow the same owner-only, create-or-delete rules', async () => {
  const id = 'grilled-chicken';
  expectAllowed(await addFavorite(alice, alice.uid, id), 'add');
  expectDenied(await addFavorite(alice, alice.uid, id), 'update');
  expectDenied(
    await addFavorite(alice, alice.uid, 'rice', { fields: { foodId: 'other' } }),
    'foodId differs from the document id',
  );
  expectDenied(
    await addFavorite(alice, alice.uid, 'rice', {
      fields: { foodId: 'rice', createdAt: ts('2020-01-01T00:00:00Z') },
      serverTime: [],
    }),
    'client-set createdAt',
  );
  expectDenied(await getDoc(bob, docPath(alice.uid, 'favoriteFoods', id)), 'bob gets');
  expectDenied(await addFavorite(bob, alice.uid, 'rice'), 'bob adds for alice');
  expectDenied(await deleteDoc(bob, docPath(alice.uid, 'favoriteFoods', id)), 'bob deletes');
  expectAllowed(await deleteDoc(alice, docPath(alice.uid, 'favoriteFoods', id)), 'remove');
});

// --- Meal logs -----------------------------------------------------------

test('M1 the owner creates and edits a meal; createdAt never changes', async () => {
  const id = 'meal-1764592200000000';
  expectAllowed(await createMeal(alice, alice.uid, id), 'create');
  const created = (await adminGet(docPath(alice.uid, 'mealLogs', id))).body.fields;
  await new Promise((resolve) => setTimeout(resolve, 20));

  expectAllowed(
    await updateMeal(alice, alice.uid, id, { name: 'Edited bowl', isEaten: false }),
    'edit with merge',
  );
  const edited = (await adminGet(docPath(alice.uid, 'mealLogs', id))).body.fields;
  assert.equal(edited.name.stringValue, 'Edited bowl');
  assert.equal(edited.createdAt.timestampValue, created.createdAt.timestampValue);

  expectDenied(
    await updateMeal(alice, alice.uid, id, {}, ['updatedAt', 'createdAt']),
    'overwrite createdAt',
  );
});

test('M2 meal writes must match the schema', async () => {
  const id = 'meal-1';
  expectDenied(
    await write(alice, docPath(alice.uid, 'mealLogs', id), {
      fields: mealLog(id),
      mask: null,
      serverTime: ['updatedAt'],
    }),
    'create without createdAt',
  );
  expectDenied(
    await updateMeal(alice, alice.uid, id),
    'merge on a missing meal (deleted elsewhere) without createdAt',
  );
  const invalid = {
    'id differs from the document id': { id: 'meal-2' },
    'nutrition without fat': {
      nutrition: { calories: 520, protein: '40 g', carbs: '42 g' },
    },
    'calories as a string': {
      nutrition: { calories: '520', protein: '40 g', carbs: '42 g', fat: '14 g' },
    },
    'more than 50 foods': { foods: Array.from({ length: 51 }, () => ({ name: 'x' })) },
    'loggedAt as a string': { loggedAt: '2026-12-01T12:30:00Z' },
    'name over 200 characters': { name: 'n'.repeat(201) },
    'unknown field': { notes: 'x' },
  };
  for (const [label, overrides] of Object.entries(invalid)) {
    expectDenied(
      await write(alice, docPath(alice.uid, 'mealLogs', id), {
        fields: { ...mealLog(id), ...overrides },
        mask: null,
        serverTime: ['createdAt', 'updatedAt'],
      }),
      label,
    );
  }
  expectDenied(await createMeal(alice, alice.uid, 'bad id!'), 'invalid id');
  expectDenied(await createMeal(alice, alice.uid, 'm'.repeat(129)), 'id over 128');
});

test('M3 meals are listed in order by their owner only', async () => {
  expectAllowed(
    await createMeal(alice, alice.uid, 'meal-1', { loggedAt: ts('2026-12-01T08:00:00Z') }),
    'setup 1',
  );
  expectAllowed(
    await createMeal(alice, alice.uid, 'meal-2', { loggedAt: ts('2026-12-01T19:00:00Z') }),
    'setup 2',
  );
  const listed = await query(alice, alice.uid, 'mealLogs', 'loggedAt');
  assert.equal(queryDenied(listed), false, JSON.stringify(listed.body));
  const ids = listed.body
    .filter((entry) => entry.document)
    .map((entry) => entry.document.fields.id.stringValue);
  assert.deepEqual(ids, ['meal-2', 'meal-1']);

  assert.ok(queryDenied(await query(bob, alice.uid, 'mealLogs')), 'bob lists');
  expectDenied(await getDoc(bob, docPath(alice.uid, 'mealLogs', 'meal-1')), 'bob gets');
  expectDenied(await createMeal(bob, alice.uid, 'meal-3'), 'bob creates for alice');
  expectDenied(await updateMeal(bob, alice.uid, 'meal-1'), 'bob edits');
  expectDenied(await deleteDoc(bob, docPath(alice.uid, 'mealLogs', 'meal-1')), 'bob deletes');
  expectAllowed(await deleteDoc(alice, docPath(alice.uid, 'mealLogs', 'meal-1')), 'owner deletes');
});

// --- Meal plans ----------------------------------------------------------

test('MP1 the owner saves and replaces a day plan', async () => {
  expectAllowed(await savePlan(alice, alice.uid, '2026-12-01'), 'create');
  expectAllowed(
    await savePlan(alice, alice.uid, '2026-12-01', { statusNote: 'Approved' }),
    'replace',
  );
  const listed = await query(alice, alice.uid, 'mealPlans');
  assert.equal(queryDenied(listed), false, JSON.stringify(listed.body));
  expectAllowed(await deleteDoc(alice, docPath(alice.uid, 'mealPlans', '2026-12-01')), 'delete');
});

test('MP2 plan writes must match the schema', async () => {
  expectDenied(await savePlan(alice, alice.uid, '2026-12-1'), 'non-padded date id');
  expectDenied(await savePlan(alice, alice.uid, 'today'), 'non-date id');
  expectDenied(
    await savePlan(alice, alice.uid, '2026-12-01', { date: '2026-12-02' }),
    'date differs from the document id',
  );
  expectDenied(
    await savePlan(alice, alice.uid, '2026-12-01', { isToday: true }),
    'derived isToday stored',
  );
  expectDenied(
    await savePlan(alice, alice.uid, '2026-12-01', {
      meals: Array.from({ length: 13 }, (_, i) => plannedMeal(i)),
    }),
    'more than 12 meals',
  );
  expectDenied(
    await savePlan(
      alice,
      alice.uid,
      '2026-12-01',
      { updatedAt: ts('2020-01-01T00:00:00Z') },
      [],
    ),
    'client-set updatedAt',
  );
  expectDenied(await savePlan(bob, alice.uid, '2026-12-01'), 'bob writes alice');
  expectAllowed(await savePlan(alice, alice.uid, '2026-12-01'), 'setup');
  expectDenied(await getDoc(bob, docPath(alice.uid, 'mealPlans', '2026-12-01')), 'bob reads');
});

// --- Water days ----------------------------------------------------------

test('W1 increments from several devices add up', async () => {
  const path = docPath(alice.uid, 'waterDays', '2026-12-01');
  expectAllowed(await addWater(alice, alice.uid, '2026-12-01', 250), 'first add');
  expectAllowed(await addWater(alice, alice.uid, '2026-12-01', 500), 'second add');
  const stored = (await adminGet(path)).body.fields;
  assert.equal(stored.consumedMl.integerValue, '750');
  assert.equal(stored.goalMl.integerValue, '2500');
  // Reset with a plain merge write.
  expectAllowed(
    await write(alice, path, {
      fields: { date: '2026-12-01', consumedMl: 0, goalMl: 2500 },
      serverTime: ['updatedAt'],
    }),
    'reset',
  );
});

test('W2 water writes must match the schema and stay with the owner', async () => {
  expectDenied(
    await addWater(alice, alice.uid, '2026-12-01', 250, { goalMl: 0 }),
    'goal of 0',
  );
  expectDenied(
    await addWater(alice, alice.uid, '2026-12-01', 50001),
    'more than 50 L',
  );
  expectDenied(
    await addWater(alice, alice.uid, '2026-12-01', -100),
    'negative total',
  );
  expectDenied(
    await addWater(alice, alice.uid, '2026-12-01', 250, {
      fields: { date: '2026-12-02', goalMl: 2500 },
    }),
    'date differs from the document id',
  );
  expectDenied(
    await addWater(alice, alice.uid, '2026-12-01', 250, {
      fields: { date: '2026-12-01', goalMl: 2500, note: 'x' },
    }),
    'unknown field',
  );
  expectDenied(await addWater(bob, alice.uid, '2026-12-01', 250), 'bob adds for alice');
  expectAllowed(await addWater(alice, alice.uid, '2026-12-01', 250), 'setup');
  expectDenied(
    await getDoc(bob, docPath(alice.uid, 'waterDays', '2026-12-01')),
    'bob reads',
  );
  expectDenied(
    await deleteDoc(bob, docPath(alice.uid, 'waterDays', '2026-12-01')),
    'bob deletes',
  );
});

// --- Cross-cutting -------------------------------------------------------

test('X1 collection group queries across users are denied', async () => {
  expectAllowed(await createMeal(alice, alice.uid, 'meal-1'), 'setup');
  for (const collectionId of [
    'mealLogs', 'savedRecipes', 'favoriteFoods', 'mealPlans', 'waterDays',
    'preferences',
  ]) {
    const response = await call('POST', `${BASE}:runQuery`, {
      user: alice,
      body: { structuredQuery: { from: [{ collectionId, allDescendants: true }] } },
    });
    assert.ok(queryDenied(response), `collection group ${collectionId}`);
  }
});

test('X2 subcollection rules do not depend on the profile document', async () => {
  // No users/{uid} document exists: per-user data still works, so deletion
  // order and retries never lock the owner out.
  assert.equal((await adminGet(docPath(alice.uid))).status, 404);
  expectAllowed(await saveRecipe(alice, alice.uid, 'recipe-1'), 'save');
  expectAllowed(await addWater(alice, alice.uid, '2026-12-01', 250), 'water');
  expectAllowed(
    await deleteDoc(alice, docPath(alice.uid, 'savedRecipes', 'recipe-1')),
    'delete',
  );
});

test('X3 other paths under users/{uid} stay closed', async () => {
  expectDenied(
    await write(alice, docPath(alice.uid, 'aiMessages', 'm1'), {
      fields: { text: 'hello' },
    }),
    'AI chat is never stored in Firestore',
  );
  expectDenied(
    await write(alice, docPath(alice.uid, 'mealLogs', 'meal-1', 'notes', 'n1'), {
      fields: { text: 'x' },
    }),
    'nested subcollection',
  );
});
