import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iggys_point/core/config/season_rules.dart';
import 'package:iggys_point/core/router/app_pages.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/core/util/utils.dart';
import 'package:iggys_point/models/attendance_summary.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:iggys_point/views/widgets/player_table_cells.dart';
import 'package:iggys_point/views/widgets/unit_value_text.dart';

/// 선택한 시즌에 보여줄 열 (승점 없는 시즌은 승점·총점 열을 뺀다)
List<PlayerColumn> playerColumnsFor(String season) =>
    isAttendanceOnlySeason(season)
        ? PlayerColumn.currentYearColumns
        : PlayerColumn.allColumns;

/// 이름 열은 왼쪽 정렬, 나머지는 가운데 정렬
Alignment _alignOf(PlayerColumn column) =>
    column == PlayerColumn.name ? Alignment.centerLeft : Alignment.center;

const _namePadding = EdgeInsets.only(left: 12);

/// 이 폭 이상이면 이름 옆 표시를 글자로 풀어 쓴다.
const double _roomyNameWidth = 190;

class PlayerTableHeader extends ConsumerWidget {
  const PlayerTableHeader({
    super.key,
    required this.sortColumn,
    required this.sortAscending,
    this.onSort,
  });

  final PlayerColumn sortColumn;
  final bool sortAscending;

  /// null이면 정렬할 수 없는 머리글 (이미지 저장용)
  final void Function(PlayerColumn column)? onSort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final columns = playerColumnsFor(ref.watch(selectedSeasonProvider));
    final fontSize = 14.0.responsiveFontSize(context, minFontSize: 11);

    return Container(
      height: 48,
      color: BRColors.tableHeaderBg,
      child: Row(
        children: columns.map((col) {
          final isSorted = sortColumn == col;
          final canSort = onSort != null && col != PlayerColumn.rank;
          final color = isSorted ? BRColors.accent : BRColors.inkMuted;
          final label = Padding(
            padding: col == PlayerColumn.name ? _namePadding : EdgeInsets.zero,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    col.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: fontSize,
                      height: 1.2,
                      color: color,
                      fontWeight: isSorted ? FontWeight.bold : FontWeight.w600,
                    ),
                  ),
                ),
                if (isSorted) ...[
                  const SizedBox(width: 2),
                  Icon(
                    sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
                    size: fontSize + 2,
                    color: color,
                  ),
                ],
              ],
            ),
          );

          return Expanded(
            flex: col.flex,
            child: canSort
                ? InkWell(
                    onTap: () => onSort!(col),
                    child: Align(alignment: _alignOf(col), child: label),
                  )
                : Align(alignment: _alignOf(col), child: label),
          );
        }).toList(),
      ),
    );
  }
}

class PlayerTableRow extends ConsumerWidget {
  const PlayerTableRow({
    super.key,
    required this.player,
    required this.index,
    required this.rank,
    required this.sortColumn,
    this.summary,
  });

  final PlayerModel player;

  /// 표시 순서
  final int index;
  final int rank;

  /// 정렬 중인 열은 값을 강조한다.
  final PlayerColumn sortColumn;

  /// 연속 출석·복귀 요약. 현재 시즌만 있다.
  final AttendanceSummary? summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isCurrentSeason = ref.watch(isCurrentSeasonProvider);
    final String selectedSeason = ref.watch(selectedSeasonProvider);
    final columns = playerColumnsFor(selectedSeason);

    return Material(
      color: BRColors.white,
      child: InkWell(
        hoverColor: BRColors.accent.withValues(alpha: 0.05),
        onTap: () => context.pushNamed(
          AppPage.playerDetail.name,
          pathParameters: {'playerId': player.id},
          queryParameters: {'name': player.name, 'season': selectedSeason},
        ).then((refresh) {
          if (!context.mounted) return;
          if ((refresh as bool?) ?? false) {
            ref.invalidate(mainPresenterProvider);
          }
        }),
        child: Container(
          height: 56,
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
                    child: _cell(context, col, isCurrentSeason),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, PlayerColumn col, bool isCurrentSeason) {
    switch (col) {
      case PlayerColumn.rank:
        // 이름순으로 볼 때는 순위가 아니라 표시 순서라 메달을 붙이지 않는다.
        return _RankBadge(
          rank: rank,
          showMedal: sortColumn != PlayerColumn.name,
        );
      case PlayerColumn.name:
        final streak = summary?.currentStreak ?? 0;
        final returnedWeeks = summary?.returnedAfterWeeks;
        return LayoutBuilder(builder: (context, constraints) {
          // 이름 칸이 넉넉하면 '6주 연속 출석'처럼 풀어 쓰고, 좁으면 아이콘과 숫자만 보여준다.
          final roomy = constraints.maxWidth >= _roomyNameWidth;
          return Padding(
            padding: _namePadding,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // 이름은 줄이지 않고, 자리가 모자라면 옆 표시를 작게 줄인다.
                Text(
                  player.name,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 16.0.responsiveFontSize(context, minFontSize: 14),
                    fontWeight: FontWeight.bold,
                    color: BRColors.ink,
                  ),
                ),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // 2주 이상 연속 출석 중이면 불꽃과 횟수를 붙인다.
                        if (streak >= 2)
                          _NameBadge(
                            icon: Icons.local_fire_department,
                            color: const Color(0xFFEF6C00),
                            text: roomy ? '$streak주 연속 출석' : '$streak',
                          ),
                        // 3주 이상 쉬었다가 가장 최근에 나왔으면 복귀 표시를 붙인다.
                        if (returnedWeeks != null)
                          _NameBadge(
                            icon: Icons.waving_hand,
                            color: const Color(0xFFF2A93B),
                            text: roomy
                                ? '$returnedWeeks주 만에 출석'
                                : '$returnedWeeks',
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        });
      case PlayerColumn.accumulatedScore:
        return PlayerAccumulatedCell(
          player: player,
          isCurrentSeason: isCurrentSeason,
        );
      case PlayerColumn.totalScore:
      case PlayerColumn.attendanceScore:
      case PlayerColumn.winScore:
      case PlayerColumn.winRate:
        return UnitValueText.parse(
          player.valueByColumn(col),
          highlighted: col == sortColumn,
        );
    }
  }
}

/// 1~3위는 금·은·동 원형 배지, 나머지는 숫자만 보여준다.
class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.rank, required this.showMedal});

  final int rank;
  final bool showMedal;

  @override
  Widget build(BuildContext context) {
    final fontSize = 14.0.responsiveFontSize(context, minFontSize: 12);
    final medal = !showMedal
        ? null
        : switch (rank) {
            1 => BRColors.gold,
            2 => BRColors.silver,
            3 => BRColors.bronze,
            _ => null,
          };
    if (medal == null) {
      return Text(
        '$rank',
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          color: BRColors.inkMuted,
        ),
      );
    }
    final size = 26.0.responsiveFontSize(context, minFontSize: 22);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: medal, shape: BoxShape.circle),
      child: Text(
        '$rank',
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          color: BRColors.white,
        ),
      ),
    );
  }
}

/// 이름 옆에 붙는 작은 표시 (연속 출석, 복귀)
class _NameBadge extends StatelessWidget {
  const _NameBadge({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 1),
          Text(
            text,
            style: TextStyle(
              fontSize: 12.0.responsiveFontSize(context, minFontSize: 10),
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
