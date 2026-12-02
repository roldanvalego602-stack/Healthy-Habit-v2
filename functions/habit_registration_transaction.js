"use strict";

const {FieldValue} = require("firebase-admin/firestore");
const {
  validateRegistrationRequest,
  registrationEligibility,
  RegistrationPolicyError,
} = require("./habit_registration_policy");

// El catálogo oficial está replicado desde Dart y cubre 36 hábitos.
// Solo tres hábitos de prueba están habilitados en el emulador:
// uno de un registro diario, uno de dos diarios y uno de tres semanales.
const {SERVER_CATALOG} = require("./official_habit_catalog");
const {checkPeriodRegistration, HabitPeriodError} =
  require("./habit_period_policy");
const {periodKeyForZone, completedPeriodStreak, validateTimeZone,
  HabitCalendarError} = require("./habit_calendar_policy");
const PILOT_IDS = new Set(["hidr_001", "bien_007", "alim_004"]);
const LEVELS = Object.freeze([
  [0, 0], [100, 25], [250, 25], [450, 25], [700, 50],
  [1000, 50], [1350, 50], [1750, 50], [2200, 75],
  [2700, 75], [3250, 75], [3850, 75], [4500, 100],
  [5200, 100], [5950, 100], [6750, 100], [7600, 150],
  [8500, 150], [9500, 150], [10500, 300],
]);
const OPERATION_ID = /^[A-Za-z0-9_-]{16,128}$/;

function validateDemoRegistration(data) {
  const ids = validateRegistrationRequest(data);
  if (!Object.hasOwn(SERVER_CATALOG, ids.habitId) ||
      !PILOT_IDS.has(ids.habitId)) {
    throw new RegistrationPolicyError(
      "failed-precondition", "Hábito aún no habilitado para el piloto."
    );
  }
  if (typeof data.operationId !== "string" ||
      !OPERATION_ID.test(data.operationId)) {
    throw new RegistrationPolicyError(
      "invalid-argument", "Identificador de operación inválido."
    );
  }
  // Sin fotografías, archivos, montos, objetivos ni progreso suministrados.
  if (Object.keys(data).some((key) =>
    !["habitId", "attemptId", "operationId"].includes(key))) {
    throw new RegistrationPolicyError(
      "invalid-argument", "La solicitud contiene campos no admitidos."
    );
  }
  return {...ids, operationId: data.operationId};
}

function levelForXp(xp) {
  let number = 1;
  for (let i = 0; i < LEVELS.length; i++) {
    if (xp >= LEVELS[i][0]) number = i + 1;
  }
  return number;
}

function calculateRegistrationReward({user, attempt, catalog}) {
  if (!user || !attempt || !catalog) {
    throw new RegistrationPolicyError("not-found", "Estado incompleto.");
  }
  const previousXp = user.xp ?? user.currentXp ?? 0;
  const coins = user.habitCoins ?? 0;
  const earnedXp = attempt.xpEarned ?? 0;
  if (![previousXp, coins, earnedXp].every((value) =>
    Number.isSafeInteger(value) && value >= 0) ||
    previousXp > 999999990 || coins > 999999999 ||
    earnedXp > 999999990) {
    throw new RegistrationPolicyError(
      "failed-precondition", "Economía almacenada inválida."
    );
  }
  const previousRewards = user.claimedLevelRewards ?? [];
  if (!Array.isArray(previousRewards) || !previousRewards.every(
    (value) => Number.isSafeInteger(value) && value >= 2 && value <= 20
  )) {
    throw new RegistrationPolicyError(
      "failed-precondition", "Historial de niveles inválido."
    );
  }
  const xpAwarded = 10; // Registro sin evidencia, no verificación visual.
  const xp = previousXp + xpAwarded;
  const before = levelForXp(previousXp);
  const level = levelForXp(xp);
  const claimed = new Set(previousRewards);
  let coinsAwarded = 0;
  for (let n = before + 1; n <= level; n++) {
    if (!claimed.has(n)) {
      claimed.add(n);
      coinsAwarded += LEVELS[n - 1][1];
    }
  }
  return Object.freeze({
    xpAwarded, xp, level, coinsAwarded,
    coins: coins + coinsAwarded,
    claimedLevelRewards: [...claimed].sort((a, b) => a - b),
    attemptXp: earnedXp + xpAwarded,
  });
}

