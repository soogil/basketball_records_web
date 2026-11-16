import 'package:flutter_test/flutter_test.dart';
import 'package:iggys_point/models/player_model.dart';
import '../support/review_repository.dart';

void main() {
  late PlayerGameInput input;
  setUp(() => input = PlayerGameInput(player: player('A')));
  tearDown(() => input.dispose());

  test('빈 숫자는 0으로 저장하고 소수 승리를 유지한다', () {
    input.totalGamesController.clear();
    input.winGamesController.clear();
    input.winScoreController.clear();
    expect(input.toRecordInput().totalGames, 0);
    expect(input.toRecordInput().winGames, 0);
    expect(input.toRecordInput().winScore, 0);
    input.totalGamesController.text = '2';
    input.winGamesController.text = '1.5';
    expect(input.toRecordInput().winGames, 1.5);
  });

  test('경기 수 초과, 음수, 숫자 오류를 거부하고 필드 오류를 제공한다', () {
    input.totalGamesController.text = '1';
    input.winGamesController.text = '1.5';
    expect(input.winGamesError, isNotNull);
    expect(input.toRecordInput, throwsFormatException);
    input.winGamesController.text = 'NaN';
    expect(input.winGamesError, isNotNull);
    input.totalGamesController.text = '-1';
    input.winScoreController.text = 'x';
    expect(input.totalGamesError, isNotNull);
    expect(input.winScoreError, isNotNull);
  });

  test('노쇼는 팀 변경을 받지 않고 저장값도 항상 0이다', () {
    final meta = TeamMeta();
    addTearDown(meta.dispose);
    input.attendanceScore = -5;
    meta.gamesController.text = '3';
    meta.winsController.text = '1.5';
    meta.scoreController.text = '5';
    input.applyTeam(meta);
    expect(input.totalGamesController.text, '0');
    input.winScoreController.text = '5';
    expect(input.toRecordInput().winScore, 0);
    expect(input.toRecordInput().winGames, 0);
    expect(input.toRecordInput().totalGames, 0);
    expect(
        () => const PlayerRecordInput(
                playerId: 'A',
                playerName: 'A',
                attendanceScore: -5,
                totalGames: 1)
            .validate(),
        throwsFormatException);
  });
}
