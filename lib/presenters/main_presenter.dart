import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/core/config/season_rules.dart';
import 'package:iggys_point/models/attendance_summary.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/presenters/contracts/main_contract.dart';
import 'package:iggys_point/repositories/player_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'main_presenter.g.dart';

@riverpod
class MainPresenter extends _$MainPresenter implements IMainPresenter {
  PlayerRepository get _repository => ref.read(playerRepositoryProvider);

  @override
  Future<MainState> build() async {
    final selectedSeason = ref.watch(selectedSeasonProvider);
    final seasons = await _getSeasons();
    final players = await _fetchPlayers(selectedSeason);
    final summaries = selectedSeason == ref.read(currentSeasonProvider) &&
            showsAttendanceBadges(selectedSeason)
        ? await _summaries(players)
        : const <String, AttendanceSummary>{};
    final column = isAttendanceOnlySeason(selectedSeason)
        ? PlayerColumn.attendanceScore
        : PlayerColumn.totalScore;
    return _sortedState(seasons, players, summaries, column, ascending: false);
  }

  /// 선수별 연속 출석·복귀 요약.
  /// 기록을 못 읽어도 순위표는 보여야 하므로 실패하면 요약 없이 진행한다.
  Future<Map<String, AttendanceSummary>> _summaries(
      List<PlayerModel> players) async {
    try {
      final records = await _repository.getAllPlayerRecords();
      return {
        for (final player in players)
          player.id: AttendanceSummary.from(records[player.id] ?? const []),
      };
    } catch (_) {
      return const {};
    }
  }

  Future<List<String>> _getSeasons() async {
    final currentSeason = ref.read(currentSeasonProvider);
    final seasons = await _repository.getSeasons();
    if (!seasons.contains(currentSeason)) {
      seasons.insert(0, currentSeason);
    }
    seasons.sort((a, b) => b.compareTo(a));
    return seasons;
  }

  Future<List<PlayerModel>> _fetchPlayers(String season) async {
    final currentSeason = ref.read(currentSeasonProvider);
    return currentSeason == season
        ? await _repository.getPlayers()
        : await _repository.getPlayersFromYear(season);
  }

  @override
  Future<void> addPlayer(String name) async {
    _requireCurrentSeason();
    await _repository.addPlayer(name);
  }

  @override
  Future<List<PlayerModel>> getInactivePlayers() async {
    return _repository.getInactivePlayers();
  }

  @override
  Future<void> restorePlayer(String playerId) async {
    _requireCurrentSeason();
    await _repository.restorePlayer(playerId);
  }

  void _requireCurrentSeason() {
    if (!ref.read(isCurrentSeasonProvider)) {
      throw StateError('과거 시즌은 조회만 할 수 있습니다.');
    }
  }

  /// 같은 열을 다시 누르면 방향을 뒤집고, 새 열은 이름만 오름차순·나머지는 내림차순으로 시작한다.
  @override
  void sortPlayersOnTable(PlayerColumn column) {
    final current = state.valueOrNull;
    if (current == null || column == PlayerColumn.rank) return;
    final ascending = current.sortColumn == column
        ? !current.sortAscending
        : column == PlayerColumn.name;
    state = AsyncData(_sortedState(
        current.seasons, current.players, current.summaries, column,
        ascending: ascending));
  }

  MainState _sortedState(
    List<String> seasons,
    List<PlayerModel> players,
    Map<String, AttendanceSummary> summaries,
    PlayerColumn column, {
    required bool ascending,
  }) {
    final sorted = sortPlayers(players, column, ascending: ascending);
    return MainState(
      players: sorted,
      seasons: seasons,
      sortColumn: column,
      sortAscending: ascending,
      ranks: rankPlayers(sorted, column),
      summaries: summaries,
    );
  }

  /// 값이 같으면 이름순으로 정렬해 순서가 항상 일정하게 한다.
  List<PlayerModel> sortPlayers(
    List<PlayerModel> input,
    PlayerColumn column, {
    required bool ascending,
  }) {
    return [...input]..sort((a, b) {
        final compare = switch (column) {
          PlayerColumn.name => a.name.compareTo(b.name),
          PlayerColumn.winRate => a.winRate.compareTo(b.winRate),
          _ => _rankValue(a, column).compareTo(_rankValue(b, column)),
        };
        if (compare != 0) return ascending ? compare : -compare;
        return a.name.compareTo(b.name);
      });
  }

  /// 정렬한 열의 값이 클수록 높은 순위이고, 값이 같으면 같은 순위(1, 2, 2, 4…)다.
  /// 오름차순으로 보고 있어도 순위는 값이 큰 쪽이 1위다. 이름순은 표시 순서를 쓴다.
  List<int> rankPlayers(List<PlayerModel> sorted, PlayerColumn column) {
    if (column == PlayerColumn.name || column == PlayerColumn.rank) {
      return [for (var i = 0; i < sorted.length; i++) i + 1];
    }
    return [
      for (final player in sorted)
        1 +
            sorted
                .where((other) =>
                    _rankValue(other, column) > _rankValue(player, column))
                .length,
    ];
  }

  /// 순위를 매길 값. 승률은 화면에 보이는 정수 %가 같으면 같은 순위로 본다.
  num _rankValue(PlayerModel player, PlayerColumn column) => switch (column) {
        PlayerColumn.totalScore => player.totalScore,
        PlayerColumn.attendanceScore => player.attendanceScore,
        PlayerColumn.winScore => player.winScore,
        PlayerColumn.accumulatedScore => player.accumulatedScore,
        PlayerColumn.winRate => player.winRate.round(),
        PlayerColumn.name || PlayerColumn.rank => 0,
      };
}

final selectedSeasonProvider = StateProvider<String>((ref) {
  return ref.read(currentSeasonProvider);
});

final currentSeasonProvider = StateProvider<String>((ref) {
  return koreaNow().year.toString();
});

final isCurrentSeasonProvider = Provider<bool>((ref) {
  final selected = ref.watch(selectedSeasonProvider);
  final current = ref.watch(currentSeasonProvider);
  return selected == current;
});
