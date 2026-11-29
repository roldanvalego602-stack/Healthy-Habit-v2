"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {validateLegacyCancellation, cancelLegacyHabit} =
  require("../legacy_habit_cancellation");

function fixture() {
  const uid = "tester";
  const habitId = "historico_2024";
  const attemptId = "attempt-1";
  const operationId = "operation-1";
  const map = new Map([
    ["users/tester", {habitCoins: 120, xp: 47, level: 2}],
    ["users/tester/user_habits/historico_2024", {
      title: "Antiguo", latestStatus: "inProgress",
      lastAttemptId: attemptId,
    }],
    ["users/tester/user_habits/historico_2024/attempts/attempt-1", {
      status: "inProgress", progress: 2, target: 8,
    }],
  ]);
  const ref = (path) => ({
    path,
    collection(name) {return ref(path + "/" + name);},
    doc(id) {return ref(path + "/" + id);},
  });
  const db = {
    collection(name) {return ref(name);},
    async runTransaction(fn) {
      const writes = [];
      const tx = {
        get: async (r) => ({exists: map.has(r.path),
          data: () => map.get(r.path)}),
        update: (r, value) => writes.push(() => map.set(r.path, {
          ...map.get(r.path), ...value,
        })),
        create: (r, value) => writes.push(() => {
          if (map.has(r.path)) throw Error("Ya existe");
          map.set(r.path, value);
        }),
      };
      const result = await fn(tx);
      writes.forEach((write) => write());
      return result;
    },
  };
  return {db, uid, data: {habitId, attemptId, operationId}, map};
}

test("no permite cancelar IDs oficiales ni modificar otros campos", () => {
  assert.throws(() => validateLegacyCancellation({
    habitId: "alim_001", attemptId: "abc", operationId: "def",
  }), {code: "failed-precondition"});
  assert.throws(() => validateLegacyCancellation({
    habitId: "legacy", attemptId: "abc", operationId: "def", coins: 50,
  }), {code: "invalid-argument"});
  assert.throws(() => validateLegacyCancellation({
    habitId: "../users/victim", attemptId: "abc", operationId: "def",
  }), {code: "invalid-argument"});
});

test("retira hábito histórico sin alterar XP, monedas ni historial", async () => {
  const f = fixture();
  const before = {...f.map.get("users/tester")};
  const result = await cancelLegacyHabit(f);
  assert.equal(result.cancelled, true);
  const profile = f.map.get("users/tester");
  assert.deepEqual(profile, before);
  const attempt = f.map.get(
    "users/tester/user_habits/historico_2024/attempts/attempt-1");
  assert.equal(attempt.status, "cancelled");
  assert.equal(attempt.progress, 2);
  assert.equal(attempt.target, 8);
  const second = await cancelLegacyHabit(f);
  assert.equal(second.alreadyProcessed, true);
});

test("no cancela intentos completados ni modifica recompensas", async () => {
  const f = fixture();
  f.map.get(
    "users/tester/user_habits/historico_2024/attempts/attempt-1"
  ).status = "completed";
  await assert.rejects(cancelLegacyHabit(f),
    {code: "failed-precondition"});
  assert.equal(f.map.get("users/tester").habitCoins, 120);
});

test("con ambos punteros actuales se sincroniza el resumen del hábito", async () => {
  const f = fixture();
  const parent = f.map.get("users/tester/user_habits/historico_2024");
  parent.latestAttemptId = f.data.attemptId;
  parent.lastStatus = "inProgress";
  await cancelLegacyHabit(f);
  const updated = f.map.get("users/tester/user_habits/historico_2024");
  assert.equal(updated.lastStatus, "cancelled");
  assert.equal(updated.latestStatus, "cancelled");
  assert.equal(f.map.get("users/tester").habitCoins, 120);
});

test("sin punteros no sobrescribe un resumen histórico ajeno", async () => {
  const f = fixture();
  const parent = f.map.get("users/tester/user_habits/historico_2024");
  delete parent.lastAttemptId;
  parent.latestStatus = "completed";
  parent.lastStatus = "completed";
  await cancelLegacyHabit(f);
  assert.equal(parent.latestStatus, "completed");
  assert.equal(parent.lastStatus, "completed");
  assert.equal(f.map.get(
    "users/tester/user_habits/historico_2024/attempts/attempt-1"
  ).status, "cancelled");
});

test("el intento histórico no puede cancelar el intento más reciente", async () => {
  const f = fixture();
  const parent = f.map.get("users/tester/user_habits/historico_2024");
  parent.latestAttemptId = "attempt-newer";
  await assert.rejects(cancelLegacyHabit(f), {code: "failed-precondition"});
  assert.equal(f.map.get(
    "users/tester/user_habits/historico_2024/attempts/attempt-1"
  ).status, "inProgress");
});
