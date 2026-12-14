import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/models/record_model.dart';
import 'package:iggys_point/presenters/contracts/main_contract.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:iggys_point/repositories/player_repository.dart';
import '../support/review_repository.dart';

PlayerModel stats(String id,
        {int attendance = 0, int games = 0, double wins = 0}) =>
    PlayerModel(
      id: id,
      name: id,
      totalScore: attendance,
      attendanceScore: attendance,
      accumulatedScore: 0,
      winScore: 0,
      seasonTotalGames: games,
      seasonTotalWins: wins,
      scoreAchieved: false,
    );

RecordModel day0(String date, int attendance) => RecordModel(
    date: date,
    attendanceScore: attendance,
    totalGames: 0,
    winningGames: 0,
    winScore: 0);

void main() {
  late ReviewRepository repo;
  late ProviderContainer container;

  setUp(() {
    repo = ReviewRepository()
      ..players = [
        stats('가', attendance: 100, games: 10, wins: 5), // 50%
        stats('나', attendance: 100, games: 4, wins: 3), // 75%
        stats('다', attendance: 80, games: 2, wins: 2), // 100% (경기 수 적음)
        stats('라', attendance: 60, games: 10, wins: 5), // 50%
      ];
    container = ProviderContainer(overrides: [
      playerRepositoryProvider.overrideWith((ref) => repo),
      currentSeasonProvider.overrideWith((ref) => '2026'),
    ]);
  });
  tearDown(() => container.dispose());

  Future<MainPresenter> load() async {
    final subscription = container.listen(mainPresenterProvider, (_, __) {});
    addTearDown(subscription.close);
    await container.read(mainPresenterProvider.future);
    return container.read(mainPresenterProvider.notifier);
  }

  MainState state() => container.read(mainPresenterProvider).requireValue;
  List<String> ids() => state().players.map((p) => p.id).toList();

  test('처음에는 출석 내림차순이고 동점자는 같은 순위다', () async {
    await load();
    expect(state().sortColumn, PlayerColumn.attendanceScore);
    expect(state().sortAscending, isFalse);
    expect(ids(), ['가', '나', '다', '라']);
    expect(state().ranks, [1, 1, 3, 4]);
  });

  test('승률로 정렬하면 순위도 승률 기준이고 경기 수가 적어도 포함한다', () async {
    final presenter = await load();
    presenter.sortPlayersOnTable(PlayerColumn.winRate);
    expect(state().sortColumn, PlayerColumn.winRate);
    expect(ids(), ['다', '나', '가', '라']);
    expect(state().ranks, [1, 2, 3, 3]);
  });

  test('같은 열을 다시 누르면 방향만 바뀌고 순위는 값 기준을 유지한다', () async {
    final presenter = await load();
    presenter.sortPlayersOnTable(PlayerColumn.attendanceScore);
    expect(state().sortAscending, isTrue);
    expect(ids(), ['라', '다', '가', '나']);
    expect(state().ranks, [4, 3, 1, 1]);
  });

  test('이름 정렬은 가나다 오름차순으로 시작하고 순위는 표시 순서다', () async {
    final presenter = await load();
    presenter.sortPlayersOnTable(PlayerColumn.name);
    expect(state().sortAscending, isTrue);
    expect(ids(), ['가', '나', '다', '라']);
    expect(state().ranks, [1, 2, 3, 4]);
  });

  test('순위 열은 눌러도 정렬이 바뀌지 않는다', () async {
    final presenter = await load();
    presenter.sortPlayersOnTable(PlayerColumn.rank);
    expect(state().sortColumn, PlayerColumn.attendanceScore);
  });

  test('2027 시즌부터 현재 시즌은 선수별 연속 출석 요약을 함께 준다', () async {
    RecordModel day(String date, int attendance) => RecordModel(
        date: date,
        attendanceScore: attendance,
        totalGames: 0,
        winningGames: 0,
        winScore: 0);
    repo.allRecords = {
      '가': [day('2027-01-02', 15), day('2027-01-09', 15)],
      '나': [day('2027-01-02', 15), day('2027-01-09', 0)],
    };
    final container2027 = ProviderContainer(overrides: [
      playerRepositoryProvider.overrideWith((ref) => repo),
      currentSeasonProvider.overrideWith((ref) => '2027'),
    ]);
    addTearDown(container2027.dispose);
    final subscription =
        container2027.listen(mainPresenterProvider, (_, __) {});
    addTearDown(subscription.close);
    final summaries =
        (await container2027.read(mainPresenterProvider.future)).summaries;
    expect(summaries['가']!.currentStreak, 2);
    expect(summaries['나']!.currentStreak, 0);
    expect(summaries['다']!.currentStreak, 0);
  });

  test('2026 시즌은 연속 출석 요약을 만들지 않는다', () async {
    repo.allRecords = {
      '가': [day0('2026-01-03', 15), day0('2026-01-10', 15)],
    };
    await load();
    expect(state().summaries, isEmpty);
  });

  test('지난 시즌은 요약을 만들지 않는다', () async {
    container.read(selectedSeasonProvider.notifier).state = '2025';
    await load();
    expect(state().summaries, isEmpty);
  });
}
