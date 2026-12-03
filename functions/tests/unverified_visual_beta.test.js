"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const {SERVER_CATALOG} = require("../official_habit_catalog");
const {registerUnverifiedVisual} = require("../unverified_visual_beta");
const {periodKeyForZone} = require("../habit_calendar_policy");

class Ref {
  constructor(db, path) { this.db = db; this.path = path; }
  collection(name) { return new Ref(this.db, this.path + "/" + name); }
  doc(id) { return new Ref(this.db, this.path + "/" + id); }
  async get() { return {exists: this.db.docs.has(this.path),
    data: () => this.db.docs.get(this.path)}; }
}
class FakeDb {
  constructor(docs) { this.docs = new Map(Object.entries(docs)); }
  collection(name) { return new Ref(this, name); }
  async runTransaction(callback) {
    const writes = [];
    const tx = {
      get: (ref) => ref.get(),
      create: (ref, data) => writes.push([ref.path, data]),
    };
    const result = await callback(tx);
    for (const [path, value] of writes) {
      if (this.docs.has(path)) throw Error("Documento duplicado");
      this.docs.set(path, value);
    }
    return result;
  }
}

const habitId = Object.keys(SERVER_CATALOG).find(
  id => SERVER_CATALOG[id].difficulty === "Difícil");
const attemptId = "attempt_test_12345678";
const now = new Date("2026-12-02T14:00:00Z");
function setup({status = "inProgress", count = 0} = {}) {
  const base = "users/usuario/user_habits/" + habitId +
    "/attempts/" + attemptId;
  const period = periodKeyForZone(now,
    SERVER_CATALOG[habitId].frequencyType, "UTC");
  return new FakeDb({
    [base]: {status, calendarTimeZone: "UTC"},
    [base + "/registration_periods/" + period]: {count},
  });
}
const data = {habitId, attemptId};

test("beta visual guarda declaración provisional sin alterar progreso ni premios", async () => {
  const db = setup();
  const first = await registerUnverifiedVisual({
    db, uid: "usuario", data, now});
  const second = await registerUnverifiedVisual({
    db, uid: "usuario", data, now});
  assert.equal(first.provisional, true);
  assert.equal(first.alreadyRecorded, false);
  assert.equal(second.alreadyRecorded, true);
  assert.equal(first.xpAwarded, 0);
  assert.equal(first.coinsAwarded, 0);
  assert.equal(first.progressAwarded, 0);
  assert.equal(db.docs.size, 3);
  const entry = [...db.docs.values()].find(x =>
    x && x.method === "local_visual_self_report");
  assert.equal(entry.imageUploaded, false);
  assert.equal(entry.imageVerified, false);
  assert.equal(entry.status, "unverified");
});

test("rechaza registros con cuota oficial cubierta, hábitos fáciles y cargas alteradas", async () => {
  assert.ok(habitId);
  const catalog = SERVER_CATALOG[habitId];
  const db = setup({count: catalog.registrationsPerPeriod});
  await assert.rejects(registerUnverifiedVisual({
    db, uid: "usuario", data, now}), {code: "failed-precondition"});
  await assert.rejects(registerUnverifiedVisual({
    db: setup(), uid: "usuario",
    data: {habitId: "alim_001", attemptId}, now,
  }), {code: "failed-precondition"});
  await assert.rejects(registerUnverifiedVisual({
    db: setup(), uid: "usuario",
    data: {...data, coinsAwarded: 500}, now,
  }), {code: "invalid-argument"});
});
