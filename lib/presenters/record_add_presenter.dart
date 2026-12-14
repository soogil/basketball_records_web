import 'package:flutter/foundation.dart';
import 'package:iggys_point/core/config/season_rules.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/models/record_model.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:iggys_point/presenters/contracts/record_add_contract.dart';
import 'package:iggys_point/repositories/player_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'record_add_presenter.g.dart';

@riverpod
class RecordAddPresenter extends _$RecordAddPresenter
    implements IRecordAddPresenter {
  PlayerRepository get _repository => ref.read(playerRepositoryProvider);

  @override
  void build() {}

  @override
  Future<bool> hasAnyRealRecordOnDate(String date) async {
    return _repository.hasAnyRealRecordOnDate(date);
  }

  @override
  Future<void> saveRecords(
    DateTime date,
    List<PlayerRecordInput> playerInputs,
    List<PlayerModel> nonAttendants,
  ) async {
    _requireCurrentSeason(date);
    final recordDate = _formatDate(date);
    if (await _repository.hasAnyRealRecordOnDate(recordDate)) {
      throw StateError('해당 날짜에 기록이 있습니다. 기록을 삭제한 뒤 저장하세요.');
    }
    // 조회 도중 시즌이 변경된 경우에도 과거 화면의 쓰기는 허용하지 않는다.
    _requireCurrentSeason(date);
    await _repository.updatePlayerRecords(
      recordDate,
      _withAbsentees(playerInputs, nonAttendants),
      requireNewDate: true,
    );
  }

  /// 기록에 팀 번호가 있으면 그대로 팀을 복원한다.
  /// 팀 번호가 없는 예전 기록은 경기·승리·승점이 같은 선수끼리 한 팀으로 묶고,
  /// 묶음이 3개를 넘으면 큰 두 묶음을 팀 1·2로, 나머지를 팀 3으로 합친다.
  @override
  Future<RecordTeams> loadTeamsOnDate(
      DateTime date, List<PlayerModel> players) async {
    _requireCurrentSeason(date);
    final records = await _repository.getRecordsOnDate(_formatDate(date));
    final playersById = {for (final player in players) player.id: player};
    final entries = <(PlayerModel, RecordModel)>[
      for (final MapEntry(key: id, value: record) in records.entries)
        if (playersById[id] != null && record.attendanceScore != 0)
          (playersById[id]!, record),
    ];

    bool hasTeam(RecordModel record) =>
        record.team != null && record.team! >= 1 && record.team! <= 3;
    final List<List<(PlayerModel, RecordModel)>> teams;

    if (entries.any((entry) => hasTeam(entry.$2))) {
      final teamCount = entries.where((entry) => hasTeam(entry.$2)).fold<int>(
          2, (count, entry) => entry.$2.team! > count ? entry.$2.team! : count);
      teams = [for (var i = 0; i < teamCount; i++) []];
      for (final entry in entries) {
        teams[hasTeam(entry.$2) ? entry.$2.team! - 1 : 0].add(entry);
      }
    } else {
      final groups = <String, List<(PlayerModel, RecordModel)>>{};
      for (final entry in entries.where((e) => e.$2.attendanceScore > 0)) {
        final record = entry.$2;
        groups
            .putIfAbsent(
                '${record.totalGames}|${record.winningGames}|${record.winScore}',
                () => [])
            .add(entry);
      }
      final sorted = groups.values.toList()
        ..sort((a, b) => b.length.compareTo(a.length));
      teams = sorted.length <= 3
          ? sorted
          : [sorted[0], sorted[1], sorted.skip(2).expand((g) => g).toList()];
      while (teams.length < 2) {
        teams.add([]);
      }
      teams.first.addAll(entries.where((e) => e.$2.attendanceScore < 0));
    }

    for (final team in teams) {
      team.sort((a, b) => a.$1.name.compareTo(b.$1.name));
    }
    return RecordTeams(teams: teams);
  }

  @override
  Future<void> updateRecords(
    DateTime date,
    List<PlayerRecordInput> playerInputs,
    List<PlayerModel> nonAttendants,
  ) async {
    _requireCurrentSeason(date);
    // 날짜의 기존 기록을 선수별로 교체하고 총점은 차이만큼만 반영한다.
    await _repository.updatePlayerRecords(
      _formatDate(date),
      _withAbsentees(playerInputs, nonAttendants),
    );
  }

  List<PlayerRecordInput> _withAbsentees(
    List<PlayerRecordInput> playerInputs,
    List<PlayerModel> nonAttendants,
  ) {
    for (final input in playerInputs) {
      input.validate();
    }
    // 승점을 쓰지 않는 시즌은 화면 입력과 관계없이 승점을 0으로 저장한다.
    final withoutWinScore =
        isAttendanceOnlySeason(ref.read(currentSeasonProvider));
    return [
      for (final input in playerInputs)
        withoutWinScore ? input.withoutWinScore() : input,
      for (final player in nonAttendants)
        PlayerRecordInput(
            playerId: player.id, playerName: player.name, attendanceScore: 0),
    ];
  }

  @override
  Future<bool> removeRecordFromDate(DateTime date) async {
    _requireCurrentSeason(date);
    try {
      await _repository.removeRecordFromDate(_formatDate(date));
      return true;
    } catch (e) {
      debugPrint(e.toString());
      return false;
    }
  }

  void _requireCurrentSeason(DateTime date) {
    final currentSeason = ref.read(currentSeasonProvider);
    if (ref.read(selectedSeasonProvider) != currentSeason ||
        date.year.toString() != currentSeason) {
      throw StateError('현재 시즌의 기록만 변경할 수 있습니다.');
    }
  }

  String _formatDate(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}'
      '-${date.day.toString().padLeft(2, '0')}';
}
