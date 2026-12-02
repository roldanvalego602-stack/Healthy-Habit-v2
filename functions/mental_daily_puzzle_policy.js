"use strict";

// Desafíos diarios idénticos en Flutter y en Functions. No concede monedas.
// PRNG determinista v2; se usa para verificar el tablero del día, no para
// generar secretos criptográficos. Los desafíos son resolubles públicamente.
const SUDOKU_GIVENS = [
  "530070000", "600195000", "098000060",
  "800060003", "400803001", "700020006",
  "060000280", "000419005", "000080079",
];
const SUDOKU_SOLVED = [
  "534678912", "672195348", "198342567",
  "859761423", "426853791", "713924856",
  "961537284", "287419635", "345286179",
];
const WORDS = [
  "MEMORIA", "LECTURA", "ENFOQUE", "CALMA", "LOGICA",
  "ATENCION", "CREATIVIDAD", "PACIENCIA", "APRENDER",
  "RESPIRAR", "PENSAR", "DESCANSO", "IMAGINAR", "ANALISIS",
];
const DIRECTIONS = [
  [-1, -1], [-1, 0], [-1, 1],
  [0, -1], [0, 1],
  [1, -1], [1, 0], [1, 1],
];

function dailySeed(dayKey, salt) {
  if (typeof dayKey !== "string" ||
      !/^\d{4}-\d{2}-\d{2}$/.test(dayKey)) {
    throw Error("Día inválido.");
  }
  const ms = Date.parse(dayKey + "T00:00:00.000Z");
  if (!Number.isFinite(ms) ||
      new Date(ms).toISOString().slice(0, 10) !== dayKey) {
    throw Error("Fecha civil inválida.");
  }
  return ((ms / 86400000) ^ salt) >>> 0;
}

function randomFor(dayKey, salt) {
  let state = (dailySeed(dayKey, salt) ^ 0x9E3779B9) >>> 0;
  function nextInt(max) {
    state = (Math.imul(1664525, state) + 1013904223) >>> 0;
    return (state >>> 8) % max;
  }
  function shuffle(array) {
    for (let i = array.length - 1; i > 0; i--) {
      const j = nextInt(i + 1);
      [array[i], array[j]] = [array[j], array[i]];
    }
    return array;
  }
  return {nextInt, shuffle};
}

function sudokuForDay(dayKey) {
  const rng = randomFor(dayKey, 27381);
  function order() {
    const bands = rng.shuffle([0, 1, 2]);
    return bands.flatMap((band) =>
      rng.shuffle([0, 1, 2]).map((index) => band * 3 + index));
  }
  const rows = order();
  const cols = order();
  const digits = rng.shuffle([1, 2, 3, 4, 5, 6, 7, 8, 9]);
  const digit = (raw) => raw === "0" ? 0 : digits[Number(raw) - 1];
  const givens = [];
  const solution = [];
  for (let r = 0; r < 9; r++) {
    for (let c = 0; c < 9; c++) {
      givens.push(digit(SUDOKU_GIVENS[rows[r]][cols[c]]));
      solution.push(digit(SUDOKU_SOLVED[rows[r]][cols[c]]));
    }
  }
  return {givens, solution};
}

function wordSearchForDay(dayKey) {
  for (let generation = 0; generation < 16; generation++) {
  const rng = randomFor(dayKey, 41973 + generation * 7919);
  const side = 12;
  const board = Array(side * side).fill("");
  const words = rng.shuffle([...WORDS]).slice(0, 7);
  const paths = {};
  let possible = true;
  for (const word of words) {
    let inserted = false;
    for (let attempt = 0; attempt < 600 && !inserted; attempt++) {
      const direction = DIRECTIONS[rng.nextInt(DIRECTIONS.length)];
      const row = rng.nextInt(side);
      const col = rng.nextInt(side);
      const endR = row + direction[0] * (word.length - 1);
      const endC = col + direction[1] * (word.length - 1);
      if (endR < 0 || endC < 0 || endR >= side || endC >= side) continue;
      const indexes = Array.from({length: word.length}, (_, i) =>
        (row + direction[0] * i) * side + col + direction[1] * i);
      if (indexes.some((index, i) =>
        board[index] && board[index] !== word[i])) continue;
      indexes.forEach((index, i) => {board[index] = word[i];});
      paths[word] = indexes;
      inserted = true;
    }
    if (!inserted) {
      possible = false;
      break;
    }
  }
  if (!possible) continue;
  const alphabet = "ABCDEFGHIJKLMNÑOPQRSTUVWXYZ";
  for (let i = 0; i < board.length; i++) {
    if (!board[i]) board[i] = alphabet[rng.nextInt(alphabet.length)];
  }
  return {words, paths, board};
  }
  throw Error("No fue posible formar el desafío diario.");
}

function validPuzzleProof(game, dayKey, proof) {
  if (game === "sudoku") {
    if (!Array.isArray(proof) || proof.length !== 81 ||
        proof.some((value) => !Number.isInteger(value) ||
          value < 1 || value > 9)) return false;
    const expected = sudokuForDay(dayKey).solution;
    return proof.every((value, i) => value === expected[i]);
  }
  if (game === "sopa") {
    const expected = wordSearchForDay(dayKey);
    if (!proof || typeof proof !== "object" ||
        Array.isArray(proof) ||
        Object.keys(proof).length !== expected.words.length) return false;
    return expected.words.every((word) => {
      const provided = proof[word];
      const path = expected.paths[word];
      if (!Array.isArray(provided) || provided.length !== path.length ||
          provided.some((n) => !Number.isInteger(n))) return false;
      return path.every((n, i) => n === provided[i]) ||
        path.every((n, i) => n === provided[path.length - 1 - i]);
    });
  }
  return false;
}

function dateForBeta(now = Date.now()) {
  // El catálogo de tienda ya utiliza UTC-06:00 para un día comercial común.
  return new Date(now - 6 * 3600000).toISOString().slice(0, 10);
}

module.exports = {
  sudokuForDay, wordSearchForDay, validPuzzleProof, dateForBeta,
};
