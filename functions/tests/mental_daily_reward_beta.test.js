"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {claimMentalDailyReward} = require("../mental_daily_reward_beta");
const {
  sudokuForDay, wordSearchForDay, validPuzzleProof, dateForBeta,
} = require("../mental_daily_puzzle_policy");

const day = "2026-12-01";
const now = Date.parse("2026-12-01T12:00:00.000Z");
const env = {
  GCLOUD_PROJECT: "cloud-firestore-d8c61",
  HH_BETA_HABITS_ENABLED: "true",
  HH_BETA_RULES_VERIFIED: "true",
};
const sudoku = sudokuForDay(day);
const sopa = wordSearchForDay(day);
assert.deepEqual(sudoku.givens.slice(0, 18),
  [0, 1, 0, 0, 0, 6, 5, 0, 0, 0, 4, 0, 9, 2, 0, 3, 0, 0]);
assert.deepEqual(sudoku.solution.slice(0, 18),
  [3, 1, 9, 4, 7, 6, 5, 2, 8, 6, 4, 5, 9, 2, 8, 3, 1, 7]);
assert.deepEqual(sopa.words, [
  "LOGICA", "IMAGINAR", "LECTURA", "RESPIRAR",
  "ATENCION", "CREATIVIDAD", "PACIENCIA",
]);
assert.deepEqual(
  [sopa.paths.CREATIVIDAD[0], sopa.paths.CREATIVIDAD.at(-1)],
  [131, 11]);

function stub() {
  const store = new Map([[
    "users/alice", {habitCoins: 30, xp: 20},
  ]]);
  const ref = (path) => ({
    path,
    collection(name) {return ref(path + "/" + name);},
    doc(id) {return ref(path + "/" + id);},
  });
  const db = {
    collection(name) {return ref(name);},
    async runTransaction(fn) {
      const changes = [];
      const tx = {
        async get(r) {
          const value = store.get(r.path);
          return {exists: value !== undefined, data: () => value};
        },
        update(r, data) {changes.push(() =>
          store.set(r.path, {...store.get(r.path), ...data}));},
        create(r, data) {changes.push(() => {
          if (store.has(r.path)) throw Error("Duplicate record");
          store.set(r.path, data);
        });},
      };
      const result = await fn(tx);
      changes.forEach((commit) => commit());
      return result;
    },
  };
  const request = (data, uid = "alice", claim = true) => ({
    app: {appId: "android-received-app-check"},
    auth: {uid, token: {hhBetaTester: claim}},
    data,
  });
  return {store, db, request};
}

test("puzzles del mismo día son reproducibles y requieren prueba completa", () => {
  assert.equal(dateForBeta(now), day);
  assert.equal(sudoku.solution.length, 81);
  assert.ok(validPuzzleProof("sudoku", day, sudoku.solution));
  assert.equal(validPuzzleProof("sudoku", day, sudoku.givens), false);
  const proof = Object.fromEntries(Object.entries(sopa.paths)
    .map(([word, cells]) => [word, cells]));
  assert.equal(Object.keys(proof).length, 7);
  assert.ok(validPuzzleProof("sopa", day, proof));
  const forged = {...proof, [sopa.words[0]]: [0, 1]};
  assert.equal(validPuzzleProof("sopa", day, forged), false);
});

test("Sudoku: 100 monedas exactamente una vez por día y UID", async () => {
  const {store, db, request} = stub();
  const data = {game: "sudoku", dayKey: day, proof: sudoku.solution};
  const first = await claimMentalDailyReward({
    request: request(data), db, env, now,
  });
  assert.equal(first.coinsAwarded, 100);
  assert.equal(first.totalCoins, 130);
  const second = await claimMentalDailyReward({
    request: request(data), db, env, now,
  });
  assert.equal(second.coinsAwarded, 0);
  assert.equal(second.alreadyClaimed, true);
  assert.equal(store.get("users/alice").habitCoins, 130);
  assert.equal(store.get("users/alice").xp, 20);
  assert.ok(store.has("users/alice/mental_daily_rewards/2026-12-01_sudoku"));
});

test("Dos juegos autorizados entregan 200 monedas en total", async () => {
  const {store, db, request} = stub();
  const wordProof = Object.fromEntries(Object.entries(sopa.paths));
  const a = await claimMentalDailyReward({
    request: request({game: "sudoku", dayKey: day, proof: sudoku.solution}),
    db, env, now,
  });
  const b = await claimMentalDailyReward({
    request: request({game: "sopa", dayKey: day, proof: wordProof}),
    db, env, now,
  });
  assert.equal(a.coinsAwarded + b.coinsAwarded, 200);
  assert.equal(store.get("users/alice").habitCoins, 230);
});

test("No se premian UID ajeno, App Check ausente ni beta cerrada", async () => {
  const {store, db, request} = stub();
  const data = {game: "sudoku", dayKey: day, proof: sudoku.solution};
  await assert.rejects(claimMentalDailyReward({
    request: request(data, "bob", false), db, env, now,
  }), {code: "permission-denied"});
  await assert.rejects(claimMentalDailyReward({
    request: {...request(data), app: null}, db, env, now,
  }), {code: "permission-denied"});
  await assert.rejects(claimMentalDailyReward({
    request: request(data), db,
    env: {...env, HH_BETA_HABITS_ENABLED: "false"}, now,
  }), {code: "failed-precondition"});
  assert.equal(store.get("users/alice").habitCoins, 30);
});

test("Fecha manipulada y solución inválida se rechazan sin monedas", async () => {
  const {store, db, request} = stub();
  for (const data of [
    {game: "sudoku", dayKey: "2026-11-30", proof: sudoku.solution},
    {game: "sudoku", dayKey: day, proof: Array(81).fill(1)},
    {game: "sopa", dayKey: day, proof: {}},
    {game: "sopa", dayKey: day, proof: {SUDOKU: []}},
  ]) {
    await assert.rejects(claimMentalDailyReward({
      request: request(data), db, env, now,
    }), {code: "failed-precondition"});
  }
  assert.equal(store.get("users/alice").habitCoins, 30);
});