function sameDeclaredInteraction(left, right) {
  if (left == null || right == null) {
    return left == null && right == null;
  }
  return left.type === right.type &&
    left.value === right.value &&
    left.target === right.target &&
    left.unit === right.unit &&
    left.verified === false &&
    right.verified === false;
}

function utcDay(date) {
  if (!(date instanceof Date) || !Number.isFinite(date.getTime())) {
    throw new TypeError("Fecha inválida.");
  }
  return date.toISOString().slice(0, 10);
}

// Motor transaccional compartido. El modo "official" está preparado
// exclusivamente para pruebas de servidor: NO tiene endpoint desplegado.
async function registerHabitTransaction(
  {db, uid, data, now = new Date()}, mode
) {
  if (typeof uid !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(uid)) {
    throw new RegistrationPolicyError("unauthenticated", "Sesión inválida.");
  }
  if (mode !== "demo" && mode !== "official") {
    throw new RegistrationPolicyError("invalid-argument", "Modo inválido.");
  }
  // Carga diferida para evitar ciclo de importación con LEVELS/levelForXp.
  const {parseOfficialRegistration} = mode === "official"
    ? require("./official_habit_reward_policy") : {};
  const ids = mode === "demo"
    ? validateDemoRegistration(data) : parseOfficialRegistration(data);
  const catalog = SERVER_CATALOG[ids.habitId];
  const date = utcDay(now);
  // La racha global se valida independientemente de la racha por intento.
  const {planVerifiedDay} = require("./streak_day_policy");
  const userRef = db.collection("users").doc(uid);
  const habitRef = userRef.collection("user_habits").doc(ids.habitId);
  const attemptRef = habitRef.collection("attempts").doc(ids.attemptId);
  const operationRef = userRef.collection("registration_operations")
    .doc(ids.operationId);
  // Compatibilidad con marcas del piloto previo: consultar ambas rutas.
  const dayRef = attemptRef.collection("registration_days").doc(date);
  const logRef = attemptRef.collection("logs").doc(ids.operationId);
  // Solo el piloto heredado hidr_001 utiliza una marca de un registro
  // por día. Los demás hábitos se rigen por el contador del periodo.
  const usesLegacyDailyMarker = ids.habitId === "hidr_001";

  return db.runTransaction(async (tx) => {
    // TODAS las lecturas van antes de las escrituras.
    const [operationSnap, userSnap, habitSnap, attemptSnap, daySnap] =
      await Promise.all([
        tx.get(operationRef), tx.get(userRef), tx.get(habitRef),
        tx.get(attemptRef),
        usesLegacyDailyMarker ? tx.get(dayRef) : Promise.resolve(null),
      ]);
    if (operationSnap.exists) {
      const existing = operationSnap.data();
      if (existing.habitId !== ids.habitId ||
          existing.attemptId !== ids.attemptId ||
          (mode === "official" && (existing.note ?? "") !== (ids.note ?? "")) ||
          (mode === "official" &&
            !sameDeclaredInteraction(existing.interaction, ids.interaction))) {
        throw new RegistrationPolicyError(
          "already-exists", "La operación ya pertenece a otro intento."
        );
      }
      return {...existing.result, alreadyProcessed: true};
    }
    if (!userSnap.exists || !habitSnap.exists || !attemptSnap.exists) {
      throw new RegistrationPolicyError("not-found", "Intento inexistente.");
    }
    // Los hábitos difíciles requieren una fotografía privada ya subida.
    // Se valida dentro de la misma transacción que acredita XP.
    // La etiqueta visual por sí sola nunca certifica la actividad.
    if (mode === "official" && catalog.difficulty === "Difícil") {
      const evidenceRef = userRef.collection("habit_evidence_reservations")
        .doc(ids.operationId);
      const evidenceSnap = await tx.get(evidenceRef);
      const record = evidenceSnap.exists ? evidenceSnap.data() : null;
      const path = `habit-evidence/${uid}/${ids.attemptId}/${ids.operationId}`;
      if (!record || record.uid !== uid ||
          record.habitId !== ids.habitId ||
          record.attemptId !== ids.attemptId ||
          record.operationId !== ids.operationId ||
          record.storagePath !== path ||
          record.status !== "uploaded" ||
          typeof record.expiresAt?.toMillis !== "function" ||
          record.expiresAt.toMillis() <= now.getTime()) {
        throw new RegistrationPolicyError(
          "failed-precondition",
          "Este hábito difícil requiere una fotografía subida y vigente."
        );
      }
    }
    const habit = habitSnap.data();
    const attempt = attemptSnap.data();
    const eligible = registrationEligibility({
      habit, attempt, attemptId: ids.attemptId,
    });
    // La zona horaria es configuración persistida y fijada por intento.
    // Para fechas locales se exige concordancia en usuario y hábito.
    // El modo histórico de hidr_001 conserva siempre el calendario UTC.
    const zone = attempt.calendarTimeZone ?? "UTC";
    let periodKey;
    try {
      validateTimeZone(zone);
      if (usesLegacyDailyMarker && zone !== "UTC") {
        throw new HabitCalendarError(
          "El intento anterior debe conservar el calendario UTC."
        );
      }
      if (!usesLegacyDailyMarker &&
          (habit.calendarTimeZone !== undefined ||
           userSnap.data().calendarTimeZone !== undefined ||
           attempt.calendarTimeZone !== undefined) &&
          (habit.calendarTimeZone !== zone ||
           userSnap.data().calendarTimeZone !== zone ||
           attempt.calendarTimeZone !== zone)) {
        throw new HabitCalendarError("La zona del intento no coincide.");
      }
      periodKey = periodKeyForZone(now, catalog.frequencyType, zone);
    } catch (error) {
      if (error instanceof HabitCalendarError) {
        throw new RegistrationPolicyError("failed-precondition", error.message);
      }
      throw error;
    }
    const periodRef = attemptRef.collection("registration_periods")
      .doc(periodKey);
    // Leer contador antes de efectuar cualquier escritura transaccional.
    const periodSnap = await tx.get(periodRef);
    // La racha es GLOBAL por usuario: su calendario se fija cuando
    // se registra el primer día oficial y no depende de cada hábito.
    // Compatibilidad: perfiles sin zona previa heredan la del primer intento.
    const streakZone = userSnap.data().serverStreakTimeZone ??
      userSnap.data().calendarTimeZone ?? zone;
    if (mode === "official") {
      try {
        validateTimeZone(streakZone);
      } catch (error) {
        if (error instanceof HabitCalendarError) {
          throw new RegistrationPolicyError(
            "failed-precondition", error.message
          );
        }
        throw error;
      }
    }
    // La prueba diaria es creada SOLO por el motor oficial vía Admin SDK.
    const streakPlan = mode === "official" ? planVerifiedDay({
      previousDay: userSnap.data().serverLastStreakDay ?? null,
      previousStreak: userSnap.data().serverStreakDays ?? 0,
      previousBest: userSnap.data().serverLongestStreak ?? 0,
      now, timeZone: streakZone,
    }) : null;
    const streakDayRef = streakPlan
      ? userRef.collection("daily_streak_days").doc(streakPlan.day) : null;
    const streakDaySnap = streakDayRef ? await tx.get(streakDayRef) : null;

    if (attempt.target !== catalog.target ||
        habit.frequencyType !== catalog.frequencyType ||
        attempt.frequencyType !== catalog.frequencyType ||
        attempt.registrationsPerPeriod !== catalog.registrationsPerPeriod) {
      throw new RegistrationPolicyError(
        "failed-precondition", "La configuración no coincide con el catálogo."
      );
    }
    // La marca diaria del piloto anterior sigue siendo válida.
    if (usesLegacyDailyMarker && daySnap.exists) {
      throw new RegistrationPolicyError(
        "failed-precondition", "Ya registraste este hábito hoy (UTC)."
      );
    }
    const currentCount = periodSnap.exists ? periodSnap.data()?.count : 0;
    let periodResult;
    try {
      periodResult = checkPeriodRegistration({
        catalog, currentCount, progress: eligible.currentProgress,
      });
    } catch (error) {
      if (error instanceof HabitPeriodError) {
        throw new RegistrationPolicyError(
          "failed-precondition", error.message
        );
      }
      throw error;
    }
    // Una racha solo avanza cuando se COMPLETA el cupo del periodo.
    // Es independiente de la racha global de Flutter mientras sea piloto.
    let streakUpdate = {};
    if (periodResult.periodCountAfter === catalog.registrationsPerPeriod) {
      try {
        const streak = completedPeriodStreak({
          previousKey: attempt.lastCompletedPeriod ?? null,
          currentKey: periodKey,
          frequency: catalog.frequencyType,
          previousStreak: attempt.periodStreak ?? 0,
          gracePeriods: catalog.gracePeriods,
        });
        streakUpdate = {
          periodStreak: streak.streak,
          lastCompletedPeriod: periodKey,
          gracePeriodsUsed: (attempt.gracePeriodsUsed ?? 0) +
            streak.graceApplied,
        };
        if (!Number.isSafeInteger(streakUpdate.gracePeriodsUsed) ||
            streakUpdate.gracePeriodsUsed < 0) {
          throw new HabitCalendarError("Gracia histórica inválida.");
        }
      } catch (error) {
        if (error instanceof HabitCalendarError) {
          throw new RegistrationPolicyError("failed-precondition", error.message);
        }
        throw error;
      }
    }
    const reward = mode === "demo"
      ? calculateRegistrationReward({
        user: userSnap.data(), attempt, catalog,
      })
      : require("./official_habit_reward_policy").planOfficialReward({
        data, user: userSnap.data(), attempt,
        periodCount: currentCount,
      });
    const progress = periodResult.progressAfter;
    const completed = periodResult.completed;
    const result = {
      habitId: ids.habitId, attemptId: ids.attemptId, progress,
      target: catalog.target, completed,
      xpAwarded: reward.xpAwarded,
      coinsAwarded: reward.coinsAwarded, level: reward.level,
      registrationDateUtc: date,
      registrationPeriod: periodKey,
      calendarTimeZone: zone,
      periodCount: periodResult.periodCountAfter,
      ...(streakPlan ? {
        dailyStreakDay: streakPlan.day,
        dailyStreakCount: streakPlan.streak,
        dailyStreakReward: streakPlan.rewardCoins,
        dailyStreakNew: streakPlan.isNewDay && !streakDaySnap.exists,
        dailyStreakTimeZone: streakZone,
      } : {}),
      ...(Object.hasOwn(streakUpdate, "periodStreak") ?
        {periodStreak: streakUpdate.periodStreak} : {}),
    };
    // Una sola marca diaria (no económica) por cuenta, incluso si registra
    // varios hábitos o dos operaciones concurrentes en el mismo día.
    if (streakPlan && streakPlan.isNewDay && !streakDaySnap.exists) {
      tx.create(streakDayRef, {
        day: streakPlan.day, streak: streakPlan.streak,
        rewardCoins: streakPlan.rewardCoins, claimed: false,
        verifiedAt: FieldValue.serverTimestamp(),
      });
    }
    if (usesLegacyDailyMarker) {
      tx.create(dayRef, {
        operationId: ids.operationId, createdAt: FieldValue.serverTimestamp(),
      });
    }
    const periodData = {
      count: periodResult.periodCountAfter,
      lastOperationId: ids.operationId,
      updatedAt: FieldValue.serverTimestamp(),
    };
    if (periodSnap.exists) {
      tx.update(periodRef, periodData);
    } else {
      tx.create(periodRef, periodData);
    }
    // El contador es una métrica NUEVA, solo de finalizaciones oficiales.
    // No confundir con el campo histórico de logros del cliente.
    const verifiedCompletesBefore = userSnap.data().verifiedCompletedHabits ?? 0;
    if (mode === "official" &&
        (!Number.isSafeInteger(verifiedCompletesBefore) ||
         verifiedCompletesBefore < 0 ||
         verifiedCompletesBefore > 1000000)) {
      throw new RegistrationPolicyError(
        "failed-precondition", "Historial verificado inválido.");
    }
    const verifiedCompletesAfter = verifiedCompletesBefore +
      (mode === "official" && completed ? 1 : 0);
    // Eventos sociales verificables: solo el motor oficial los crea.
    // No se publica nota, foto, evidencia ni historial privado.
    // IDs derivados del registro: el mismo intento no genera duplicados.
    if (mode === "official") {
      const timeline = db.collection("public_profiles").doc(uid)
        .collection("activity_events");
      const beforeLevel = levelForXp(userSnap.data().xp ??
        userSnap.data().currentXp ?? 0);
      if (reward.level > beforeLevel) {
        tx.create(timeline.doc("level_" + logRef.id), {
          actorUid: uid,
          kind: "level_up",
          sourceId: logRef.id,
          level: reward.level,
          createdAt: FieldValue.serverTimestamp(),
        });
      }
      // Medallas por hitos verificables: sin depender de los contadores
      // autodeclarados o editables del perfil público.
      const achievement = (id, source) => tx.create(
        timeline.doc("achievement_" + id + "_" + source), {
          actorUid: uid,
          kind: "achievement_unlocked",
          achievementId: id,
          sourceId: source,
          createdAt: FieldValue.serverTimestamp(),
        });
      for (const [threshold, id] of [
        [1, "primera_meta"], [3, "triple_victoria"],
        [5, "cinco_logros"],
      ]) {
        if (completed && verifiedCompletesAfter === threshold) {
          achievement(id, ids.attemptId);
        }
      }
      for (const [threshold, id] of [[3, "nivel_3"], [5, "nivel_5"]]) {
        if (reward.level >= threshold && beforeLevel < threshold) {
          achievement(id, logRef.id);
        }
      }
      for (const [threshold, id] of [
        [3, "racha_3"], [7, "racha_7"], [30, "racha_30"],
      ]) {
        if (streakPlan && streakPlan.isNewDay && !streakDaySnap.exists &&
            streakPlan.streak === threshold) {
          achievement(id, streakPlan.day.replace(/-/g, ""));
        }
      }
      // Completar un hábito NO es autorización para publicarlo.
      // Los eventos "habit_completed" se crearán solo por una acción
      // explícita de compartir validada en el servidor.
    }
    tx.create(logRef, {
      habitId: ids.habitId, attemptId: ids.attemptId,
      habitTitle: catalog.title, category: catalog.category,
      xpEarned: reward.xpAwarded, progressAfter: progress,
      goal: catalog.target, completed, hasEvidence: false,
      userId: uid,
      ...(mode === "official" && ids.note ? {note: ids.note} : {}),
      ...(mode === "official" && ids.interaction ?
        {interaction: ids.interaction} : {}),
      createdAt: FieldValue.serverTimestamp(),
    });
    tx.update(attemptRef, {
      progress, xpEarned: reward.attemptXp,
      ...streakUpdate,
      updatedAt: FieldValue.serverTimestamp(),
      ...(completed ? {
        status: "completed", completedAt: FieldValue.serverTimestamp(),
      } : {}),
    });
    tx.update(habitRef, {
      latestProgress: progress, latestTarget: catalog.target,
      latestStatus: completed ? "completed" : "inProgress",
      ...(completed ? {lastStatus: "completed"} : {}),
      updatedAt: FieldValue.serverTimestamp(),
    });
    tx.update(userRef, {
      xp: reward.xp, currentXp: reward.xp, level: reward.level,
      habitCoins: reward.coins,
      claimedLevelRewards: reward.claimedLevelRewards,
      ...(mode === "official" && completed ?
        {verifiedCompletedHabits: verifiedCompletesAfter} : {}),
      ...(streakPlan && streakPlan.isNewDay ? {
        serverLastStreakDay: streakPlan.day,
        serverStreakDays: streakPlan.streak,
        serverLongestStreak: streakPlan.best,
        serverStreakTimeZone: streakZone,
      } : {}),
      updatedAt: FieldValue.serverTimestamp(),
    });
    tx.create(operationRef, {
      habitId: ids.habitId, attemptId: ids.attemptId,
      ...(mode === "official" ? {note: ids.note} : {}),
      ...(mode === "official" ? {interaction: ids.interaction ?? null} : {}),
      result, createdAt: FieldValue.serverTimestamp(),
    });
    return {...result, alreadyProcessed: false};
  });
}

// Conservar el contrato histórico del piloto y habilitar una ruta
// programática independiente para las pruebas de los 36 hábitos.
// IMPORTANTE: No publicar esta última mediante exports de index.js.
function registerDemoHabit(args) {
  return registerHabitTransaction(args, "demo");
}

function registerOfficialHabitTransaction(args) {
  return registerHabitTransaction(args, "official");
}

module.exports = {
  registerOfficialHabitTransaction,
  SERVER_CATALOG,
  LEVELS,
  validateDemoRegistration,
  calculateRegistrationReward,
  levelForXp,
  utcDay,
  registerDemoHabit,
};
