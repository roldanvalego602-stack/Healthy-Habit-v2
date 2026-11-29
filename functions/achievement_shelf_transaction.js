"use strict";

const {FieldValue} = require("firebase-admin/firestore");
const {RegistrationPolicyError} = require("./habit_registration_policy");

const META = Object.freeze({
  primer_paso: ["primer", 1],
  explorador: ["habitos", 3],
  coleccionista: ["habitos", 6],
  primera_meta: ["completados", 1],
  triple_victoria: ["completados", 3],
  cinco_logros: ["completados", 5],
  racha_3: ["racha", 3],
  racha_7: ["racha", 7],
  racha_30: ["racha", 30],
  nivel_3: ["nivel", 3],
  nivel_5: ["nivel", 5],
  xp_1000: ["xp", 1000],
});

function validateShelf(data) {
  if (!data || typeof data !== "object" || Array.isArray(data) ||
      Object.keys(data).length !== 1 || !Array.isArray(data.badgeIds) ||
      data.badgeIds.length > 3 ||
      new Set(data.badgeIds).size !== data.badgeIds.length ||
      data.badgeIds.some((id) =>
        typeof id !== "string" || !Object.hasOwn(META, id))) {
    throw new RegistrationPolicyError("invalid-argument",
      "Elige hasta tres logros diferentes del catálogo.");
  }
  return data.badgeIds;
}

function earnedBadges(profile, habits, firstBadge) {
  const count = habits.length;
  const completed = habits.filter((h) =>
    h.latestStatus === "completed").length;
  // Paridad con LogrosService.progreso (Dart): Primer paso se considera
  // obtenido solamente cuando existe la insignia persistida.
  // Nunca inferir una insignia a partir de progreso antiguo editable.
  const streak = profile.longestStreak ?? profile.currentStreak ??
    profile.streakDays ?? 0;
  const values = {
    primer: firstBadge ? 1 : 0,
    habitos: count,
    completados: completed,
    racha: Number.isSafeInteger(streak) && streak >= 0 ? streak : 0,
    nivel: Number.isSafeInteger(profile.level) && profile.level >= 1 ?
      profile.level : 1,
    xp: Number.isSafeInteger(profile.xp ?? profile.currentXp) &&
      (profile.xp ?? profile.currentXp) >= 0 ?
      (profile.xp ?? profile.currentXp) : 0,
  };
  return new Set(Object.entries(META)
    .filter(([, [type, needed]]) => values[type] >= needed)
    .map(([id]) => id));
}

async function setAchievementShelf({db, uid, data}) {
  if (typeof uid !== "string" ||
      !/^[A-Za-z0-9_-]{1,128}$/.test(uid)) {
    throw new RegistrationPolicyError("unauthenticated", "Inicia sesión.");
  }
  const badgeIds = validateShelf(data);
  const ref = db.collection("users").doc(uid);
  const habitsQuery = ref.collection("user_habits");
  const primer = ref.collection("achievements").doc("primer_paso");

  return db.runTransaction(async (tx) => {
    const [user, habits, first] = await Promise.all([
      tx.get(ref), tx.get(habitsQuery), tx.get(primer),
    ]);
    if (!user.exists) {
      throw new RegistrationPolicyError("not-found",
        "El perfil no existe.");
    }
    const profile = user.data();
    const equipped = profile.shopEquipped;
    if (!equipped || equipped.perfil_expositor !== "achievement_display" ||
        !Array.isArray(profile.shopInventory) ||
        !profile.shopInventory.includes("achievement_display")) {
      throw new RegistrationPolicyError("failed-precondition",
        "Primero equipa el expositor de logros.");
    }
    const unlocked = earnedBadges(profile,
      habits.docs.map((doc) => doc.data()), first.exists);
    if (badgeIds.some((id) => !unlocked.has(id))) {
      throw new RegistrationPolicyError("permission-denied",
        "No puedes mostrar un logro que todavía no has obtenido.");
    }
    tx.update(ref, {
      profileShelfAchievements: badgeIds,
      updatedAt: FieldValue.serverTimestamp(),
    });
    // Proyección pública separada: el cliente no puede escribir ni borrar
    // este documento durante la sincronización de public_profiles/{uid}.
    // Sus lecturas quedan sujetas a visibilidadLogros en Firestore Rules.
    const publicShelf = db.collection("public_profiles").doc(uid)
        .collection("achievement_shelf").doc("current");
    tx.set(publicShelf, {
      badgeIds,
      updatedAt: FieldValue.serverTimestamp(),
    });
    return {badgeIds, saved: true};
  });
}

module.exports = {META, validateShelf, earnedBadges, setAchievementShelf};
