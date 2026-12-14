import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/core/api/season_archive.dart';
import 'package:iggys_point/core/config/season_rules.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/models/record_model.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'firestore_api.g.dart';

class FireStoreApi {
  FireStoreApi(this._firestore, {DateTime Function()? now})
      : _now = now ?? koreaNow;

  final FirebaseFirestore _firestore;
  final DateTime Function() _now;

  Future<void> _requireWritableSeason(Transaction transaction) async {
    final state = await transaction.get(_firestore.doc(seasonStatePath));
    final data = state.data();
    if (data?['archivingSeason'] != null) {
      throw StateError('시즌 마감 중입니다. 완료 후 다시 시도하세요.');
    }
    if (data?['year'] != null && data!['year'] != _now().year.toString()) {
      throw StateError('시즌 마감 처리 후 기록을 변경할 수 있습니다.');
    }
  }

  void _validateRecordDate(String date) {
    final parsed = DateTime.tryParse(date);
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    if (parsed == null ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
        parsed.year != now.year ||
        parsed.toIso8601String().substring(0, 10) != date ||
        parsed.isAfter(today)) {
      throw StateError('현재 시즌의 오늘 이전 날짜만 변경할 수 있습니다.');
    }
  }

  // ─────────────────────────────────────────────
  // 선수 조회
  // ─────────────────────────────────────────────

  Future<QuerySnapshot<Map<String, dynamic>>> getPlayers() async {
    return _firestore.collection('players').get();
  }

  Future<QuerySnapshot<Map<String, dynamic>>> getPlayersFromYear(
      String year) async {
    return _firestore
        .collection('seasons')
        .doc(year)
        .collection('players')
        .get();
  }

  Future<List<String>> getSeasons() async {
    final snapshot = await _firestore.collection('seasons').get();
    final seasons = snapshot.docs
        .where((doc) =>
            RegExp(r'^\d{4}$').hasMatch(doc.id) &&
            doc.data()['archiveStatus'] != 'running')
        .map((doc) => doc.id)
        .toSet();
    // 초기 버전은 부모 문서 없이 하위 컬렉션만 백업했다.
    // 2024년부터 운영된 기존 기록도 쓰기 작업 없이 메뉴에서 발견한다.
    await Future.wait([
      for (var year = 2024; year < _now().year; year++)
        if (!snapshot.docs.any((doc) => doc.id == '$year'))
          Future<void>(() async {
            final root = _firestore.collection('seasons').doc('$year');
            final children = await Future.wait([
              root.collection('players').limit(1).get(),
              root.collection('playerRecords').limit(1).get(),
            ]);
            if (children.any((child) => child.docs.isNotEmpty)) {
              seasons.add('$year');
            }
          }),
    ]);
    return seasons.toList()..sort((a, b) => b.compareTo(a));
  }

  // ─────────────────────────────────────────────
  // 선수 추가 / 삭제 / 상태 변경
  // ─────────────────────────────────────────────

  Future<void> addPlayer(String name) async {
    // 동일 이름 중복 체크 (활성/휴면 포함)
    final existing = await _firestore
        .collection('players')
        .where('name', isEqualTo: name)
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      final status = existing.docs.first.data()['status'] ?? 'active';
      final hint = status == 'inactive' ? ' (현재 휴면 상태)' : '';
      throw Exception('이미 등록된 선수입니다: $name$hint');
    }

    final playerRef = _firestore.collection('players').doc();
    final recordsRef = _firestore.collection('playerRecords').doc(playerRef.id);

    final player = PlayerModel(
      id: playerRef.id,
      name: name,
      totalScore: 0,
      attendanceScore: 0,
      accumulatedScore: 0,
      winScore: 0,
      seasonTotalGames: 0,
      seasonTotalWins: 0.0,
      scoreAchieved: false,
      status: 'active',
    );

