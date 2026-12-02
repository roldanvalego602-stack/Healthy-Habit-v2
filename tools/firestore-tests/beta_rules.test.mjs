// Seguridad real de beta: pruebas positivas y adversariales del mismo
// archivo listo para revisión de despliegue, sin tocar Firebase real.
import {readFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {before, beforeEach, after, test} from 'node:test';
import {initializeTestEnvironment, assertSucceeds, assertFails} from '@firebase/rules-unit-testing';
import {doc, getDoc, setDoc, updateDoc, deleteDoc, serverTimestamp} from 'firebase/firestore';

const PROJECT = 'demo-healthy-habit';
const rules = readFileSync(resolve(
  new URL('../../firestore.beta.rules', import.meta.url).pathname), 'utf8');
let env;
const as = (uid) => env.authenticatedContext(uid).firestore();
const ref = (db, path) => doc(db, path);

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT,
    firestore: {host: '127.0.0.1', port: 8080, rules},
  });
});
beforeEach(async () => env.clearFirestore());
after(async () => {if (env) await env.cleanup();});

async function seed(uid = 'alice') {
  await env.withSecurityRulesDisabled(async (admin) => {
    await setDoc(ref(admin.firestore(), 'users/' + uid), {
      uid, name: 'Alice', username: 'alice', email: '',
      xp: 0, currentXp: 0, level: 1,
      habitCoins: 120, currentStreak: 0, streakDays: 0,
      shopInventory: [], shopEquipped: {},
    });
  });
}

test('beta: nadie lee los datos privados de otro UID', async () => {
  await seed();
  await assertSucceeds(getDoc(ref(as('alice'), 'users/alice')));
  await assertFails(getDoc(ref(as('bob'), 'users/alice')));
  await assertFails(updateDoc(ref(as('bob'), 'users/alice'), {name: 'Otra'}));
  await assertFails(deleteDoc(ref(as('alice'), 'users/alice')));
  await assertFails(getDoc(ref(env.unauthenticatedContext().firestore(),
    'users/alice')));
});

test('beta: una cuenta nueva solo recibe estado inicial predefinido', async () => {
  const db = as('fresh');
  await assertSucceeds(setDoc(ref(db, 'users/fresh'), {
    uid: 'fresh', name: 'Nuevo', username: 'nuevo', email: '',
    xp: 0, level: 1, habitCoins: 100, currentStreak: 0,
    createdAt: serverTimestamp(),
  }));
  await assertFails(setDoc(ref(db, 'users/hacker'), {
    uid: 'hacker', name: 'Intruso', username: 'intruso', email: '',
    xp: 0, level: 1, habitCoins: 100, currentStreak: 0,
    createdAt: serverTimestamp(),
  }));
  await assertFails(setDoc(ref(as('rich'), 'users/rich'), {
    uid: 'rich', name: 'Adulterado', username: 'rich', email: '',
    xp: 999, level: 99, habitCoins: 100000,
    currentStreak: 9, createdAt: serverTimestamp(),
  }));
});

test('beta: editar datos inocuos no permite alterar XP, monedas o inventario', async () => {
  await seed();
  const db = as('alice');
  await assertSucceeds(updateDoc(ref(db, 'users/alice'), {
    name: 'Nombre actualizado', bio: 'Mi bio',
    settings: {mostrarRachaAmigos: false},
  }));
  for (const forged of [
    {xp: 1}, {level: 5}, {habitCoins: 121}, {currentStreak: 10},
    {shopInventory: ['ufo_gold']}, {shopEquipped: {ufo_skin: 'ufo_gold'}},
    {profileTitle: 'Campeón de temporada'},
    {settings: {habitCoins: 500, hack: true}},
    {habitMutationVersion: 900}, {completedHabits: 100},
    {serverStreakDays: 100}, {dailyRewardClaimed: true},
  ]) {
    await assertFails(updateDoc(ref(db, 'users/alice'), forged));
  }
});

test('beta: estadísticas públicas no se falsifican, aunque el UID sea propio', async () => {
  await seed();
  const db = as('alice');
  const published = {
    name: 'Alice', username: 'alice', xp: 0, currentXp: 0,
    level: 1, completedHabits: 0, nextLevelXp: 1000,
    currentStreak: 0, streakDays: 0, nextAchievementProgress: 0,
    nextAchievementTitle: '', settings: {},
    healthyEquipped: {}, profileBanner: 'Amanecer',
  };
  await assertSucceeds(setDoc(ref(db, 'public_profiles/alice'), published));
  await assertFails(updateDoc(ref(db, 'public_profiles/alice'), {
    level: 99, currentXp: 9999,
  }));
  await assertFails(updateDoc(ref(db, 'public_profiles/alice'), {
    completedHabits: 999,
  }));
  await assertFails(updateDoc(ref(db, 'public_profiles/alice'), {
    healthyEquipped: {cabeza: 'leaf_crown'},
  }));
  await assertFails(updateDoc(ref(db, 'public_profiles/alice'), {
    title: 'Campeón de temporada',
  }));
  await assertFails(updateDoc(ref(as('bob'), 'public_profiles/alice'),
    {name: 'suplantación'}));
});

