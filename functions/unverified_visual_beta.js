"use strict";

const {FieldValue} = require("firebase-admin/firestore");
const {SERVER_CATALOG} = require("./official_habit_catalog");
const {periodKeyForZone, validateTimeZone} =
  require("./habit_calendar_policy");
const {RegistrationPolicyError} = require("./habit_registration_policy");

const ID = /^[A-Za-z0-9_-]{8,128}$/;

/**
 * Registro PROVISIONAL de una coincidencia visual declarada por el teléfono.
 * No guarda imagen, no acredita XP, monedas, rachas ni progreso oficial.
 * Las etiquetas de modelos locales son datos NO CONFIABLES y nunca se
 * utilizan como prueba de cumplimiento de un hábito.
 */
async function registerUnverifiedVisual({db, uid, data, now = new Date()}) {
  if (!data || typeof data !== "object" || Array.isArray(data) ||
      Object.keys(data).sort().join(",") !== "attemptId,habitId") {
    throw new RegistrationPolicyError(
      "invalid-argument", "Solicitud de registro visual inválida.");
  }
  const {habitId, attemptId} = data;
  if (!ID.test(habitId) && !/^(alim|hidr|ener|bien)_00[1-9]$/.test(habitId)) {
    throw new RegistrationPolicyError("invalid-argument", "Hábito inválido.");
  }
  if (typeof attemptId !== "string" || !ID.test(attemptId)) {
    throw new RegistrationPolicyError("invalid-argument", "Intento inválido.");
  }
  const catalog = SERVER_CATALOG[habitId];
  if (!catalog || catalog.difficulty !== "Difícil") {
    throw new RegistrationPolicyError(
      "failed-precondition", "Este flujo solo admite hábitos difíciles.");
  }
  const attemptRef = db.collection("users").doc(uid)
    .collection("user_habits").doc(habitId)
    .collection("attempts").doc(attemptId);
  const snap = await attemptRef.get();
  if (!snap.exists || snap.data()?.status !== "inProgress") {
    throw new RegistrationPolicyError(
      "failed-precondition", "El hábito ya no está activo.");
  }
  const attempt = snap.data();
  const zone = attempt.calendarTimeZone ?? "UTC";
  try {
    validateTimeZone(zone);
  } catch (_) {
    throw new RegistrationPolicyError(
      "failed-precondition", "Zona horaria del intento inválida.");
  }
  const key = periodKeyForZone(now, catalog.frequencyType, zone);
  const countRef = attemptRef.collection("registration_periods").doc(key);
  const recordRef = attemptRef.collection("unverified_visual_records").doc(key);
  return db.runTransaction(async (tx) => {
    const [current, count, existing] = await Promise.all([
      tx.get(attemptRef), tx.get(countRef), tx.get(recordRef),
    ]);
    if (!current.exists || current.data()?.status !== "inProgress") {
      throw new RegistrationPolicyError(
        "failed-precondition", "El hábito dejó de estar activo.");
    }
    if (existing.exists) {
      return {provisional: true, alreadyRecorded: true,
        xpAwarded: 0, coinsAwarded: 0, progressAwarded: 0,
        period: key};
    }
    if ((count.data()?.count ?? 0) >= catalog.registrationsPerPeriod) {
      throw new RegistrationPolicyError(
        "failed-precondition",
        "Ya alcanzaste el límite de registros oficiales de este periodo.");
    }
    tx.create(recordRef, {
      habitId, attemptId, period: key,
      status: "unverified", method: "local_visual_self_report",
      imageUploaded: false, imageVerified: false,
      xpAwarded: 0, coinsAwarded: 0, progressAwarded: 0,
      createdAt: FieldValue.serverTimestamp(),
    });
    return {provisional: true, alreadyRecorded: false,
      xpAwarded: 0, coinsAwarded: 0, progressAwarded: 0,
      period: key};
  });
}

module.exports = {registerUnverifiedVisual};
