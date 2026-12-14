import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iggys_point/core/config/season_rules.dart';
import 'package:iggys_point/core/router/app_pages.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/core/util/utils.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:iggys_point/views/widgets/player_table_cells.dart';

/// 선택한 시즌에 보여줄 열 (승점 없는 시즌은 승점·총점 열을 뺀다)
List<PlayerColumn> playerColumnsFor(String season) =>
    isAttendanceOnlySeason(season)
        ? PlayerColumn.currentYearColumns
        : PlayerColumn.allColumns;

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

    return Row(
      children: columns.map((col) {
        final isSorted = sortColumn == col;
        final canSort = onSort != null && col != PlayerColumn.rank;
        final label = Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.max,
          children: [
            Text(
              col.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16.0.responsiveFontSize(context, minFontSize: 12),
              ),
            ),
            if (isSorted) ...[
              const SizedBox(width: 2),
              Icon(
                sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
                size: 20.0.responsiveFontSize(context, minFontSize: 13),
                color: Colors.black,
              ),
            ],
          ],
        );

        return Expanded(
          flex: col.flex,
          child: Container(
            color: BRColors.greenCf,
            height: 50,
            child: canSort
                ? InkWell(onTap: () => onSort!(col), child: label)
                : label,
          ),
        );
      }).toList(),
    );
  }
}

class PlayerTableRow extends ConsumerWidget {
  const PlayerTableRow({
    super.key,
    required this.player,
    required this.index,
    required this.rank,
  });

  final PlayerModel player;

  /// 줄무늬 색을 정하는 표시 순서
  final int index;
  final int rank;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isCurrentSeason = ref.watch(isCurrentSeasonProvider);
    final String selectedSeason = ref.watch(selectedSeasonProvider);
    final columns = playerColumnsFor(selectedSeason);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: 50,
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
      tileColor: index.isEven ? BRColors.greyDa : BRColors.whiteE8,
      title: Row(
        mainAxisSize: MainAxisSize.max,
        children: columns
            .map(
              (col) => Expanded(
                flex: col.flex,
                child: col == PlayerColumn.accumulatedScore
                    ? PlayerAccumulatedCell(
                        player: player,
                        isCurrentSeason: isCurrentSeason,
                      )
                    : Text(
                        player.valueByColumn(col, rank: rank),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: BRColors.black,
                          fontSize:
                              18.0.responsiveFontSize(context, minFontSize: 13),
                        ),
                      ),
              ),
            )
            .toList(),
      ),
    );
  }
}