test('beta: el expositor del servidor respeta visibilidad y es inmutable', async () => {
  await seed('alice');
  await seed('bob');
  await env.withSecurityRulesDisabled(async (admin) => {
    const db = admin.firestore();
    await setDoc(ref(db, 'public_profiles/alice'), {
      name: 'Alice', username: 'alice', xp: 0,
      settings: {visibilidadLogros: 'Solo yo'},
    });
    await setDoc(ref(db, 'public_profiles/alice/achievement_shelf/current'), {
      badgeIds: ['primer_paso'],
    });
  });
  const shelf = 'public_profiles/alice/achievement_shelf/current';
  await assertSucceeds(getDoc(ref(as('alice'), shelf)));
  await assertFails(getDoc(ref(as('bob'), shelf)));
  await assertFails(getDoc(ref(env.unauthenticatedContext().firestore(), shelf)));
  await assertFails(setDoc(ref(as('alice'), shelf), {badgeIds: ['nivel_5']}));
  await assertFails(deleteDoc(ref(as('alice'), shelf)));
  await assertFails(updateDoc(ref(as('alice'), shelf), {
    badgeIds: ['nivel_99'],
  }));
  // La excepción de lectura es únicamente para el documento current.
  await env.withSecurityRulesDisabled(async (admin) => {
    await setDoc(ref(admin.firestore(),
      'public_profiles/alice/achievement_shelf/privado'), {
      badgeIds: ['insignia_interna'],
    });
  });
  await assertFails(getDoc(ref(as('alice'),
    'public_profiles/alice/achievement_shelf/privado')));
  await assertFails(getDoc(ref(as('bob'),
    'public_profiles/alice/achievement_shelf/privado')));

  await env.withSecurityRulesDisabled(async (admin) => {
    await updateDoc(ref(admin.firestore(), 'public_profiles/alice'), {
      'settings.visibilidadLogros': 'Todos',
    });
  });
  await assertSucceeds(getDoc(ref(as('bob'), shelf)));
  await env.withSecurityRulesDisabled(async (admin) => {
    await updateDoc(ref(admin.firestore(), 'public_profiles/alice'), {
      'settings.visibilidadLogros': 'Solo amigos',
    });
  });
  await assertFails(getDoc(ref(as('bob'), shelf)));
  await env.withSecurityRulesDisabled(async (admin) => {
    const db = admin.firestore();
    await setDoc(ref(db, 'users/alice/friends/bob'), {createdAt: new Date()});
    await setDoc(ref(db, 'users/bob/friends/alice'), {createdAt: new Date()});
  });
  await assertSucceeds(getDoc(ref(as('bob'), shelf)));

  // Una relación unilateral no puede habilitar logros privados.
  await env.withSecurityRulesDisabled(async (admin) => {
    await deleteDoc(ref(admin.firestore(), 'users/bob/friends/alice'));
  });
  await assertFails(getDoc(ref(as('bob'), shelf)));

  // Tras una revocación, ni una amistad recíproca da acceso.
  await env.withSecurityRulesDisabled(async (admin) => {
    const db = admin.firestore();
    await setDoc(ref(db, 'users/bob/friends/alice'), {
      createdAt: new Date(),
    });
    await updateDoc(ref(db, 'public_profiles/alice'), {
      'settings.visibilidadLogros': 'Solo yo',
    });
  });
  await assertFails(getDoc(ref(as('bob'), shelf)));
  await assertSucceeds(getDoc(ref(as('alice'), shelf)));
  await assertFails(setDoc(ref(as('bob'), shelf), {
    badgeIds: ['xp_1000'],
  }));
});

test('beta: registros, logros y constancias requieren Admin SDK', async () => {
  await seed();
  const db = as('alice');
  for (const path of [
    'users/alice/user_habits/hidr_001',
    'users/alice/user_habits/hidr_001/attempts/falso',
    'users/alice/achievements/leyenda',
    'users/alice/daily_streak_days/2026-11-27',
    'users/alice/mental_daily_rewards/2026-12-01_sudoku',
    'users/alice/mental_daily_rewards/2026-12-01_sopa',
    'users/alice/shop_purchase_operations/operation123456789',
    'users/alice/registration_operations/operation123456789',
    'system/challenge_attestations/users/alice/challenges/bonus',
  ]) {
    await assertFails(setDoc(ref(db, path), {
      status: 'completed', xpEarned: 9000, verified: true,
    }));
  }
  await assertFails(getDoc(ref(db,
    'system/challenge_attestations/users/alice/challenges/bonus')));
});