    await _firestore.runTransaction((transaction) async {
      await _requireWritableSeason(transaction);
      transaction.set(playerRef, player.toJson());
      transaction.set(recordsRef, {'records': []});
    });
  }

  /// 선수 완전 삭제 (복구 불가)
  Future<void> removePlayer(String playerId) async {
    await _firestore.runTransaction((transaction) async {
      await _requireWritableSeason(transaction);
      transaction.delete(_firestore.collection('players').doc(playerId));
      transaction.delete(_firestore.collection('playerRecords').doc(playerId));
    });
  }

  /// 선수 비활성화 (휴면) - status: inactive
  Future<void> archivePlayer(String playerId) async {
    await _setPlayerStatus(playerId, 'inactive');
  }

  /// 비활성 선수 복구 - status: active
  Future<void> restorePlayer(String playerId) async {
    await _setPlayerStatus(playerId, 'active');
  }

  Future<void> _setPlayerStatus(String playerId, String status) async {
    await _firestore.runTransaction((transaction) async {
      await _requireWritableSeason(transaction);
      transaction.update(
          _firestore.collection('players').doc(playerId), {'status': status});
    });
  }

  // ─────────────────────────────────────────────
  // 기록 조회
  // ─────────────────────────────────────────────

  Future<List> getPlayerRecords(String playerId) async {
    final doc =
        await _firestore.collection('playerRecords').doc(playerId).get();
    if (!doc.exists) return [];
    final data = doc.data();
    if (data == null || !data.containsKey('records')) return [];
    return data['records'];
  }

  Future<List> getPlayerRecordsFromYear(String year, String playerId) async {
    final doc = await _firestore
        .collection('seasons')
        .doc(year)
        .collection('playerRecords')
        .doc(playerId)
        .get();
    if (!doc.exists) return [];
    final data = doc.data();
    if (data == null || !data.containsKey('records')) return [];
    return data['records'];
  }

  // ─────────────────────────────────────────────
  // 기록 저장 / 삭제
  // ─────────────────────────────────────────────

  /// 현재 점수와 기록을 함께 읽고, 기존 기록과의 차이만 원자적으로 반영한다.
  Future<void> updatePlayerRecords(
    String recordDate,
    List<PlayerRecordInput> playerInputs, {
    bool requireNewDate = false,
  }) async {
    _validateRecordDate(recordDate);
    for (final input in playerInputs) {
      input.validate();
    }
    if (playerInputs.isEmpty) return;
    if (playerInputs.map((input) => input.playerId).toSet().length !=
        playerInputs.length) {
      throw ArgumentError('동일 선수의 기록이 중복 입력되었습니다.');
    }

    // 트랜잭션 재시도 중 화면 입력이 바뀌어도 동일한 값으로 저장한다.
    final newRecords = [
      for (final input in playerInputs)
        RecordModel(
          date: recordDate,
          attendanceScore: input.attendanceScore,
          winScore: input.winScore,
          winningGames: input.winGames.toDouble(),
          totalGames: input.totalGames,
          team: input.team,
        ).toJson(),
    ];
    final playerRefs = [
      for (final input in playerInputs)
        _firestore.collection('players').doc(input.playerId),
    ];
    final recordRefs = [
      for (final input in playerInputs)
        _firestore.collection('playerRecords').doc(input.playerId),
    ];

    await _firestore.runTransaction((transaction) async {
      await _requireWritableSeason(transaction);
      // Firestore 트랜잭션은 모든 읽기를 쓰기보다 먼저 수행해야 한다.
      final snapshots = await Future.wait([
        for (final reference in [...playerRefs, ...recordRefs])
          transaction.get(reference),
      ]);

      if (requireNewDate) {
        for (var i = 0; i < playerRefs.length; i++) {
          final previous =
              _recordsFromSnapshot(snapshots[playerRefs.length + i]);
          if (previous.any((record) =>
              record['date'] == recordDate &&
              ['attendanceScore', 'winScore', 'winningGames', 'totalGames']
                  .any((field) => (record[field] as num? ?? 0) != 0))) {
            throw StateError('해당 날짜에 기록이 있습니다. 기록을 삭제한 뒤 저장하세요.');
          }
        }
      }

      for (var i = 0; i < playerRefs.length; i++) {
        final player = snapshots[i];
        if (!player.exists) {
          throw StateError('선수를 찾을 수 없습니다: ${player.id}');
        }
        final previous = _recordsFromSnapshot(snapshots[playerRefs.length + i]);
        final records = [
          ...previous.where((record) => record['date'] != recordDate),
          newRecords[i],
        ];
        _writeRecordChanges(
            transaction, player, recordRefs[i], previous, records);
      }
    });
  }

  Future<void> removeRecordFromDate(String targetDate) async {
    _validateRecordDate(targetDate);
    final snapshot = await _firestore.collection('playerRecords').get();
    if (snapshot.docs.isEmpty) return;
    final recordRefs = snapshot.docs.map((doc) => doc.reference).toList();
    final playerRefs = [
      for (final reference in recordRefs)
        _firestore.collection('players').doc(reference.id),
    ];

    await _firestore.runTransaction((transaction) async {
      await _requireWritableSeason(transaction);
      final snapshots = await Future.wait([
        for (final reference in [...playerRefs, ...recordRefs])
          transaction.get(reference),
      ]);

      for (var i = 0; i < recordRefs.length; i++) {
        final previous = _recordsFromSnapshot(snapshots[playerRefs.length + i]);
        final records =
            previous.where((record) => record['date'] != targetDate).toList();
        if (records.length == previous.length) continue;

        final player = snapshots[i];
        if (player.exists) {
          _writeRecordChanges(
              transaction, player, recordRefs[i], previous, records);
        } else {
          transaction.set(
              recordRefs[i], {'records': records}, SetOptions(merge: true));
        }
      }
    });
  }

  List<Map<String, dynamic>> _recordsFromSnapshot(
      DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final records = snapshot.data()?['records'] as List? ?? [];
    return records
        .map((record) => Map<String, dynamic>.from(record as Map))
        .toList();
  }

  void _writeRecordChanges(
    Transaction transaction,
    DocumentSnapshot<Map<String, dynamic>> player,
    DocumentReference<Map<String, dynamic>> recordRef,
    List<Map<String, dynamic>> previous,
    List<Map<String, dynamic>> records,
  ) {
    num sum(List<Map<String, dynamic>> values, String field) => values
        .fold<num>(0, (total, record) => total + (record[field] as num? ?? 0));
    num delta(String field) => sum(records, field) - sum(previous, field);

    final attendanceDelta = delta('attendanceScore').toInt();
    final winDelta = delta('winScore').toInt();
    final scoreDelta = attendanceDelta + winDelta;
    final accumulatedScore =
        (player.data()?['accumulatedScore'] as num? ?? 0).toInt() + scoreDelta;

    transaction.set(recordRef, {'records': records}, SetOptions(merge: true));
    transaction.update(player.reference, {
      'totalScore': FieldValue.increment(scoreDelta),
      'attendanceScore': FieldValue.increment(attendanceDelta),
      'winScore': FieldValue.increment(winDelta),
      'seasonTotalWins': FieldValue.increment(delta('winningGames')),
      'seasonTotalGames': FieldValue.increment(delta('totalGames')),
      'accumulatedScore': FieldValue.increment(scoreDelta),
      'scoreAchieved': _latestRecordAchieved(records, accumulatedScore),
    });
  }

  bool _latestRecordAchieved(
      List<Map<String, dynamic>> records, int accumulatedScore) {
    if (records.isEmpty) return false;
    final latest = records.reduce((a, b) =>
        (a['date'] as String).compareTo(b['date'] as String) >= 0 ? a : b);
    final latestScore = (latest['attendanceScore'] as num? ?? 0).toInt() +
        (latest['winScore'] as num? ?? 0).toInt();
    return isMilestonePassed(accumulatedScore - latestScore, accumulatedScore);
  }

  /// 현재 시즌 전체 선수의 기록 (playerId → 기록 목록). 메인 화면의 연속 출석 계산에 쓴다.
  Future<Map<String, List<Map<String, dynamic>>>> getAllPlayerRecords() async {
    final snapshot = await _firestore.collection('playerRecords').get();
    return {for (final doc in snapshot.docs) doc.id: _recordsFromSnapshot(doc)};
  }

  /// 해당 날짜의 선수별 기록 (playerId → 기록). 기록 수정 화면에서 불러올 때 쓴다.
  Future<Map<String, Map<String, dynamic>>> getRecordsOnDate(
      String date) async {
    final snapshot = await _firestore.collection('playerRecords').get();
    return {
      for (final doc in snapshot.docs)
        for (final record in _recordsFromSnapshot(doc))
          if (record['date'] == date) doc.id: record,
    };
  }

  Future<bool> hasAnyRealRecordOnDate(String date) async {
    final snapshot = await _firestore.collection('playerRecords').get();

    for (final doc in snapshot.docs) {
      final records = List.from(doc.data()['records'] ?? []);
      for (final record in records) {
        if (record['date'] == date) {
          if ((record['attendanceScore'] ?? 0) != 0 ||
              (record['winScore'] ?? 0) != 0 ||
              (record['winningGames'] ?? 0) != 0 ||
              (record['totalGames'] ?? 0) != 0) {
            return true;
          }
        }
      }
    }
    return false;
  }

  // ─────────────────────────────────────────────
  // 시즌 아카이브
  // ─────────────────────────────────────────────

  Future<void> archiveAndResetSeason(String seasonName) =>
      SeasonArchive(_firestore, now: _now).run(seasonName);

  // ─────────────────────────────────────────────
  // 유틸
  // ─────────────────────────────────────────────

  bool isMilestonePassed(int before, int after, {int milestone = 300}) {
    return (before ~/ milestone) < (after ~/ milestone);
  }
}

@riverpod
FireStoreApi fireStoreApi(Ref ref) {
  return FireStoreApi(FirebaseFirestore.instance);
}
