import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:iggys_point/presenters/player_detail_presenter.dart';
import 'package:iggys_point/presenters/record_add_presenter.dart';
import 'package:iggys_point/repositories/player_repository.dart';
import '../support/review_repository.dart';

void main() {
  late ReviewRepository repo;
  late ProviderContainer container;
  setUp(() {
    repo = ReviewRepository();
    container = ProviderContainer(overrides: [
      playerRepositoryProvider.overrideWith((ref) => repo),
      currentSeasonProvider.overrideWith((ref) => '2026'),
    ]);
  });
  tearDown(() => container.dispose());

  test('2025 정렬은 총점, 2026 정렬은 출석을 따른다', () async {
    repo.players = [
      player('total', total: 100, attendance: 10),
      player('attendance', total: 20, attendance: 20)
    ];
    container.read(selectedSeasonProvider.notifier).state = '2025';
    final subscription = container.listen(mainPresenterProvider, (_, __) {});
    addTearDown(subscription.close);
    expect(
        (await container.read(mainPresenterProvider.future)).players.first.id,
        'total');
    container.read(selectedSeasonProvider.notifier).state = '2026';
    expect(
        (await container.read(mainPresenterProvider.future)).players.first.id,
        'attendance');
  });

  test('과거 시즌의 추가·복귀·선수 관리·기록 쓰기는 Repository에 도달하지 않는다', () async {
    container.read(selectedSeasonProvider.notifier).state = '2025';
    final main = container.read(mainPresenterProvider.notifier);
    final detail = container
        .read(playerDetailPresenterProvider('A', season: '2025').notifier);
    final record = container.read(recordAddPresenterProvider.notifier);
    await expectLater(main.addPlayer('A'), throwsStateError);
    await expectLater(main.restorePlayer('A'), throwsStateError);
    await expectLater(detail.removePlayer('A'), throwsStateError);
    await expectLater(detail.archivePlayer('A'), throwsStateError);
    await expectLater(
        record.saveRecords(DateTime(2025, 1, 1), [], []), throwsStateError);
    await expectLater(
        record.removeRecordFromDate(DateTime(2025, 1, 1)), throwsStateError);
    expect(repo.writes + repo.restores + repo.deletes, 0);
  });

  test('기록 확인 실패와 이미 존재하는 날짜는 저장하지 않는다', () async {
    final presenter = container.read(recordAddPresenterProvider.notifier);
    repo.checkDate = (_) async => throw StateError('offline');
    await expectLater(
        presenter.hasAnyRealRecordOnDate('2026-01-01'), throwsStateError);
    await expectLater(
        presenter.saveRecords(DateTime(2026, 1, 1), [], []), throwsStateError);
    repo.checkDate = (_) async => true;
    await expectLater(
        presenter.saveRecords(DateTime(2026, 1, 1), [], []), throwsStateError);
    expect(repo.writes, 0);
  });

  test('확인 도중 시즌을 바꾸면 저장을 차단한다', () async {
    final pending = Completer<bool>();
    repo.checkDate = (_) => pending.future;
    final subscription =
        container.listen(recordAddPresenterProvider, (_, __) {});
    addTearDown(subscription.close);
    final saving = container
        .read(recordAddPresenterProvider.notifier)
        .saveRecords(DateTime(2026, 1, 1), [], []);
    final expectation = expectLater(saving, throwsStateError);
    container.read(selectedSeasonProvider.notifier).state = '2025';
    pending.complete(false);
    await expectation;
    expect(repo.writes, 0);
  });

  test('선수 상세에서 하루 기록만 수정하면 해당 선수·날짜만 저장한다', () async {
    final subscription = container.listen(
        playerDetailPresenterProvider('A', season: '2026'), (_, __) {});
    addTearDown(subscription.close);
    final detail = container
        .read(playerDetailPresenterProvider('A', season: '2026').notifier);
    const input = PlayerRecordInput(
        playerId: 'A',
        playerName: 'A',
        attendanceScore: 10,
        totalGames: 3,
        winGames: 1.5);

    await detail.updateRecord('2026-01-01', input);

    expect(repo.writes, 1);
    expect(repo.requireNewDate, isFalse);
    expect(repo.saved, [input]);
  });

  test('기록 수정은 과거 시즌·다른 선수·잘못된 값이면 저장하지 않는다', () async {
    const input =
        PlayerRecordInput(playerId: 'A', playerName: 'A', attendanceScore: 15);
    final past = container
        .read(playerDetailPresenterProvider('A', season: '2025').notifier);
    final current = container
        .read(playerDetailPresenterProvider('A', season: '2026').notifier);

    await expectLater(past.updateRecord('2025-01-01', input), throwsStateError);
    await expectLater(
        current.updateRecord('2025-12-31', input), throwsStateError);
    await expectLater(
        current.updateRecord(
            '2026-01-01',
            const PlayerRecordInput(
                playerId: 'B', playerName: 'B', attendanceScore: 15)),
        throwsArgumentError);
    await expectLater(
        current.updateRecord(
            '2026-01-01',
            const PlayerRecordInput(
                playerId: 'A',
                playerName: 'A',
                attendanceScore: 15,
                totalGames: 1,
                winGames: 2)),
        throwsFormatException);
    expect(repo.writes, 0);
  });
}
