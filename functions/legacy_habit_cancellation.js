"use strict";

const {FieldValue} = require("firebase-admin/firestore");
const {RegistrationPolicyError} = require("./habit_registration_policy");
const {SERVER_CATALOG} = require("./official_habit_catalog");

const ID = /^[A-Za-z0-9_-]{1,128}$/;

// Solo retiro de intentos históricos ajenos al catálogo oficial.
// No elimina registros, no edita moneda/XP y no admite IDs de otro usuario.
function validateLegacyCancellation(data) {
  if (!data || typeof data !== "object" || Array.isArray(data) ||
      Object.keys(data).sort().join(",") !==
        "attemptId,habitId,operationId") {
    throw new RegistrationPolicyError("invalid-argument", "Solicitud inválida.");
  }
  const {habitId, attemptId, operationId} = data;
  if (![habitId, attemptId, operationId].every(
    (value) => typeof value === "string" && ID.test(value))) {
    throw new RegistrationPolicyError(
      "invalid-argument", "Identificadores inválidos.");
  }
  if (Object.hasOwn(SERVER_CATALOG, habitId)) {
    throw new RegistrationPolicyError(
      "failed-precondition", "Usa la cancelación oficial para este hábito.");
  }
  return {habitId, attemptId, operationId};
}

async function cancelLegacyHabit({db, uid, data}) {
  if (typeof uid !== "string" || !ID.test(uid)) {
    throw new RegistrationPolicyError("unauthenticated", "Sesión inválida.");
  }
  const ids = validateLegacyCancellation(data);
  const userRef = db.collection("users").doc(uid);
  const habitRef = userRef.collection("user_habits").doc(ids.habitId);
  const attemptRef = habitRef.collection("attempts").doc(ids.attemptId);
  const receiptRef = userRef.collection("legacy_cancellation_operations")
    .doc(ids.operationId);
  return db.runTransaction(async (tx) => {
    const [user, habit, attempt, receipt] = await Promise.all([
      tx.get(userRef), tx.get(habitRef),
      tx.get(attemptRef), tx.get(receiptRef),
    ]);
    if (receipt.exists) {
      const saved = receipt.data();
      if (saved?.habitId !== ids.habitId ||
          saved?.attemptId !== ids.attemptId) {
        throw new RegistrationPolicyError(
          "already-exists", "La operación pertenece a otro intento.");
      }
      return {cancelled: true, alreadyProcessed: true};
    }
    if (!user.exists || !habit.exists || !attempt.exists) {
      throw new RegistrationPolicyError("not-found", "Intento inexistente.");
    }
    const entry = habit.data();
    const state = attempt.data();
    if (state?.status === "cancelled") {
      return {cancelled: true, alreadyProcessed: true};
    }
    if (state?.status !== "inProgress") {
      throw new RegistrationPolicyError(
        "failed-precondition", "El intento ya no está activo.");
    }
    if ((entry?.latestAttemptId && entry.latestAttemptId !== ids.attemptId) ||
        (entry?.lastAttemptId && entry.lastAttemptId !== ids.attemptId)) {
      throw new RegistrationPolicyError(
        "failed-precondition", "El intento no es el actual.");
    }
    // Se conserva toda la historia y el saldo. Los documentos antiguos
    // no certifican progreso ni generan recompensas.
    tx.update(attemptRef, {
      status: "cancelled", cancelledAt: FieldValue.serverTimestamp(),
      cancellationPenalty: 0,
    });
    // Un documento heredado puede carecer de punteros de intento.
    // En ese caso la pantalla deja de mostrarlo por el estado del
    // intento, pero NO se falsifica el resumen del hábito.
    // Solo actualizar el resumen cuando AMBOS punteros coincidan.
    if (entry.latestAttemptId === ids.attemptId &&
        entry.lastAttemptId === ids.attemptId &&
        entry.latestStatus === "inProgress" &&
        entry.lastStatus === "inProgress") {
      tx.update(habitRef, {
        latestStatus: "cancelled", lastStatus: "cancelled",
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
    tx.create(receiptRef, {
      habitId: ids.habitId, attemptId: ids.attemptId,
      createdAt: FieldValue.serverTimestamp(),
    });
    return {cancelled: true, alreadyProcessed: false};
  });
}

module.exports = {cancelLegacyHabit, validateLegacyCancellation};
