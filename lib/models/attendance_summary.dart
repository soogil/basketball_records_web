import 'package:iggys_point/models/record_model.dart';

/// 메인 순위표 이름 옆에 보여줄 참석 독려용 요약 (연속 출석, 복귀).
class AttendanceSummary {
  const AttendanceSummary({
    required this.currentStreak,
    required this.bestStreak,
    this.returnedAfterWeeks,
  });

  /// 직전 출석 후 몇 번째 모임 만에 나와야 '복귀'로 보여줄지 (3 = 모임 2번 빠짐)
  static const int returnWeeksThreshold = 3;

  /// 가장 최근 기록부터 거슬러 센 연속 출석 횟수 (참석·조퇴)
  final int currentStreak;

  /// 이번 시즌 최고 연속 출석 횟수
  final int bestStreak;

  /// 가장 최근 기록이 오랜만의 참석이면, 직전 참석 이후 몇 번째 모임 만인지
  final int? returnedAfterWeeks;

  factory AttendanceSummary.from(List<RecordModel> records) {
    final sorted = [...records]..sort((a, b) => a.date.compareTo(b.date));
    bool attended(RecordModel record) => record.attendanceScore > 0;

    var best = 0;
    var run = 0;
    for (final record in sorted) {
      run = attended(record) ? run + 1 : 0;
      if (run > best) best = run;
    }

    // 달력 날짜 차이가 아니라 그 사이 열린 모임(빠진 기록) 수로 센다.
    // 모임이 없던 주는 빠진 것으로 치지 않는다.
    int? returnedAfterWeeks;
    if (sorted.isNotEmpty && attended(sorted.last)) {
      final previousIndex =
          sorted.sublist(0, sorted.length - 1).lastIndexWhere(attended);
      if (previousIndex >= 0) {
        final weeks = sorted.length - 1 - previousIndex;
        if (weeks >= returnWeeksThreshold) returnedAfterWeeks = weeks;
      }
    }

    return AttendanceSummary(
      currentStreak: run,
      bestStreak: best,
      returnedAfterWeeks: returnedAfterWeeks,
    );
  }
}
