"use strict";

// Inscripción privada de beta: 20 plazas, código secreto, cupos atómicos,
// intentos limitados y claims emitidos solamente por Admin SDK.
// Los documentos residen en /system y nunca son accesibles por Flutter.
const {createHash, timingSafeEqual} = require("node:crypto");
const {RegistrationPolicyError} = require("./habit_registration_policy");
const {PRODUCTION_PROJECT} = require("./official_beta_access");

const MAX_TESTERS = 20;
const MAX_ATTEMPTS = 5;
const LOCK_MS = 60 * 60 * 1000;
const UID = /^[A-Za-z0-9_-]{1,128}$/;
const CODE = /^[a-f0-9]{32}$/;

function checkRequest(request, env) {
  const project = env.GCLOUD_PROJECT || env.GCP_PROJECT;
  if (project !== PRODUCTION_PROJECT ||
      env.HH_BETA_HABITS_ENABLED !== "true" ||
      env.HH_BETA_RULES_VERIFIED !== "true") {
    throw new RegistrationPolicyError(
      "failed-precondition", "La beta no está disponible.");
  }
  const uid = request?.auth?.uid;
  if (!UID.test(uid || "")) {
    throw new RegistrationPolicyError("unauthenticated", "Inicia sesión.");
  }
  if (!request?.app?.appId) {
    throw new RegistrationPolicyError(
      "permission-denied", "Se requiere una aplicación verificada.");
  }
  return uid;
}

function invitedHashMatches(code, hash) {
  if (!CODE.test(code) || !/^[a-f0-9]{64}$/.test(hash || "")) return false;
  const submitted = createHash("sha256").update(code).digest();
  return timingSafeEqual(submitted, Buffer.from(hash, "hex"));
}

async function betaInvitationAction({request, db, auth, env = process.env,
  now = Date.now()}) {
  const uid = checkRequest(request, env);
  const allowed = (env.HH_BETA_TEST_UIDS || "").split(",")
    .map((v) => v.trim()).includes(uid);
  const hasClaim = request.auth.token?.hhBetaTester === true;
  const root = db.collection("system").doc("beta_invitation");
  const memberRef = root.collection("members").doc(uid);
  const data = request.data ?? {};
  if (!data || typeof data !== "object" || Array.isArray(data) ||
      Object.keys(data).some((k) => k !== "code")) {
    throw new RegistrationPolicyError("invalid-argument", "Solicitud inválida.");
  }
  if (!Object.hasOwn(data, "code")) {
    // Estado sin revelar el código, UIDs de terceros ni los datos de invitación.
    const member = await memberRef.get();
    return {authorized: allowed || hasClaim || member.exists,
      enrolled: member.exists};
  }
  if (allowed || hasClaim) return {authorized: true, enrolled: false};
  if (env.HH_BETA_ENROLLMENT_ENABLED !== "true" ||
      !/^[a-f0-9]{64}$/.test(env.HH_BETA_INVITE_HASH || "")) {
    throw new RegistrationPolicyError(
      "failed-precondition", "Las inscripciones todavía están cerradas.");
  }
  if (request.auth.token?.email_verified !== true) {
    throw new RegistrationPolicyError(
      "failed-precondition", "Verifica tu correo antes de inscribirte.");
  }

  const code = typeof data.code === "string"
    ? data.code.trim().toLowerCase() : "";
  const validCode = invitedHashMatches(code, env.HH_BETA_INVITE_HASH);
  const attemptsRef = root.collection("attempts").doc(uid);

  const outcome = await db.runTransaction(async (tx) => {
    const [member, counter, attempts] = await Promise.all([
      tx.get(memberRef), tx.get(root), tx.get(attemptsRef),
    ]);
    if (member.exists) return "member";
    const attempt = attempts.exists ? attempts.data() : {};
    const last = Number(attempt?.startedAt || 0);
    const withinWindow = last > 0 && now - last < LOCK_MS && now >= last;
    const failures = withinWindow ? Number(attempt?.failures || 0) : 0;
    if (failures >= MAX_ATTEMPTS) return "locked";
    if (!validCode) {
      tx.set(attemptsRef, {
        startedAt: withinWindow ? last : now,
        failures: failures + 1,
      });
      return "invalid";
    }
    const count = counter.exists ? Number(counter.data()?.count) : 0;
    if (!Number.isSafeInteger(count) || count < 0 || count > MAX_TESTERS) {
      return "invalid-state";
    }
    if (count >= MAX_TESTERS) return "full";
    tx.set(root, {count: count + 1, capacity: MAX_TESTERS,
      updatedAt: now}, {merge: true});
    tx.create(memberRef, {uid, enrolledAt: now, status: "active"});
    tx.delete(attemptsRef);
    return "enrolled";
  });

  if (outcome === "locked") throw new RegistrationPolicyError(
    "resource-exhausted", "Demasiados intentos. Prueba dentro de una hora.");
  if (outcome === "invalid") throw new RegistrationPolicyError(
    "permission-denied", "Código de invitación incorrecto.");
  if (outcome === "full") throw new RegistrationPolicyError(
    "resource-exhausted", "Se han ocupado las 20 plazas de la beta.");
  if (outcome === "invalid-state") throw new RegistrationPolicyError(
    "failed-precondition", "El registro de plazas requiere revisión.");

  // Reintentable: si falla Admin Auth, la plaza queda reservada para este UID.
  // Se conservan otros claims existentes al añadir el de beta.
  const user = await auth.getUser(uid);
  if (user.customClaims?.hhBetaTester !== true) {
    await auth.setCustomUserClaims(uid, {
      ...(user.customClaims || {}), hhBetaTester: true,
    });
  }
  return {authorized: true, enrolled: true, refreshToken: true};
}

module.exports = {
  betaInvitationAction, invitedHashMatches, MAX_TESTERS,
};
