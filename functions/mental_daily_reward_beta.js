"use strict";

// Premio diario de destreza mental: exclusivamente servidor, 100 monedas
// por juego y fecha. La solución del puzzle es verificable, pero no
// acredita que una persona física lo haya resuelto sin automatización.
const {FieldValue} = require("firebase-admin/firestore");
const {RegistrationPolicyError} = require("./habit_registration_policy");
const {requireBetaHabitAccess} = require("./official_beta_access");
const {validPuzzleProof, dateForBeta} = require("./mental_daily_puzzle_policy");

const REWARD = 100;
const MAX_COINS = 1000000000;
const GAMES = new Set(["sudoku", "sopa"]);

async function claimMentalDailyReward({
  request, db, env = process.env, now = Date.now(),
}) {
  const uid = requireBetaHabitAccess(request, env);
  const data = request?.data;
  if (!data || typeof data !== "object" || Array.isArray(data) ||
      Object.keys(data).some((k) => !["game", "dayKey", "proof"].includes(k)) ||
      !GAMES.has(data.game)) {
    throw new RegistrationPolicyError(
      "invalid-argument", "Desafío mental inválido.");
  }
  const day = dateForBeta(now);
  if (data.dayKey !== day || !validPuzzleProof(data.game, day, data.proof)) {
    throw new RegistrationPolicyError(
      "failed-precondition", "El desafío diario no fue validado.");
  }
  const userRef = db.collection("users").doc(uid);
  const claimRef = userRef.collection("mental_daily_rewards")
    .doc(day + "_" + data.game);
  return db.runTransaction(async (tx) => {
    const [userSnap, claimSnap] = await Promise.all([
      tx.get(userRef), tx.get(claimRef),
    ]);
    if (claimSnap.exists) {
      return {coinsAwarded: 0, alreadyClaimed: true, day, game: data.game};
    }
    if (!userSnap.exists) {
      throw new RegistrationPolicyError(
        "failed-precondition", "Cuenta no inicializada.");
    }
    const oldBalance = userSnap.data()?.habitCoins;
    if (!Number.isSafeInteger(oldBalance) ||
        oldBalance < 0 || oldBalance > MAX_COINS - REWARD) {
      throw new RegistrationPolicyError(
        "failed-precondition", "Saldo de monedas inválido.");
    }
    tx.create(claimRef, {
      game: data.game, day, coinsAwarded: REWARD,
      createdAt: FieldValue.serverTimestamp(),
    });
    tx.update(userRef, {
      habitCoins: oldBalance + REWARD,
      updatedAt: FieldValue.serverTimestamp(),
    });
    return {
      coinsAwarded: REWARD, alreadyClaimed: false,
      totalCoins: oldBalance + REWARD, day, game: data.game,
    };
  });
}

module.exports = {claimMentalDailyReward, REWARD};
