const test = require('node:test');
const assert = require('node:assert/strict');
const { archiveSeason, repairSeasonIndex, previousSeason } = require('../archive_season');

// The transaction double commits a private copy only after its callback succeeds.
class Database {
  constructor() { this.docs = new Map(); this.commits = 0; this.failAt = null; }
  doc(path) { return new Reference(this, path); }
  collection(path) { return new Collection(this, path); }
  async runTransaction(callback) {
    const copy = new Map([...this.docs].map(([key, value]) => [key, structuredClone(value)]));
    let wrote = false;
    const tx = {
      get: async (ref) => { assert.equal(wrote, false, 'all reads must precede writes'); return ref.snapshot(copy); },
      set: (ref, data, options) => {
        wrote = true;
        copy.set(ref.path, options?.merge ? { ...copy.get(ref.path), ...structuredClone(data) } : structuredClone(data));
      },
      update: (ref, data) => {
        wrote = true;
        assert(copy.has(ref.path));
        copy.set(ref.path, { ...copy.get(ref.path), ...structuredClone(data) });
      },
    };
    const result = await callback(tx);
    if (++this.commits === this.failAt) throw new Error('injected commit failure');
    this.docs = copy;
    return result;
  }
}
class Reference {
  constructor(db, path) { this.db = db; this.path = path; this.id = path.split('/').at(-1); }
  collection(name) { return this.db.collection(`${this.path}/${name}`); }
  snapshot(docs = this.db.docs) {
    return { id: this.id, exists: docs.has(this.path), data: () => structuredClone(docs.get(this.path)) };
  }
}
class Collection {
  constructor(db, path, count = Infinity) { this.db = db; this.path = path; this.count = count; }
  doc(id) { return this.db.doc(`${this.path}/${id}`); }
  limit(count) { return new Collection(this.db, this.path, count); }
  async get() {
    const prefix = `${this.path}/`;
    const docs = [...this.db.docs.keys()].filter((path) =>
      path.startsWith(prefix) && !path.slice(prefix.length).includes('/'))
      .slice(0, this.count).map((path) => this.db.doc(path).snapshot());
    return { docs, empty: docs.length === 0 };
  }
  async listDocuments() {
    const prefix = `${this.path}/`;
    const ids = new Set([...this.db.docs.keys()].filter((path) => path.startsWith(prefix))
      .map((path) => path.slice(prefix.length).split('/')[0]));
    return [...ids].map((id) => this.doc(id));
  }
}
const now = new Date('2025-12-31T15:00:00Z'); // 2026-01-01 KST
function seed(db, id, score) {
  db.docs.set(`players/${id}`, { name: id, totalScore: score, accumulatedScore: 1000, status: 'active' });
  db.docs.set(`playerRecords/${id}`, { records: [{ date: '2025-12-01', attendanceScore: score }] });
}

test('KST year boundary and delayed/manual executions choose the previous season', () => {
  assert.equal(previousSeason(now), '2025');
  assert.equal(previousSeason(new Date('2026-01-01T01:00:00Z')), '2025');
});
test('backup is discoverable, resets seasonal fields, and preserves accumulated score', async () => {
  const db = new Database(); seed(db, 'p1', 100);
  await archiveSeason(db, '2025', { now });
  assert.equal(db.docs.get('seasons/2025').archiveStatus, 'complete');
  assert.equal(db.docs.get('seasons/2025/players/p1').totalScore, 100);
  assert.equal(db.docs.get('players/p1').totalScore, 0);
  assert.equal(db.docs.get('players/p1').accumulatedScore, 1000);
  assert.deepEqual(db.docs.get('playerRecords/p1').records, []);
  assert.deepEqual(db.docs.get('appState/currentSeason'), { year: '2026', archivingSeason: null });
});
test('a completed archive never overwrites its backup or the next season', async () => {
  const db = new Database(); seed(db, 'p1', 100);
  await archiveSeason(db, '2025', { now });
  db.docs.get('players/p1').totalScore = 25;
  const result = await archiveSeason(db, '2025', { now });
  assert.equal(result.skipped, true);
  assert.equal(db.docs.get('seasons/2025/players/p1').totalScore, 100);
  assert.equal(db.docs.get('players/p1').totalScore, 25);
});
test('failed player transaction rolls back; retry resumes without touching completed backups', async () => {
  const db = new Database(); seed(db, 'p1', 100); seed(db, 'p2', 200);
  db.failAt = 3;
  await assert.rejects(archiveSeason(db, '2025', { now }), /injected/);
  assert.equal(db.docs.get('seasons/2025/players/p1').totalScore, 100);
  assert.equal(db.docs.get('players/p2').totalScore, 200);
  assert.equal(db.docs.has('seasons/2025/players/p2'), false);
  assert.equal(db.docs.get('appState/currentSeason').archivingSeason, '2025');
  db.failAt = null;
  await archiveSeason(db, '2025', { now });
  assert.equal(db.docs.get('seasons/2025/players/p1').totalScore, 100);
  assert.equal(db.docs.get('seasons/2025/players/p2').totalScore, 200);
  assert.equal(db.docs.get('seasons/2025').archiveStatus, 'complete');
});
test('legacy backups cannot be overwritten and can be indexed without changing their data', async () => {
  const db = new Database(); seed(db, 'p1', 100);
  db.docs.set('seasons/2025/players/p1', { totalScore: 777 });
  await assert.rejects(archiveSeason(db, '2025', { now }), /Existing season backup/);
  assert.equal(db.docs.get('players/p1').totalScore, 100);
  assert.equal(await repairSeasonIndex(db), 1);
  assert.equal(await repairSeasonIndex(db), 0);
  assert.equal(db.docs.get('seasons/2025').archiveStatus, 'legacy');
  assert.equal(db.docs.get('seasons/2025/players/p1').totalScore, 777);
});
test('current/future years, another active season, and mixed-year records are rejected', async () => {
  const db = new Database(); seed(db, 'p1', 100);
  await assert.rejects(archiveSeason(db, '2026', { now }), /finished season/);
  db.docs.set('appState/currentSeason', { year: '2026' });
  await assert.rejects(archiveSeason(db, '2025', { now }), /active data/);
  db.docs.delete('appState/currentSeason');
  db.docs.get('playerRecords/p1').records[0].date = '2026-01-01';
  await assert.rejects(archiveSeason(db, '2025', { now }), /Other-season/);
  assert.equal(db.docs.get('players/p1').totalScore, 100);
  assert.equal(db.docs.has('seasons/2025/players/p1'), false);
});
