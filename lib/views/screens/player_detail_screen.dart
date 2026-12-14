import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/core/config/season_rules.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/core/util/utils.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/models/record_model.dart';
import 'package:iggys_point/presenters/contracts/player_detail_contract.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:iggys_point/presenters/player_detail_presenter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:iggys_point/views/widgets/main_app_bar.dart';
import 'package:iggys_point/views/widgets/player_total_score_view.dart';
import 'package:iggys_point/views/widgets/record_edit_dialog.dart';
import 'package:iggys_point/views/widgets/record_table_row.dart';

enum _ArchiveAction { archive, delete }

class PlayerDetailScreen extends HookConsumerWidget {
  const PlayerDetailScreen({
    super.key,
    required this.playerId,
    required this.playerName,
    this.season,
  });

  final String playerId;
  final String playerName;
  final String? season;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isManaging = useState(false);
    final presenterState =
        ref.watch(playerDetailPresenterProvider(playerId, season: season));

    return Scaffold(
      backgroundColor: BRColors.white,
      appBar: _appBar(context, ref, isManaging),
      body: presenterState.when(
        data: (data) => _body(context, data, ref),
        error: (error, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('기록을 불러오지 못했습니다.'),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('다시 시도'),
                onPressed: () => ref.invalidate(
                    playerDetailPresenterProvider(playerId, season: season)),
              ),
            ],
          ),
        ),
        loading: () =>
            Center(child: CircularProgressIndicator(color: BRColors.greenB2)),
      ),
    );
  }

  PreferredSizeWidget _appBar(
      BuildContext context, WidgetRef ref, ValueNotifier<bool> isManaging) {
    final adminMode = _isAdminMode(ref);
    final viewedSeason = season ?? ref.watch(selectedSeasonProvider);
    final isCurrentSeason = viewedSeason == ref.watch(currentSeasonProvider);

    return AppBar(
      toolbarHeight: 70,
      centerTitle: true,
      backgroundColor: BRColors.greenB2,
      // 기본 뒤로 버튼은 'Back' 툴팁이 떠서 툴팁 없는 버튼으로 직접 만든다.
      automaticallyImplyLeading: false,
      leading: Navigator.of(context).canPop()
          ? IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).maybePop(),
            )
          : null,
      title: Text(
        '$playerName 기록',
        style: TextStyle(
          fontSize: 24.0.responsiveFontSize(context, minFontSize: 18),
          color: BRColors.white,
        ),
      ),
      actions: [
        if (adminMode) ...[
          const AdminModeChip(),
          const SizedBox(width: 12),
        ],
        if (adminMode && isCurrentSeason) ...[
          OutlinedButton(
            style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.white)),
            onPressed: isManaging.value
                ? null
                : () async {
                    isManaging.value = true;
                    try {
                      final _ArchiveAction? action =
                          await _showArchivePlayerDialog(context);

                      if (!context.mounted || action == null) return;

                      final presenter = ref.read(playerDetailPresenterProvider(
                              playerId,
                              season: season)
                          .notifier);

                      if (action == _ArchiveAction.archive) {
                        await presenter.archivePlayer(playerId);
                      } else if (action == _ArchiveAction.delete) {
                        await presenter.removePlayer(playerId);
                      }

                      if (context.mounted) {
                        Navigator.pop(context, true);
                      }
                    } catch (error) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('선수 정보를 변경하지 못했습니다. 다시 시도하세요.')));
                      }
                    } finally {
                      if (context.mounted) isManaging.value = false;
                    }
                  },
            child: Text(
              '선수 관리',
              style: TextStyle(
                fontSize: 15.0.responsiveFontSize(context, minFontSize: 12),
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 50),
        ],
      ],
    );
  }

  bool _isAdminMode(WidgetRef ref) => ref.watch(mainAdminModeProvider);

  Future<void> _editRecord(
      BuildContext context, WidgetRef ref, RecordModel record) async {
    final PlayerRecordInput? input = await showRecordEditDialog(
      context,
      playerId: playerId,
      playerName: playerName,
      record: record,
      showWinScore: !isAttendanceOnlySeason(ref.read(currentSeasonProvider)),
    );
    if (input == null || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(
              playerDetailPresenterProvider(playerId, season: season).notifier)
          .updateRecord(record.date, input);
      // 메인 화면의 총점·순위도 수정된 기록을 반영하도록 갱신한다.
      ref.invalidate(mainPresenterProvider);
      messenger
          .showSnackBar(SnackBar(content: Text('${record.date} 기록을 수정했습니다.')));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('기록을 수정하지 못했습니다: $error')));
    }
  }

  Future<_ArchiveAction?> _showArchivePlayerDialog(BuildContext context) {
    return showDialog<_ArchiveAction>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            '$playerName 선수 관리',
            style: TextStyle(
              fontSize: 19.0.responsiveFontSize(context, minFontSize: 15),
            ),
          ),
          content: Text(
            '비활성화하면 명단에서 제외되며\n나중에 복구할 수 있습니다.',
            style: TextStyle(
              fontSize: 16.0.responsiveFontSize(context, minFontSize: 13),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                '취소',
                style: TextStyle(
                  fontSize: 15.0.responsiveFontSize(context, minFontSize: 12),
                ),
              ),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(context).pop(_ArchiveAction.archive),
              child: Text(
                '비활성화',
                style: TextStyle(
                  fontSize: 15.0.responsiveFontSize(context, minFontSize: 12),
                  color: Colors.orange,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(_ArchiveAction.delete),
              child: Text(
                '완전 삭제',
                style: TextStyle(
                  fontSize: 15.0.responsiveFontSize(context, minFontSize: 12),
                  color: Colors.red,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _body(BuildContext context, PlayerDetailState state, WidgetRef ref) {
    final String viewedSeason = season ?? ref.read(selectedSeasonProvider);
    final List<PlayerRecordColumn> columns =
        isAttendanceOnlySeason(viewedSeason)
            ? PlayerRecordColumn.currentYearColumns
            : PlayerRecordColumn.allColumns;
    final bool canEdit =
        _isAdminMode(ref) && viewedSeason == ref.watch(currentSeasonProvider);

    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverStickyHeader(
                header: RecordTableHeader(columns: columns),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final record = state.records[index];
                      return RecordTableRow(
                        record: record,
                        index: index,
                        columns: columns,
                        onTap: canEdit
                            ? () => _editRecord(context, ref, record)
                            : null,
                      );
                    },
                    childCount: state.records.length,
                  ),
                ),
              ),
            ],
          ),
        ),
        PlayerTotalScoreView(records: state.records, columns: columns),
      ],
    );
  }
}
