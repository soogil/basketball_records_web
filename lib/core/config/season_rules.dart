/// 시즌 운영 규칙과 기준 시각을 한곳에서 관리한다.
library;

/// 이 시즌부터 승점을 없애고 출석 점수로 순위를 매긴다.
const int attendanceOnlySince = 2026;

/// 승점 없이 출석 점수만 쓰는 시즌인지.
bool isAttendanceOnlySeason(String season) =>
    (int.tryParse(season) ?? 0) >= attendanceOnlySince;

/// 이 시즌부터 메인 순위표 이름 옆에 연속 출석·복귀 표시를 보여준다.
const int attendanceBadgesSince = 2027;

/// 연속 출석·복귀 표시를 보여주는 시즌인지.
bool showsAttendanceBadges(String season) =>
    (int.tryParse(season) ?? 0) >= attendanceBadgesSince;

/// 한국 시간 기준 현재 시각.
/// 시즌 마감(매년 1월 1일 00:00 KST)과 같은 기준으로 연도와 날짜를 판단한다.
DateTime koreaNow() {
  final korea = DateTime.now().toUtc().add(const Duration(hours: 9));
  return DateTime(korea.year, korea.month, korea.day, korea.hour, korea.minute,
      korea.second);
}
