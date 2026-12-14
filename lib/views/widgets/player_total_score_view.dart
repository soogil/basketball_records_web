import 'package:flutter/material.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/core/util/utils.dart';
import 'package:iggys_point/models/record_model.dart';
import 'package:iggys_point/views/widgets/record_table_row.dart';
import 'package:iggys_point/views/widgets/unit_value_text.dart';

class PlayerTotalScoreView extends StatelessWidget {
  const PlayerTotalScoreView({
    super.key,
    required this.records,
    required this.columns,
  });

  final List<RecordModel> records;
  final List<PlayerRecordColumn> columns;

  @override
  Widget build(BuildContext context) {
    final Map<PlayerRecordColumn, num> totals = {};
    for (final col in PlayerRecordColumn.values) {
      switch (col) {
        case PlayerRecordColumn.attendanceScore:
          totals[col] =
              records.fold<int>(0, (prev, r) => prev + r.attendanceScore);
          break;
        case PlayerRecordColumn.winScore:
          totals[col] = records.fold<int>(0, (prev, r) => prev + r.winScore);
          break;
        case PlayerRecordColumn.winningGames:
          totals[col] =
              records.fold<double>(0.0, (prev, r) => prev + r.winningGames);
          break;
        case PlayerRecordColumn.totalGames:
          totals[col] = records.fold<int>(0, (prev, r) => prev + r.totalGames);
          break;
        default:
          totals[col] = 0;
      }
    }

    // 참석·조퇴한 날만 센다. 결석(0)과 노쇼(-5)는 빼고 센다.
    final attendedDays = records.where((r) => r.attendanceScore > 0).length;

    Widget cell(PlayerRecordColumn col) {
      switch (col) {
        case PlayerRecordColumn.date:
          return Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Text(
              '참석 $attendedDays일',
              style: TextStyle(
                fontSize: 15.0.responsiveFontSize(context, minFontSize: 13),
                fontWeight: FontWeight.bold,
                color: BRColors.ink,
              ),
            ),
          );
        case PlayerRecordColumn.winningGames:
          return UnitValueText(
              number: formatGames(totals[col]!), unit: '경기', highlighted: true);
        case PlayerRecordColumn.totalGames:
          return UnitValueText(
              number: '${totals[col]!}', unit: '경기', highlighted: true);
        case PlayerRecordColumn.attendanceScore:
        case PlayerRecordColumn.winScore:
          return UnitValueText(
              number: '${totals[col]!}', unit: '점', highlighted: true);
      }
    }

    return Container(
      height: 56,
      decoration: const BoxDecoration(
        color: BRColors.tableHeaderBg,
        border: Border(top: BorderSide(color: BRColors.tableLine)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final col in columns)
              Expanded(
                flex: col.flex,
                child: Align(
                  alignment: col == PlayerRecordColumn.date
                      ? Alignment.centerLeft
                      : Alignment.center,
                  child: cell(col),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
