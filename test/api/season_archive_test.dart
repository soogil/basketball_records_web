import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iggys_point/core/api/firestore_api.dart';
import 'package:iggys_point/core/api/season_archive.dart';
import 'package:iggys_point/models/player_model.dart';

Future<void> seed(FakeFirebaseFirestore db, String id, int score) async {
  await db.collection('players').doc(id).set({
    'name': id,
    'totalScore': score,
    'attendanceScore': score,
    'winScore': 0,
    'seasonTotalGames': 1,
    'seasonTotalWins': 0.5,
    'accumulatedScore': 1000 + score,
    'scoreAchieved': false,
    'status': 'active',
  });
  await db.collection('playerRecords').doc(id).set({
    'records': [
      {
        'date': '2025-12-01',
        'attendanceScore': score,
        'winScore': 0,
        'winningGames': 0.5,
        'totalGames': 1
      }
    ],
  });
}

class InterruptibleFirestore extends FakeFirebaseFirestore {
  int calls = 0;
  int? failAt;

  @override
  Future<T> runTransaction<T>(TransactionHandler<T> transactionHandler,
      {Duration timeout = const Duration(seconds: 30), int maxAttempts = 5}) {
    if (++calls == failAt) throw StateError('injected interruption');
    return super.runTransaction(transactionHandler,
        timeout: timeout, maxAttempts: maxAttempts);
  }
}

void main() {
  late FakeFirebaseFirestore db;
  late FireStoreApi api;
  setUp(() {
    db = FakeFirebaseFirestore();
    api = FireStoreApi(db, now: () => DateTime(2026, 6, 1));
  });

  test('백업한 시즌을 조회할 수 있고 재실행은 다음 시즌 데이터를 초기화하지 않는다', () async {
    await seed(db, 'p1', 100);
    await api.archiveAndResetSeason('2025');
    expect(await api.getSeasons(), ['2025']);
    expect((await db.doc(seasonStatePath).get()).data()!['year'], '2026');
    await db.collection('players').doc('p1').update({'totalScore': 25});
    await api.archiveAndResetSeason('2025');
    expect(
        (await db.collection('players').doc('p1').get()).data()!['totalScore'],
        25);
    expect(
        (await api.getPlayersFromYear('2025')).docs.single.data()['totalScore'],
        100);
  });

  test('선수 단위 완료 지점부터 중단된 백업을 재개한다', () async {
    final interrupted = InterruptibleFirestore();
    final service = FireStoreApi(interrupted, now: () => DateTime(2026, 1, 1));
    await seed(interrupted, 'p1', 100);
    await seed(interrupted, 'p2', 200);
    interrupted.failAt = 3;
    await expectLater(service.archiveAndResetSeason('2025'), throwsStateError);
    expect(
        (await interrupted.doc(seasonStatePath).get())
            .data()!['archivingSeason'],
        '2025');
    expect((await service.getPlayersFromYear('2025')).docs, hasLength(1));
    interrupted.failAt = null;
    await service.archiveAndResetSeason('2025');
    final backups = (await service.getPlayersFromYear('2025')).docs;
    expect(backups.map((doc) => doc.data()['totalScore']),
        containsAll([100, 200]));
    expect(
        (await interrupted.doc('seasons/2025').get()).data()!['archiveStatus'],
        'complete');
  });

  test('부모 없는 과거 백업도 발견하고 덮어쓰기는 거부한다', () async {
    await seed(db, 'p1', 100);
    await db.doc('seasons/2025/players/p1').set({'totalScore': 777});
    expect(await api.getSeasons(), ['2025']);
    await expectLater(api.archiveAndResetSeason('2025'), throwsStateError);
    expect(
        (await db.doc('seasons/2025/players/p1').get()).data()!['totalScore'],
        777);
    expect((await db.doc('players/p1').get()).data()!['totalScore'], 100);
  });

  test('미래 시즌이나 현재 데이터와 다른 시즌은 마감하지 않는다', () async {
    await expectLater(api.archiveAndResetSeason('2026'), throwsArgumentError);
    await db.doc(seasonStatePath).set({'year': '2026'});
    await expectLater(api.archiveAndResetSeason('2025'), throwsStateError);
  });

  test('마감 중에는 현재 선수 추가·삭제·휴면·복구와 기록 변경을 거부한다', () async {
    await seed(db, 'p1', 100);
    await db
        .doc(seasonStatePath)
        .set({'year': '2025', 'archivingSeason': '2025'});
    final operations = <Future<void> Function()>[
      () => api.addPlayer('new'),
      () => api.removePlayer('p1'),
      () => api.archivePlayer('p1'),
      () => api.restorePlayer('p1'),
      () => api.updatePlayerRecords('2026-06-01', [
            const PlayerRecordInput(
                playerId: 'p1', playerName: 'p1', attendanceScore: 15)
          ]),
      () => api.removeRecordFromDate('2026-06-01'),
    ];
    for (final operation in operations) {
      await expectLater(operation(), throwsStateError);
    }
    expect((await db.doc('players/p1').get()).data()!['totalScore'], 100);
  });

  test('지난 시즌·미래·존재하지 않는 날짜를 기록에 쓸 수 없다', () async {
    for (final date in ['2025-12-01', '2026-06-02', '2026-02-30']) {
      await expectLater(api.updatePlayerRecords(date, []), throwsStateError);
      await expectLater(api.removeRecordFromDate(date), throwsStateError);
    }
  });

  test('소수 승리를 보존하고 신규 날짜 저장은 기존 실기록 교체를 거부한다', () async {
    await seed(db, 'p1', 100);
    const input = PlayerRecordInput(
        playerId: 'p1',
        playerName: 'p1',
        attendanceScore: 15,
        totalGames: 3,
        winGames: 1.5);
    await api.updatePlayerRecords('2026-06-01', [input], requireNewDate: true);
    expect((await db.doc('players/p1').get()).data()!['seasonTotalWins'], 2);
    await expectLater(
        api.updatePlayerRecords('2026-06-01', [input], requireNewDate: true),
        throwsStateError);
    expect((await db.doc('players/p1').get()).data()!['totalScore'], 115);
  });
}
