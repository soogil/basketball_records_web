import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/models/record_model.dart';

/// PlayerDetailScreen이 Presenter에게 요청할 수 있는 메서드 목록
abstract class IPlayerDetailPresenter {
  Future<void> removePlayer(String playerId);
  Future<void> archivePlayer(String playerId);

  /// 선택한 날짜의 해당 선수 기록 한 건만 수정한다.
  Future<void> updateRecord(String date, PlayerRecordInput input);
}

/// Presenter가 PlayerDetailScreen에 전달할 상태
class PlayerDetailState {
  PlayerDetailState({required this.records});

  final List<RecordModel> records;
}
