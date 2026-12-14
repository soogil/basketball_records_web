import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/models/record_model.dart';

/// RecordAddScreen이 Presenter에게 요청할 수 있는 메서드 목록
/// 저장된 하루 기록을 화면의 팀 구성으로 복원한 결과.
class RecordTeams {
  const RecordTeams({required this.teams});

  /// 팀별 (선수, 기록). 노쇼 선수도 포함하며, 팀은 2~3개이고 비어 있을 수 있다.
  final List<List<(PlayerModel, RecordModel)>> teams;

  /// 참석 선수 모두의 경기·승리·승점이 같으면 그 기록, 아니면 null
  RecordModel? sharedRecordOf(int teamIndex) {
    final team =
        teams[teamIndex].where((entry) => entry.$2.attendanceScore > 0);
    if (team.isEmpty) return null;
    final first = team.first.$2;
    final shared = team.every((entry) =>
        entry.$2.totalGames == first.totalGames &&
        entry.$2.winningGames == first.winningGames &&
        entry.$2.winScore == first.winScore);
    return shared ? first : null;
  }
}

abstract class IRecordAddPresenter {
  Future<bool> hasAnyRealRecordOnDate(String date);
  Future<void> saveRecords(
    DateTime date,
    List<PlayerRecordInput> playerInputs,
    List<PlayerModel> nonAttendants,
  );
  Future<bool> removeRecordFromDate(DateTime date);

  /// 기존 기록을 수정하기 위해 해당 날짜의 기록을 팀 단위로 복원한다.
  Future<RecordTeams> loadTeamsOnDate(DateTime date, List<PlayerModel> players);

  /// 이미 기록이 있는 날짜의 기록을 화면 입력값으로 덮어쓴다.
  Future<void> updateRecords(
    DateTime date,
    List<PlayerRecordInput> playerInputs,
    List<PlayerModel> nonAttendants,
  );
}
