import 'package:iggys_point/models/player_model.dart';

/// MainScreen이 Presenter에게 요청할 수 있는 메서드 목록
abstract class IMainPresenter {
  Future<void> addPlayer(String name);
  void sortPlayersOnTable(PlayerColumn column);
  Future<List<PlayerModel>> getInactivePlayers();
  Future<void> restorePlayer(String playerId);
}

/// Presenter가 MainScreen에게 전달할 상태
class MainState {
  MainState({
    required this.players,
    required this.seasons,
    required this.sortColumn,
    required this.sortAscending,
    required this.ranks,
  });

  final List<PlayerModel> players;
  final List<String> seasons;

  /// 현재 표를 정렬한 열과 방향
  final PlayerColumn sortColumn;
  final bool sortAscending;

  /// [players]와 같은 순서의 순위. 정렬한 열의 값이 같으면 같은 순위다.
  final List<int> ranks;
}
