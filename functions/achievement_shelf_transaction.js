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
  habitos_1: ["habitos", 1],
  habitos_2: ["habitos", 2],
  habitos_4: ["habitos", 4],
  habitos_5: ["habitos", 5],
  habitos_8: ["habitos", 8],
  habitos_10: ["habitos", 10],
  habitos_12: ["habitos", 12],
  habitos_15: ["habitos", 15],
  habitos_20: ["habitos", 20],
  habitos_25: ["habitos", 25],
  habitos_30: ["habitos", 30],
  metas_2: ["completados", 2],
  metas_4: ["completados", 4],
  metas_6: ["completados", 6],
  metas_8: ["completados", 8],
  metas_10: ["completados", 10],
  metas_12: ["completados", 12],
  metas_15: ["completados", 15],
  metas_18: ["completados", 18],
  metas_20: ["completados", 20],
  metas_25: ["completados", 25],
  metas_30: ["completados", 30],
  metas_36: ["completados", 36],
  constancia_2: ["racha", 2],
  constancia_5: ["racha", 5],
  constancia_10: ["racha", 10],
  constancia_14: ["racha", 14],
  constancia_21: ["racha", 21],
  constancia_45: ["racha", 45],
  constancia_60: ["racha", 60],
  constancia_75: ["racha", 75],
  constancia_90: ["racha", 90],
  constancia_120: ["racha", 120],
  constancia_180: ["racha", 180],
  constancia_240: ["racha", 240],
  constancia_365: ["racha", 365],
  ascenso_2: ["nivel", 2],
  ascenso_4: ["nivel", 4],
  ascenso_6: ["nivel", 6],
  ascenso_7: ["nivel", 7],
  ascenso_8: ["nivel", 8],
  ascenso_10: ["nivel", 10],
  ascenso_12: ["nivel", 12],
  ascenso_15: ["nivel", 15],
  ascenso_18: ["nivel", 18],
  ascenso_20: ["nivel", 20],
  ascenso_25: ["nivel", 25],
  ascenso_30: ["nivel", 30],
  experiencia_100: ["xp", 100],
  experiencia_250: ["xp", 250],
  experiencia_500: ["xp", 500],
  experiencia_750: ["xp", 750],
  experiencia_1500: ["xp", 1500],
  experiencia_2500: ["xp", 2500],
  experiencia_4000: ["xp", 4000],
  experiencia_6000: ["xp", 6000],
  experiencia_10000: ["xp", 10000],
  experiencia_20000: ["xp", 20000],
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
