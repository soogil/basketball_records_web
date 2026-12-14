import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/repositories/player_repository.dart';
import 'package:iggys_point/views/screens/record_add_screen.dart';
import '../support/review_repository.dart';

void main() {
  for (final width in [1440.0, 1100.0, 900.0, 760.0, 600.0, 390.0]) {
    testWidgets('기록 추가 화면은 폭 $width에서 넘침 없이 배치된다', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = ReviewRepository()
        ..players = [
          for (final name in ['가나다', '라마바사', '아자차', '카타파하', '홍길동', '김철수'])
            player(name),
        ];
      await tester.pumpWidget(ProviderScope(
        overrides: [playerRepositoryProvider.overrideWith((ref) => repo)],
        child: MaterialApp(home: RecordAddScreen(allPlayers: repo.players)),
      ));
      await tester.pump();

      Future<void> add(String name) async {
        await tester.tap(find.widgetWithText(ActionChip, name));
        await tester.pump();
      }

      await add('가나다');
      await add('라마바사');
      await tester.tap(find.widgetWithText(ActionChip, '팀 추가'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ChoiceChip, '팀 2'));
      await tester.pump();
      await add('아자차');
      await add('카타파하');
      await tester.tap(find.widgetWithText(ChoiceChip, '팀 3'));
      await tester.pump();
      await add('홍길동');

      expect(tester.takeException(), isNull);
      expect(find.text('가나다'), findsOneWidget);
      expect(find.text('팀 전체'), findsNWidgets(3));
    });
  }
}
