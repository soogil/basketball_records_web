import 'package:flutter/foundation.dart';
import 'package:iggys_point/models/player_model.dart';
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
    for (final input in playerInputs) {
      input.validate();
    }
    final absentInputs = nonAttendants
        .map((player) => PlayerRecordInput(
            playerId: player.id, playerName: player.name, attendanceScore: 0))
        .toList();

    await _repository.updatePlayerRecords(
      recordDate,
      [...playerInputs, ...absentInputs],
      requireNewDate: true,
    );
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
