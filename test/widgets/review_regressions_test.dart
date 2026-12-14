import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/core/router/app_router.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:iggys_point/repositories/player_repository.dart';
import 'package:iggys_point/views/screens/player_detail_screen.dart';
import 'package:iggys_point/views/screens/main_screen.dart';
import 'package:iggys_point/views/screens/record_add_screen.dart';
import 'package:iggys_point/views/widgets/inactive_players_dialog.dart';
import 'package:iggys_point/views/widgets/team_input_section.dart';
import 'package:iggys_point/views/widgets/main_app_bar.dart';
import '../support/review_repository.dart';

Future<void> mount(WidgetTester tester, ReviewRepository repo, Widget child,
    {String? season, bool admin = false}) async {
  tester.view.physicalSize = const Size(1440, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ProviderScope(
      overrides: [
        playerRepositoryProvider.overrideWith((ref) => repo),
        mainAdminModeProvider.overrideWith((ref) => admin),
        if (season != null)
          selectedSeasonProvider.overrideWith((ref) => season),
      ],
      child: MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(.7)),
            child: child!),
        home: child,
      )));
  await tester.pump();
}

Future<void> pickToday(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.calendar_today));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.text('OK'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

ElevatedButton saveButton(WidgetTester tester) =>
    tester.widget<ElevatedButton>(find.ancestor(
        of: find.text('저장'),
        // ElevatedButton.icon은 Flutter 버전에 따라 하위 클래스라 타입 비교 대신 is로 찾는다.
        matching: find.byWidgetPredicate((w) => w is ElevatedButton)));

void main() {
  testWidgets('노쇼 후 팀 수치를 바꿔도 0을 유지하고 제거 시 컨트롤러를 해제한다', (tester) async {
    final repo = ReviewRepository()..players = [player('A')];
    await mount(tester, repo, RecordAddScreen(allPlayers: repo.players));
    await tester.tap(find.widgetWithText(ActionChip, 'A'));
    await tester.pump();
    final section = tester
        .widgetList<TeamInputSection>(find.byType(TeamInputSection))
        .first;
    final input = section.team.single;
    tester
        .widget<DropdownButton<int>>(find.byType(DropdownButton<int>))
        .onChanged!(-5);
    await tester.pump();
    section.meta.gamesController.text = '3';
    section.meta.winsController.text = '1.5';
    section.meta.scoreController.text = '5';
    await tester.pump();
    expect(input.totalGamesController.text, '0');
    expect(input.winGamesController.text, '0');
    expect(input.winScoreController.text, '0');
    section.onRemovePlayer(input);
    await tester.pump();
    expect(() => input.totalGamesController.addListener(() {}),
        throwsFlutterError);
    await tester.pumpWidget(const SizedBox());
    expect(() => section.meta.gamesController.addListener(() {}),
        throwsFlutterError);
    expect(tester.takeException(), isNull);
  });

  testWidgets('날짜 조회 실패는 저장을 차단하고 재시도로 복구한다', (tester) async {
    final repo = ReviewRepository()
      ..checkDate = (_) async => throw StateError('offline');
    await mount(tester, repo, const RecordAddScreen(allPlayers: []));
    await pickToday(tester);
    expect(find.text('기록 확인에 실패했습니다. 다시 확인하세요.'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);
    repo.checkDate = (_) async => false;
    await tester.tap(find.text('다시 확인'));
    await tester.pump();
    expect(saveButton(tester).onPressed, isNotNull);
    expect(repo.writes, 0);
  });

  testWidgets('이전 조회 응답이 늦게 도착해도 최신 날짜의 결과를 덮지 않는다', (tester) async {
    final first = Completer<bool>();
    final second = Completer<bool>();
    var calls = 0;
    final repo = ReviewRepository()
      ..checkDate = (_) => ++calls == 1 ? first.future : second.future;
    await mount(tester, repo, const RecordAddScreen(allPlayers: []));
    await pickToday(tester);
    expect(saveButton(tester).onPressed, isNull);
    await pickToday(tester);
    second.complete(false);
    await tester.pump();
    expect(saveButton(tester).onPressed, isNotNull);
    first.complete(true);
    await tester.pump();
    expect(find.textContaining('기록 삭제'), findsNothing);
    expect(saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('조회 도중 화면을 닫아도 해제된 상태를 갱신하지 않는다', (tester) async {
    final pending = Completer<bool>();
    final repo = ReviewRepository()..checkDate = (_) => pending.future;
    await mount(tester, repo, const RecordAddScreen(allPlayers: []));
    await pickToday(tester);
    await tester.pumpWidget(const SizedBox());
    pending.complete(true);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('저장 중 중복 호출을 막고 화면 종료 후 저장이 끝나도 안전하다', (tester) async {
    final pending = Completer<void>();
    final repo = ReviewRepository()..save = () => pending.future;
    await mount(tester, repo, const RecordAddScreen(allPlayers: []));
    await pickToday(tester);
    final save = saveButton(tester).onPressed!;
    save();
    save();
    await tester.pump();
    expect(repo.writes, 1);
    expect(repo.requireNewDate, isTrue);
    await tester.pumpWidget(const SizedBox());
    pending.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('휴면 선수 조회 실패는 재시도할 수 있고 닫은 뒤 응답은 무시한다', (tester) async {
    final repo = ReviewRepository()
      ..inactive = () async => throw StateError('offline');
    await mount(
        tester, repo, Scaffold(body: InactivePlayersDialog(onRestored: () {})));
    await tester.pump();
    expect(find.text('휴면 선수 목록을 불러오지 못했습니다.'), findsOneWidget);
    final pending = Completer<List<Never>>();
    repo.inactive = () => pending.future;
    await tester.tap(find.text('다시 시도'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    pending.complete([]);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('저장 실패를 표시하고 확인 후 다시 저장할 수 있다', (tester) async {
    final repo = ReviewRepository()
      ..save = () async => throw StateError('저장 실패');
    await mount(tester, repo, const RecordAddScreen(allPlayers: []));
    await pickToday(tester);
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('저장 실패'), findsOneWidget);
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('기록 삭제 중 화면을 닫은 뒤 응답은 상태를 갱신하지 않는다', (tester) async {
    final pending = Completer<void>();
    final repo = ReviewRepository();
    repo.checkDate = (_) async => true;
    repo.remove = () => pending.future;
    await mount(tester, repo, const RecordAddScreen(allPlayers: []));
    await pickToday(tester);
    await tester.tap(find.textContaining('기록 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pump();
    expect(repo.deletes, 1);
    await tester.pumpWidget(const SizedBox());
    pending.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('선수 복귀 중 화면 종료 후에는 콜백을 실행하지 않는다', (tester) async {
    final pending = Completer<void>();
    var restored = 0;
    final repo = ReviewRepository()
      ..players = [player('A')]
      ..restore = () => pending.future;
    await mount(tester, repo,
        Scaffold(body: InactivePlayersDialog(onRestored: () {
      restored++;
    })));
    await tester.pump();
    await tester.tap(find.text('복귀'));
    await tester.pump();
    expect(repo.restores, 1);
    await tester.pumpWidget(const SizedBox());
    pending.complete();
    await tester.pump();
    expect(restored, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('과거 시즌에서 기록 추가 화면은 읽기 전용이다', (tester) async {
    await mount(
        tester, ReviewRepository(), const RecordAddScreen(allPlayers: []),
        season: '2025');
    expect(find.text('과거 시즌은 조회만 할 수 있습니다.'), findsOneWidget);
    expect(find.text('저장'), findsNothing);
  });

  testWidgets('선수 이름 대화상자를 닫을 때 입력 컨트롤러를 안전하게 해제한다', (tester) async {
    final repo = ReviewRepository();
    await mount(tester, repo, const MainScreen(), admin: true);
    await tester.pumpAndSettle();
    await tester.tap(find.text('선수 추가'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'B');
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(repo.writes, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('선수 상세·기록 추가 URL은 extra 없이 직접 진입한다', (tester) async {
    final repo = ReviewRepository();
    final container = ProviderContainer(overrides: [
      playerRepositoryProvider.overrideWith((ref) => repo),
    ]);
    addTearDown(container.dispose);
    final subscription = container.listen(appRouterProvider, (_, __) {});
    addTearDown(subscription.close);
    final router = container.read(appRouterProvider);
    router.go('/playerDetail/A?name=Alice&season=2025');
    tester.view.physicalSize = const Size(1440, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerDetailScreen), findsOneWidget);
    expect(find.text('Alice 기록'), findsOneWidget);
    expect(repo.recordsSeason, '2025');
    router.go('/recordAdd');
    await tester.pumpAndSettle();
    expect(find.byType(RecordAddScreen), findsOneWidget);
    router.go('/playerDetail');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
