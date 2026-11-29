"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {
  validateShelf, earnedBadges, setAchievementShelf,
} = require("../achievement_shelf_transaction");

test("valida tres logros distintos, rechaza IDs ajenos y falsificaciones", () => {
  assert.deepEqual(validateShelf({badgeIds: ["explorador", "nivel_3"]}),
    ["explorador", "nivel_3"]);
  for (const badgeIds of [
    ["explorador", "explorador"],
    ["otra_insignia"], ["primer_paso", "racha_7", "nivel_5", "nivel_3"],
  ]) {
    assert.throws(() => validateShelf({badgeIds}),
      {code: "invalid-argument"});
  }
  assert.throws(() => validateShelf({badgeIds: [], coins: 100}),
    {code: "invalid-argument"});
});

test("deriva insignias de progreso del servidor, no del cliente", () => {
  const unlocked = earnedBadges(
    {level: 3, xp: 400, currentStreak: 4},
    [{latestStatus: "completed", latestProgress: 1},
      {latestStatus: "inProgress", latestProgress: 3},
      {latestStatus: "cancelled", latestProgress: 1}],
    false,
  );
  for (const id of [
    "explorador", "primera_meta", "racha_3", "nivel_3",
  ]) assert.equal(unlocked.has(id), true);
  // La primera insignia exige el documento persistido; no basta un
  // progreso de intento para afirmar que se concedió oficialmente.
  assert.equal(unlocked.has("primer_paso"), false);
  assert.equal(earnedBadges({level: 1}, [], true).has("primer_paso"), true);
  assert.equal(unlocked.has("nivel_5"), false);
  assert.equal(unlocked.has("racha_7"), false);
});

test("rechaza editar expositor sin tenerlo comprado y equipado", async () => {
  const profile = {shopInventory: [], shopEquipped: {},
    level: 3, xp: 400};
  const db = {
    collection(name) {
      return {doc(id) {
        return {id, collection() {return {doc() {return {};}};}};
      }};
    },
    async runTransaction(fn) {
      const tx = {
        async get(ref) {
          if (ref?.id === "tester") {
            return {exists: true, data: () => profile};
          }
          return {exists: false, docs: [], data: () => ({})};
        },
        update() {throw Error("No debería modificar");},
      };
      return fn(tx);
    },
  };
  await assert.rejects(setAchievementShelf({
    db, uid: "tester", data: {badgeIds: ["nivel_3"]},
  }), {code: "failed-precondition"});
});
