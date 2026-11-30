"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {
  META, validateShelf, earnedBadges, setAchievementShelf,
} = require("../achievement_shelf_transaction");

test("catálogo del expositor contiene 70 insignias y no otorga economía", () => {
  assert.equal(Object.keys(META).length, 70);
  assert.deepEqual(validateShelf({badgeIds: ["experiencia_10000",
    "constancia_365", "metas_36"]}), ["experiencia_10000",
    "constancia_365", "metas_36"]);
  const earned = earnedBadges({xp: 10000, level: 30, longestStreak: 365},
    Array.from({length: 36}, () => ({latestStatus: "completed"})), true);
  for (const id of ["experiencia_10000", "constancia_365", "metas_36",
    "ascenso_30", "habitos_30"]) {
    assert.equal(earned.has(id), true);
  }
});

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

test("guarda la selección en privado y publica solo IDs acreditados", async () => {
  const profile = {
    shopInventory: ["achievement_display"],
    shopEquipped: {perfil_expositor: "achievement_display"},
    level: 3, xp: 400, currentStreak: 4,
  };
  const updates = [];
  const sets = [];
  function collection(name, prefix = "") {
    return {
      doc(id) {
        const path = prefix ? prefix + "/" + name + "/" + id :
          name + "/" + id;
        return {
          id, path,
          collection(child) {return collection(child, path);},
        };
      },
    };
  }
  const db = {
    collection,
    async runTransaction(fn) {
      return fn({
        async get(ref) {
          if (ref.path === "users/tester") {
            return {exists: true, data: () => profile};
          }
          if (!ref.path) return {docs: []};
          if (ref.path === "users/tester/achievements/primer_paso") {
            return {exists: false};
          }
          return {docs: [], exists: false};
        },
        update(ref, data) {updates.push([ref.path, data]);},
        set(ref, data) {sets.push([ref.path, data]);},
      });
    },
  };
  const saved = await setAchievementShelf({
    db, uid: "tester", data: {badgeIds: ["nivel_3"]},
  });
  assert.deepEqual(saved.badgeIds, ["nivel_3"]);
  assert.equal(updates[0][0], "users/tester");
  assert.deepEqual(updates[0][1].profileShelfAchievements, ["nivel_3"]);
  assert.equal(sets[0][0],
    "public_profiles/tester/achievement_shelf/current");
  assert.deepEqual(sets[0][1].badgeIds, ["nivel_3"]);
});
