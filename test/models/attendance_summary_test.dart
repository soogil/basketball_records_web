import 'package:flutter_test/flutter_test.dart';
import 'package:iggys_point/models/attendance_summary.dart';
import 'package:iggys_point/models/record_model.dart';

RecordModel day(String date, int attendance) => RecordModel(
      date: date,
      attendanceScore: attendance,
      totalGames: 0,
      winningGames: 0,
      winScore: 0,
    );

void main() {
  test('최근부터 연속 출석과 시즌 최고 연속 출석을 센다 (조퇴 포함, 노쇼·결석은 끊김)', () {
    final summary = AttendanceSummary.from([
      day('2026-01-03', 15),
      day('2026-01-10', 15),
      day('2026-01-17', 10),
      day('2026-01-24', 0),
      day('2026-01-31', -5),
      day('2026-02-07', 15),
      day('2026-02-14', 15),
    ]);
    expect(summary.currentStreak, 2);
    expect(summary.bestStreak, 3);
    expect(summary.returnedAfterWeeks, isNull);
  });

  test('날짜 순서가 섞여 있어도 날짜순으로 계산한다', () {
    final summary = AttendanceSummary.from([
      day('2026-02-14', 0),
      day('2026-01-03', 15),
      day('2026-02-07', 15),
    ]);
    expect(summary.currentStreak, 0);
    expect(summary.bestStreak, 2);
  });

  test('3주 이상 빠졌다가 가장 최근에 나오면 몇 주 만의 복귀인지 알려준다', () {
    final summary = AttendanceSummary.from([
      day('2026-01-03', 15),
      day('2026-01-10', 0),
      day('2026-01-17', 0),
      day('2026-01-24', 0),
      day('2026-01-31', 0),
      day('2026-02-07', 15),
    ]);
    expect(summary.returnedAfterWeeks, 5);
    expect(summary.currentStreak, 1);
  });

  test('2주 공백이나 시즌 첫 참석은 복귀로 보지 않는다', () {
    expect(
        AttendanceSummary.from([
          day('2026-01-03', 15),
          day('2026-01-10', 0),
          day('2026-01-17', 15),
        ]).returnedAfterWeeks,
        isNull);
    expect(
        AttendanceSummary.from([
          day('2026-01-03', 0),
          day('2026-01-10', 15),
        ]).returnedAfterWeeks,
        isNull);
  });

  test('모임이 없던 주는 빠진 것으로 세지 않는다', () {
    // 11월 21일은 모임이 없어서 기록이 없다. 빠진 모임은 2번이라 3주 만.
    final summary = AttendanceSummary.from([
      day('2026-11-14', 15),
      day('2026-11-28', 0),
      day('2026-12-05', 0),
      day('2026-12-12', 15),
    ]);
    expect(summary.returnedAfterWeeks, 3);
  });
}
