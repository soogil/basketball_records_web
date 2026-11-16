const STATE_PATH = 'appState/currentSeason';

function currentYear(now = new Date()) {
  return Number(new Intl.DateTimeFormat('en', {
    year: 'numeric', timeZone: 'Asia/Seoul',
  }).format(now));
}

function previousSeason(now = new Date()) {
  return String(currentYear(now) - 1);
}

// Keep this protocol in sync with lib/core/api/season_archive.dart.
// Each player's backups, reset, and progress marker commit together.
async function archiveSeason(db, seasonName, { now = new Date(), log = () => {} } = {}) {
  const year = Number(seasonName);
  if (!/^\d{4}$/.test(seasonName) || year >= currentYear(now)) {
    throw new Error('Specify a finished season year.');
  }
  const root = db.collection('seasons').doc(seasonName);
  const stateRef = db.doc(STATE_PATH);
  const oldBackups = await Promise.all([
    root.collection('players').limit(1).get(),
    root.collection('playerRecords').limit(1).get(),
  ]);
  const started = await db.runTransaction(async (tx) => {
    const season = await tx.get(root);
    const state = await tx.get(stateRef);
    const status = season.data()?.archiveStatus;
    if (status === 'complete') return false;
    if (status !== 'running' && (season.exists || oldBackups.some((s) => !s.empty))) {
      throw new Error('Existing season backup is preserved; refusing to overwrite it.');
    }
    const active = state.data();
    if (active?.archivingSeason != null && active.archivingSeason !== seasonName) {
      throw new Error('Another season archive is running.');
    }
    if ((active?.year != null && active.year !== seasonName) ||
        (active?.year == null && year !== currentYear(now) - 1)) {
      throw new Error('The active data does not belong to the requested season.');
    }
    tx.set(root, { year: seasonName, archiveStatus: 'running' }, { merge: true });
    tx.set(stateRef, { year: seasonName, archivingSeason: seasonName }, { merge: true });
    return true;
  });
  if (!started) return { skipped: true };

  const snapshots = await Promise.all([
    db.collection('players').get(), db.collection('playerRecords').get(),
  ]);
  const ids = new Set(snapshots.flatMap((snapshot) => snapshot.docs.map((doc) => doc.id)));
  for (const id of ids) {
    await db.runTransaction(async (tx) => {
      const markerRef = root.collection('archiveProgress').doc(id);
      const playerRef = db.collection('players').doc(id);
      const recordsRef = db.collection('playerRecords').doc(id);
      const state = await tx.get(stateRef);
      const marker = await tx.get(markerRef);
      if (marker.exists) return;
      if (state.data()?.archivingSeason !== seasonName) throw new Error('Archive state changed.');
      const player = await tx.get(playerRef);
      const records = await tx.get(recordsRef);
      if ((records.data()?.records ?? []).some((record) =>
        typeof record.date !== 'string' || !record.date.startsWith(`${seasonName}-`))) {
        throw new Error(`Other-season records found for ${id}; archive stopped.`);
      }
      if (player.exists) {
        tx.set(root.collection('players').doc(id), player.data());
        tx.update(playerRef, {
          totalScore: 0, attendanceScore: 0, winScore: 0,
          seasonTotalGames: 0, seasonTotalWins: 0, scoreAchieved: false,
        });
      }
      if (records.exists) {
        tx.set(root.collection('playerRecords').doc(id), records.data());
        tx.set(recordsRef, { records: [] }, { merge: true });
      }
      tx.set(markerRef, { complete: true });
    });
    log(`[archiveSeason] completed player ${id}`);
  }

  await db.runTransaction(async (tx) => {
    const season = await tx.get(root);
    const state = await tx.get(stateRef);
    if (season.data()?.archiveStatus === 'complete') return;
    if (state.data()?.archivingSeason !== seasonName) throw new Error('Archive state changed.');
    tx.update(root, { archiveStatus: 'complete', archivedAt: now.toISOString() });
    tx.update(stateRef, { year: String(year + 1), archivingSeason: null });
  });
  return { skipped: false, players: ids.size };
}

// Index legacy subcollections without touching their saved contents.
async function repairSeasonIndex(db) {
  const references = await db.collection('seasons').listDocuments();
  let repaired = 0;
  for (const root of references) {
    if (!/^\d{4}$/.test(root.id)) continue;
    const created = await db.runTransaction(async (tx) => {
      if ((await tx.get(root)).exists) return false;
      tx.set(root, { year: root.id, archiveStatus: 'legacy' });
      return true;
    });
    if (created) repaired++;
  }
  return repaired;
}

async function main() {
  const admin = require('firebase-admin');
  const credentials = JSON.parse(process.env.FIREBASE_CREDENTIALS);
  admin.initializeApp({ credential: admin.credential.cert(credentials) });
  const db = admin.firestore();
  if (process.argv.includes('--repair-season-index')) {
    console.log(`[archiveSeason] indexed ${await repairSeasonIndex(db)} legacy seasons`);
    return;
  }
  const option = process.argv.indexOf('--season');
  const season = (option >= 0 ? process.argv[option + 1] : process.env.ARCHIVE_SEASON) ||
    (process.env.GITHUB_EVENT_NAME === 'schedule' ? previousSeason() : null);
  if (!season) throw new Error('Specify --season YYYY or ARCHIVE_SEASON for a manual run.');
  console.log(`[archiveSeason] ${season}:`, await archiveSeason(db, season, { log: console.log }));
}

module.exports = { archiveSeason, repairSeasonIndex, previousSeason };
if (require.main === module) main().catch((error) => { console.error(error); process.exitCode = 1; });
