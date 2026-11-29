"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {createHash} = require("node:crypto");
const {betaInvitationAction, MAX_TESTERS} =
  require("../beta_invitation_enrollment");
const {requireBetaHabitAccess} = require("../official_beta_access");

const secret = "1234567890abcdef1234567890abcdef";
const hash = createHash("sha256").update(secret).digest("hex");
const env = {
  GCLOUD_PROJECT: "cloud-firestore-d8c61",
  HH_BETA_HABITS_ENABLED: "true",
  HH_BETA_RULES_VERIFIED: "true",
  HH_BETA_ENROLLMENT_ENABLED: "true",
  HH_BETA_INVITE_HASH: hash,
  HH_BETA_TEST_UIDS: "original",
};

function stub() {
  const store = new Map();
  const claims = new Map();
  const ref = (path) => ({
    path,
    collection(name) {return ref(path + "/" + name);},
    doc(id) {return ref(path + "/" + id);},
    async get() {return snap(path);},
  });
  function snap(path) {
    const value = store.get(path);
    return {exists: value !== undefined, data: () => value};
  }
  const db = {
    collection(name) {return ref(name);},
    async runTransaction(fn) {
      const writes = [];
      const tx = {
        get: async (r) => snap(r.path),
        set: (r, data, opts = {}) => writes.push(() => {
          const old = store.get(r.path) || {};
          store.set(r.path, opts.merge ? {...old, ...data} : data);
        }),
        create: (r, data) => writes.push(() => {
          if (store.has(r.path)) throw Error("Already exists");
          store.set(r.path, data);
        }),
        delete: (r) => writes.push(() => store.delete(r.path)),
      };
      const result = await fn(tx);
      writes.forEach((write) => write());
      return result;
    },
  };
  const auth = {
    async getUser(uid) {return {customClaims: claims.get(uid) || {existing: true}};},
    async setCustomUserClaims(uid, data) {claims.set(uid, data);},
  };
  const request = (uid, code = secret) => ({
    auth: {uid, token: {email_verified: true}},
    app: {appId: "test-app"},
    data: code == null ? {} : {code},
  });
  return {db, auth, store, claims, request};
}

test("sin flags, sin App Check y sin email verificado no hay inscripción", async () => {
  const s = stub();
  for (const [request, config, error] of [
    [s.request("a"), {...env, HH_BETA_ENROLLMENT_ENABLED: "false"}, "failed-precondition"],
    [{...s.request("a"), app: null}, env, "permission-denied"],
    [{...s.request("a"), auth: null}, env, "unauthenticated"],
    [{...s.request("a"), auth: {uid: "a", token: {email_verified: false}}}, env, "failed-precondition"],
    [s.request("a"), {...env, GCLOUD_PROJECT: "demo-healthy-habit"}, "failed-precondition"],
  ]) {
    await assert.rejects(betaInvitationAction({
      request, db: s.db, auth: s.auth, env: config,
    }), {code: error});
  }
  assert.equal(s.store.size, 0);
});

test("inscripción idempotente y claims conservan los existentes", async () => {
  const s = stub();
  const r = s.request("alice");
  assert.equal((await betaInvitationAction({
    request: r, db: s.db, auth: s.auth, env,
  })).authorized, true);
  assert.deepEqual(s.claims.get("alice"), {existing: true, hhBetaTester: true});
  assert.equal(s.store.get("system/beta_invitation").count, 1);
  await betaInvitationAction({request: r, db: s.db, auth: s.auth, env});
  assert.equal(s.store.get("system/beta_invitation").count, 1);
  assert.equal(requireBetaHabitAccess({
    ...r, auth: {uid: "alice", token: {hhBetaTester: true}},
  }, env), "alice");
  assert.throws(() => requireBetaHabitAccess(s.request("intruso"), env),
    {code: "permission-denied"});
});

test("el participante 21 no obtiene plaza ni claims", async () => {
  const s = stub();
  for (let i = 0; i < MAX_TESTERS; i++) {
    await betaInvitationAction({
      request: s.request("user_" + i), db: s.db, auth: s.auth, env,
    });
  }
  assert.equal(s.store.get("system/beta_invitation").count, 20);
  await assert.rejects(betaInvitationAction({
    request: s.request("extra"), db: s.db, auth: s.auth, env,
  }), {code: "resource-exhausted"});
  assert.equal(s.claims.has("extra"), false);
});

test("cinco códigos incorrectos bloquean durante una hora", async () => {
  const s = stub();
  for (let i = 0; i < 5; i++) {
    await assert.rejects(betaInvitationAction({
      request: s.request("alice", "00000000000000000000000000000000"),
      db: s.db, auth: s.auth, env, now: 100000 + i,
    }), {code: "permission-denied"});
  }
  await assert.rejects(betaInvitationAction({
    request: s.request("alice"), db: s.db, auth: s.auth, env, now: 100100,
  }), {code: "resource-exhausted"});
  assert.equal(s.store.get("system/beta_invitation")?.count, undefined);
  const enrolled = await betaInvitationAction({
    request: s.request("alice"), db: s.db, auth: s.auth,
    env, now: 100000 + 60 * 60 * 1000,
  });
  assert.equal(enrolled.authorized, true);
});

test("consulta de estado no concede cupo y no revela códigos", async () => {
  const s = stub();
  const result = await betaInvitationAction({
    request: s.request("alice", null), db: s.db, auth: s.auth, env,
  });
  assert.deepEqual(result, {authorized: false, enrolled: false});
  assert.equal(s.store.size, 0);
  await assert.rejects(betaInvitationAction({
    request: {...s.request("alice"), data: {code: secret, uid: "original"}},
    db: s.db, auth: s.auth, env,
  }), {code: "invalid-argument"});
});
