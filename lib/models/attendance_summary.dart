import 'package:iggys_point/models/record_model.dart';

/// 메인 순위표 이름 옆에 보여줄 참석 독려용 요약 (연속 출석, 복귀).
class AttendanceSummary {
  const AttendanceSummary({
    required this.currentStreak,
    required this.bestStreak,
    this.returnedAfterWeeks,
  });

  /// 몇 주 이상 빠졌다가 나오면 '복귀'로 보여줄지
  static const int returnWeeksThreshold = 3;

  /// 가장 최근 기록부터 거슬러 센 연속 출석 횟수 (참석·조퇴)
  final int currentStreak;

  /// 이번 시즌 최고 연속 출석 횟수
  final int bestStreak;

  /// 가장 최근 기록이 오랜만의 참석이면, 직전 참석 이후 몇 주 만인지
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

    int? returnedAfterWeeks;
    if (sorted.isNotEmpty && attended(sorted.last)) {
      final previous = sorted.reversed.skip(1).where(attended).firstOrNull;
      final latestDate = DateTime.tryParse(sorted.last.date);
      final previousDate =
          previous == null ? null : DateTime.tryParse(previous.date);
      if (latestDate != null && previousDate != null) {
        final weeks = (latestDate.difference(previousDate).inDays / 7).round();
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
