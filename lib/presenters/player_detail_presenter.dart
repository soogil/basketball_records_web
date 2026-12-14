import 'package:iggys_point/core/config/season_rules.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/models/record_model.dart';
import 'package:iggys_point/presenters/contracts/player_detail_contract.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:iggys_point/repositories/player_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'player_detail_presenter.g.dart';

@riverpod
class PlayerDetailPresenter extends _$PlayerDetailPresenter
    implements IPlayerDetailPresenter {
  PlayerRepository get _repository => ref.read(playerRepositoryProvider);

  @override
  Future<PlayerDetailState> build(String playerId, {String? season}) async {
    final records = await _getPlayerRecords(playerId);
    return PlayerDetailState(records: records);
  }

  Future<List<RecordModel>> _getPlayerRecords(String playerId) async {
    final String selectedSeason = season ?? ref.watch(selectedSeasonProvider);
    final currentSeason = ref.read(currentSeasonProvider);

    if (currentSeason == selectedSeason) {
      return _repository.getPlayerRecords(playerId);
    } else {
      return _repository.getPlayerRecordsFromYear(selectedSeason, playerId);
    }
  }

  @override
  Future<void> removePlayer(String playerId) async {
    _requireCurrentSeason();
    await _repository.removePlayer(playerId);
  }

  @override
  Future<void> archivePlayer(String playerId) async {
    _requireCurrentSeason();
    await _repository.archivePlayer(playerId);
  }

  @override
  Future<void> updateRecord(String date, PlayerRecordInput input) async {
    _requireCurrentSeason();
    if (input.playerId != playerId) {
      throw ArgumentError('다른 선수의 기록은 수정할 수 없습니다.');
    }
    if (!date.startsWith('${ref.read(currentSeasonProvider)}-')) {
      throw StateError('현재 시즌의 기록만 수정할 수 있습니다.');
    }
    input.validate();
    final currentSeason = ref.read(currentSeasonProvider);
    await _repository.updatePlayerRecords(date, [
      isAttendanceOnlySeason(currentSeason) ? input.withoutWinScore() : input,
    ]);
    ref.invalidateSelf();
    await future;
  }

  void _requireCurrentSeason() {
    final viewedSeason = season ?? ref.read(selectedSeasonProvider);
    if (viewedSeason != ref.read(currentSeasonProvider)) {
      throw StateError('과거 시즌은 조회만 할 수 있습니다.');
    }
  }
}
