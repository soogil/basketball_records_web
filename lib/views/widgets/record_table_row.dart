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

  Widget _cell(BuildContext context, PlayerRecordColumn col) {
    switch (col) {
      case PlayerRecordColumn.date:
        return Padding(
          padding: _datePadding,
          child: _DateText(date: record.date, editable: onTap != null),
        );
      case PlayerRecordColumn.attendanceScore:
        return AttendanceBadge(score: record.attendanceScore);
      case PlayerRecordColumn.totalGames:
        return UnitValueText(number: '${record.totalGames}', unit: '경기');
      case PlayerRecordColumn.winningGames:
        return UnitValueText(
            number: formatGames(record.winningGames), unit: '경기');
      case PlayerRecordColumn.winScore:
        return UnitValueText(number: '${record.winScore}', unit: '점');
    }
  }
}

/// 2.0은 2로, 1.5는 1.5로 보여준다.
String formatGames(num value) =>
    value % 1 == 0 ? '${value.toInt()}' : value.toStringAsFixed(1);

/// 'yyyy-MM-dd' 날짜 뒤에 요일을 작게 붙이고, 수정할 수 있으면 연필 아이콘을 보여준다.
class _DateText extends StatelessWidget {
  const _DateText({required this.date, required this.editable});

  final String date;
  final bool editable;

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
                  color: BRColors.ink,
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

/// 출석 점수를 참석·조퇴·결석·노쇼 색 배지로 보여준다.
class AttendanceBadge extends StatelessWidget {
  const AttendanceBadge({super.key, required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (score) {
      >= 15 => ('참석', const Color(0xFF2E7D32)),
      > 0 => ('조퇴', const Color(0xFFEF6C00)),
      0 => ('결석', BRColors.inkMuted),
      _ => ('노쇼', const Color(0xFFC62828)),
    };
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(
              text: label,
              style: TextStyle(
                fontSize: 12.0.responsiveFontSize(context, minFontSize: 11),
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            TextSpan(
              text: ' $score',
              style: TextStyle(
                fontSize: 14.0.responsiveFontSize(context, minFontSize: 12),
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ]),
          maxLines: 1,
        ),
      ),
    );
  }
}