test('beta: recibos de fotografías no son legibles ni editables por clientes', async () => {
  await seed('alice');
  await seed('bob');
  const op = 'foto_privada_operacion_123456';
  const reservation = `users/alice/habit_evidence_reservations/${op}`;
  const assessment = `users/alice/habit_evidence_assessments/${op}`;
  const daily = 'users/alice/habit_evidence_daily_limits/2026-12-01';
  const vision = 'users/alice/habit_evidence_vision_limits/2026-12-01';
  const receipt = `users/alice/registration_operations/${op}`;
  const paths = [reservation, assessment, daily, vision, receipt];
  await env.withSecurityRulesDisabled(async (admin) => {
    for (const path of paths) {
      await setDoc(ref(admin.firestore(), path), {
        status: 'uploaded', verified: false, count: 1,
        operationId: op, storagePath: 'habit-evidence/alice/intento/' + op,
      });
    }
  });
  for (const path of paths) {
    // Ni el propietario puede fabricar una foto, su veredicto o su cuota.
    for (const uid of ['alice', 'bob']) {
      const db = as(uid);
      await assertFails(getDoc(ref(db, path)));
      await assertFails(setDoc(ref(db, path), {
        status: 'attached', verified: true, count: 0,
      }));
      await assertFails(updateDoc(ref(db, path), {
        verified: true, count: 0, status: 'attached',
      }));
      await assertFails(deleteDoc(ref(db, path)));
    }
    await assertFails(getDoc(ref(
      env.unauthenticatedContext().firestore(), path)));
  }
});

test('beta: colección system es privada salvo el catálogo público explícito', async () => {
  await env.withSecurityRulesDisabled(async (admin) => {
    await setDoc(ref(admin.firestore(), 'system/catalog'), {version: 1});
    await setDoc(ref(admin.firestore(), 'system/internal_secrets'),
      {token: 'NUNCA'});
  });
  await assertSucceeds(getDoc(ref(as('alice'), 'system/catalog')));
  await assertFails(getDoc(ref(as('alice'), 'system/internal_secrets')));
  await assertFails(updateDoc(ref(as('alice'), 'system/catalog'),
    {version: 999}));
  await assertFails(getDoc(ref(env.unauthenticatedContext().firestore(),
    'system/catalog')));
});

test('beta: conversaciones propias privadas y editables sin abrir otros datos', async () => {
  await seed();
  const session = 'users/alice/healthy_chats/session1';
  const message = session + '/messages/message1';
  await assertSucceeds(setDoc(ref(as('alice'), session), {
    title: 'Mi chat', updatedAt: serverTimestamp(),
  }));
  await assertSucceeds(setDoc(ref(as('alice'), message), {
    text: 'Hola', isUser: true, createdAt: serverTimestamp(),
  }));
  await assertSucceeds(getDoc(ref(as('alice'), message)));
  await assertFails(getDoc(ref(as('bob'), message)));
  await assertFails(deleteDoc(ref(as('bob'), session)));
});

test('beta: nadie crea evidencias verificadas ni imágenes temporales arbitrarias', async () => {
  await seed();
  const db = as('alice');
  await assertFails(setDoc(ref(db,
    'users/alice/temporary_habit_evidence/image1'), {
    userId: 'alice', imageBase64: 'AAA', expiresAt: new Date(),
  }));
  await assertFails(setDoc(ref(db,
    'public_profiles/alice/activity_events/level_99'), {
    xp: 9000, createdAt: serverTimestamp(), kind: 'level_up',
  }));
});

test('beta: buzón privado admite mensajes legítimos sin suplantación', async () => {
  await seed();
  const path = 'users/alice/feedback/ticket1';
  await assertSucceeds(setDoc(ref(as('alice'), path), {
    type: 'Duda', message: 'No sé dónde ver mis hábitos.',
    status: 'pending', createdAt: serverTimestamp(),
  }));
  await assertSucceeds(getDoc(ref(as('alice'), path)));
  await assertFails(getDoc(ref(as('bob'), path)));
  await assertFails(updateDoc(ref(as('alice'), path), {status: 'resolved'}));
  await assertFails(deleteDoc(ref(as('alice'), path)));
  await assertFails(setDoc(ref(as('bob'), 'users/alice/feedback/ticket2'), {
    type: 'Error', message: 'Intenta suplantar comentario ajeno.',
    status: 'pending', createdAt: serverTimestamp(),
  }));
  await assertFails(setDoc(ref(as('alice'), 'users/alice/feedback/forged'), {
    type: 'Duda', message: 'Marcar como resuelto sin operador.',
    status: 'resolved', createdAt: serverTimestamp(),
  }));
  await assertFails(setDoc(ref(as('alice'), 'users/alice/feedback/spam'), {
    type: 'Duda', message: 'Corto', status: 'pending',
    createdAt: serverTimestamp(),
  }));
});

test('beta: guardar intereses y dificultad no concede XP', async () => {
  await seed();
  await assertSucceeds(updateDoc(ref(as('alice'), 'users/alice'), {
    'settings.categoriasInteres': ['Hidratación', 'Bienestar'],
    'settings.dificultad': 'Fácil',
    'settings.interesesConfigurados': true,
  }));
  await assertFails(updateDoc(ref(as('alice'), 'users/alice'), {
    'settings.isAdmin': true,
  }));
});
