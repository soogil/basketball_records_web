import 'package:flutter/material.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/core/util/utils.dart';
import 'package:iggys_point/models/record_model.dart';
import 'package:iggys_point/views/widgets/unit_value_text.dart';

/// 날짜 열은 왼쪽 정렬, 나머지는 가운데 정렬
Alignment _alignOf(PlayerRecordColumn column) =>
    column == PlayerRecordColumn.date ? Alignment.centerLeft : Alignment.center;

const _datePadding = EdgeInsets.only(left: 16);

class RecordTableHeader extends StatelessWidget {
  const RecordTableHeader({super.key, required this.columns});

  final List<PlayerRecordColumn> columns;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      color: BRColors.tableHeaderBg,
      child: Row(
        children: [
          for (final col in columns)
            Expanded(
              flex: col.flex,
              child: Align(
                alignment: _alignOf(col),
                child: Padding(
                  padding: col == PlayerRecordColumn.date
                      ? _datePadding
                      : EdgeInsets.zero,
                  child: Text(
                    col.label,
                    style: TextStyle(
                      fontSize:
                          14.0.responsiveFontSize(context, minFontSize: 11),
                      fontWeight: FontWeight.w600,
                      color: BRColors.inkMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class RecordTableRow extends StatelessWidget {
  const RecordTableRow({
    super.key,
    required this.record,
    required this.index,
    required this.columns,
    this.onTap,
  });

  final RecordModel record;
  final int index;
  final List<PlayerRecordColumn> columns;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BRColors.white,
      child: InkWell(
        onTap: onTap,
        hoverColor: BRColors.accent.withValues(alpha: 0.05),
        child: Container(
          height: 52,
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: BRColors.tableLine)),
          ),
          child: Row(
            children: [
              for (final col in columns)
                Expanded(
                  flex: col.flex,
                  child: Align(
                    alignment: _alignOf(col),
                    child: _cell(context, col),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 결석한 날은 행 전체를 흐리게 해서 참석한 날이 눈에 띄게 한다.
  bool get _isAbsent => record.attendanceScore == 0;

  Widget _cell(BuildContext context, PlayerRecordColumn col) {
    // 0은 흐리게 보여 실제 경기·승리가 있는 날이 잘 보이게 한다.
    Widget value(num number, String text, String unit) => UnitValueText(
          number: text,
          unit: unit,
          color: _isAbsent || number == 0 ? BRColors.inkMuted : null,
        );

    switch (col) {
      case PlayerRecordColumn.date:
        return Padding(
          padding: _datePadding,
          child: _DateText(
            date: record.date,
            editable: onTap != null,
            dimmed: _isAbsent,
          ),
        );
      case PlayerRecordColumn.attendanceScore:
        return AttendanceText(score: record.attendanceScore);
      case PlayerRecordColumn.totalGames:
        return value(record.totalGames, '${record.totalGames}', '경기');
      case PlayerRecordColumn.winningGames:
        return value(
            record.winningGames, formatGames(record.winningGames), '경기');
      case PlayerRecordColumn.winScore:
        return value(record.winScore, '${record.winScore}', '점');
    }
  }
}

/// 2.0은 2로, 1.5는 1.5로 보여준다.
String formatGames(num value) =>
    value % 1 == 0 ? '${value.toInt()}' : value.toStringAsFixed(1);

/// 'yyyy-MM-dd' 날짜 뒤에 요일을 작게 붙이고, 수정할 수 있으면 연필 아이콘을 보여준다.
class _DateText extends StatelessWidget {
  const _DateText({
    required this.date,
    required this.editable,
    required this.dimmed,
  });

  final String date;
  final bool editable;
  final bool dimmed;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context) {
    final parsed = DateTime.tryParse(date);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                text: date,
                style: TextStyle(
                  fontSize: 16.0.responsiveFontSize(context, minFontSize: 13),
                  fontWeight: FontWeight.w600,
                  color: dimmed ? BRColors.inkMuted : BRColors.ink,
                ),
              ),
              if (parsed != null)
                TextSpan(
                  text: ' (${_weekdays[parsed.weekday - 1]})',
                  style: TextStyle(
                    fontSize: 12.0.responsiveFontSize(context, minFontSize: 10),
                    color: BRColors.inkMuted,
                  ),
                ),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (editable) ...[
          const SizedBox(width: 6),
          const Icon(Icons.edit, size: 15, color: BRColors.inkMuted),
        ],
      ],
    );
  }
}

/// 출석 점수. 조퇴·노쇼만 앞에 색 글자를 붙이고, 결석(0점)은 흐리게 보여준다.
class AttendanceText extends StatelessWidget {
  const AttendanceText({super.key, required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final (String? label, Color? color) = switch (score) {
      >= 15 => (null, null),
      > 0 => ('조퇴', const Color(0xFFEF6C00)),
      0 => (null, BRColors.inkMuted),
      _ => ('노쇼', const Color(0xFFC62828)),
    };
    final number = UnitValueText(number: '$score', unit: '점', color: color);
    if (label == null) return number;

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13.0.responsiveFontSize(context, minFontSize: 11),
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(width: 4),
          number,
        ],
      ),
    );
  }
}
