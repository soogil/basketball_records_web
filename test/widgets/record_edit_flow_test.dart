import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/models/record_model.dart';
import 'package:iggys_point/repositories/player_repository.dart';
import 'package:iggys_point/views/screens/record_add_screen.dart';
import 'package:iggys_point/views/widgets/team_input_section.dart';
import '../support/review_repository.dart';

RecordModel record(int attendance,
        {int games = 0, double wins = 0, int score = 0}) =>
    RecordModel(
      date: '',
      attendanceScore: attendance,
      totalGames: games,
      winningGames: wins,
      winScore: score,
    );

void main() {
  testWidgets('기록이 있는 날짜는 팀을 복원해 불러오고 수정 저장한다', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = ReviewRepository()
      ..players = [
        for (final id in ['A', 'B', 'C', 'D', 'E']) player(id)
      ]
      ..checkDate = ((_) async => true)
      ..recordsOnDate = {
        'A': record(15, games: 3, wins: 2, score: 5),
        'B': record(10, games: 3, wins: 2, score: 5),
        'C': record(15, games: 3, wins: 1.5, score: 2),
        'D': record(-5),
        'E': record(0),
      };
    await tester.pumpWidget(ProviderScope(
      overrides: [playerRepositoryProvider.overrideWith((ref) => repo)],
      child: MaterialApp(home: RecordAddScreen(allPlayers: repo.players)),
    ));
    await tester.pumpAndSettle();

    final sections = tester
        .widgetList<TeamInputSection>(find.byType(TeamInputSection))
        .toList();
    expect(sections, hasLength(2));
    expect(sections[0].team.map((p) => p.playerId), ['A', 'B', 'D']);
    expect(sections[0].meta.gamesController.text, '3');
    expect(sections[0].meta.winsController.text, '2');
    expect(sections[0].team[1].attendanceScore, 10);
    expect(sections[0].team[2].attendanceScore, -5);
    expect(sections[1].team.single.winGamesController.text, '1.5');
    expect(find.widgetWithText(ActionChip, 'E'), findsOneWidget);
    expect(find.text('기존 기록 수정 중'), findsOneWidget);

    // 2026 시즌부터 승점이 없으므로 승점 입력칸이 없다.
    expect(find.text('승점'), findsNothing);
    sections[1].team.single.winGamesController.text = '2';
    await tester.tap(find.text('수정 저장'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    expect(repo.writes, 1);
    expect(repo.requireNewDate, isFalse);
    final saved = {for (final input in repo.saved!) input.playerId: input};
    expect(saved.keys.toSet(), {'A', 'B', 'C', 'D', 'E'});
    expect(saved['C']!.winGames, 2);
    expect(saved.values.map((e) => e.winScore).toSet(), {0});
    expect(saved['E']!.attendanceScore, 0);
    expect([
      for (final id in ['A', 'B', 'C', 'D', 'E']) saved[id]!.team
    ], [
      1,
      1,
      2,
      1,
      null
    ]);
  });

  testWidgets('입력 중일 때 기록 있는 날짜로 바꾸면 덮어쓰지 않고 불러오기 버튼을 보여준다', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var exists = false;
    final repo = ReviewRepository()
      ..players = [player('A'), player('B')]
      ..checkDate = ((_) async => exists)
      ..recordsOnDate = {'B': record(15, games: 2, wins: 1, score: 3)};
    await tester.pumpWidget(ProviderScope(
      overrides: [playerRepositoryProvider.overrideWith((ref) => repo)],
      child: MaterialApp(home: RecordAddScreen(allPlayers: repo.players)),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'A'));
    await tester.pump();

    exists = true;
    await tester.tap(find.byIcon(Icons.calendar_today));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    final team = tester
        .widgetList<TeamInputSection>(find.byType(TeamInputSection))
        .first
        .team;
    expect(team.single.playerId, 'A');
    expect(find.text('기존 기록 불러오기'), findsOneWidget);
    final save = tester.widget<ElevatedButton>(find.ancestor(
        of: find.text('저장'),
        // ElevatedButton.icon은 Flutter 버전에 따라 하위 클래스라 타입 비교 대신 is로 찾는다.
        matching: find.byWidgetPredicate((w) => w is ElevatedButton)));
    expect(save.onPressed, isNull);

    await tester.tap(find.text('기존 기록 불러오기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widgetList<TeamInputSection>(find.byType(TeamInputSection))
            .first
            .team
            .single
            .playerId,
        'B');
    expect(find.text('수정 저장'), findsOneWidget);
  });
}
