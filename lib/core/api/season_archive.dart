import 'package:cloud_firestore/cloud_firestore.dart';

const seasonStatePath = 'appState/currentSeason';

/// 선수 단위로 백업·초기화·완료 표시를 함께 커밋하므로 중단 후 재개 가능하다.
/// functions/archive_season.js도 같은 문서와 상태 규약을 사용한다.
class SeasonArchive {
  SeasonArchive(this._firestore, {required DateTime Function() now})
      : _now = now;

  final FirebaseFirestore _firestore;
  final DateTime Function() _now;

  Future<void> run(String seasonName) async {
    final year = int.tryParse(seasonName);
    if (!RegExp(r'^\d{4}$').hasMatch(seasonName) ||
        year == null ||
        year >= _now().year) {
      throw ArgumentError('종료된 시즌 연도를 지정하세요.');
    }
    final root = _firestore.collection('seasons').doc(seasonName);
    final stateRef = _firestore.doc(seasonStatePath);
    final oldBackups = await Future.wait([
      root.collection('players').limit(1).get(),
      root.collection('playerRecords').limit(1).get(),
    ]);
    final started = await _firestore.runTransaction((transaction) async {
      final season = await transaction.get(root);
      final state = await transaction.get(stateRef);
      final status = season.data()?['archiveStatus'];
      if (status == 'complete') return false;
      if (status != 'running' &&
          (season.exists || oldBackups.any((s) => s.docs.isNotEmpty))) {
        throw StateError('기존 시즌 백업이 있어 덮어쓰지 않습니다.');
      }
      final active = state.data();
      if (active?['archivingSeason'] != null &&
          active!['archivingSeason'] != seasonName) {
        throw StateError('다른 시즌을 마감 중입니다.');
      }
      if ((active?['year'] != null && active!['year'] != seasonName) ||
          (active?['year'] == null && year != _now().year - 1)) {
        throw StateError('현재 데이터의 시즌과 마감 대상이 다릅니다.');
      }
      transaction.set(
          root,
          {
            'year': seasonName,
            'archiveStatus': 'running',
          },
          SetOptions(merge: true));
      transaction.set(
          stateRef,
          {
            'year': seasonName,
            'archivingSeason': seasonName,
          },
          SetOptions(merge: true));
      return true;
    });
    if (!started) return;

    final snapshots = await Future.wait([
      _firestore.collection('players').get(),
      _firestore.collection('playerRecords').get(),
    ]);
    final ids = {
      for (final snapshot in snapshots)
        for (final doc in snapshot.docs) doc.id
    };
    for (final id in ids) {
      await _firestore.runTransaction((transaction) async {
        final markerRef = root.collection('archiveProgress').doc(id);
        final playerRef = _firestore.collection('players').doc(id);
        final recordsRef = _firestore.collection('playerRecords').doc(id);
        final state = await transaction.get(stateRef);
        final marker = await transaction.get(markerRef);
        if (marker.exists) return;
        if (state.data()?['archivingSeason'] != seasonName) {
          throw StateError('시즌 마감 상태가 변경되었습니다.');
        }
        final player = await transaction.get(playerRef);
        final records = await transaction.get(recordsRef);
        final entries = records.data()?['records'] as List? ?? [];
        if (entries.any((record) =>
            !(record['date'] as String).startsWith('$seasonName-'))) {
          throw StateError('다른 시즌 기록이 포함되어 마감을 중단합니다: $id');
        }
        if (player.exists) {
          transaction.set(root.collection('players').doc(id), player.data()!);
          transaction.update(playerRef, {
            'totalScore': 0,
            'attendanceScore': 0,
            'winScore': 0,
            'seasonTotalGames': 0,
            'seasonTotalWins': 0.0,
            'scoreAchieved': false,
          });
        }
        if (records.exists) {
          transaction.set(
              root.collection('playerRecords').doc(id), records.data()!);
          transaction.set(recordsRef, {'records': []}, SetOptions(merge: true));
        }
        transaction.set(markerRef, {'complete': true});
      });
    }

    await _firestore.runTransaction((transaction) async {
      final season = await transaction.get(root);
      final state = await transaction.get(stateRef);
      if (season.data()?['archiveStatus'] == 'complete') return;
      if (state.data()?['archivingSeason'] != seasonName) {
        throw StateError('시즌 마감 상태가 변경되었습니다.');
      }
      transaction.update(root, {
        'archiveStatus': 'complete',
        'archivedAt': FieldValue.serverTimestamp(),
      });
      transaction
          .update(stateRef, {'year': '${year + 1}', 'archivingSeason': null});
    });
  }
}
