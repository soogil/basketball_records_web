import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/core/util/utils.dart';
import 'package:iggys_point/models/record_model.dart';
import 'package:iggys_point/presenters/contracts/player_detail_contract.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:iggys_point/presenters/player_detail_presenter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:iggys_point/views/widgets/player_total_score_view.dart';
import 'package:iggys_point/views/widgets/record_table_row.dart';

enum _ArchiveAction { archive, delete }

final _adminModeProvider = StateProvider.autoDispose<bool>((ref) => false);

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
    bool handleKeyEvent(KeyEvent event) {
      if (event is KeyDownEvent &&
          HardwareKeyboard.instance.isControlPressed &&
          HardwareKeyboard.instance.isShiftPressed &&
          event.logicalKey == LogicalKeyboardKey.keyA) {
        ref.read(_adminModeProvider.notifier).state = true;
        return true;
      }
      return false;
    }

    useEffect(() {
      HardwareKeyboard.instance.addHandler(handleKeyEvent);
      return () => HardwareKeyboard.instance.removeHandler(handleKeyEvent);
    }, []);

    final presenterState =
        ref.watch(playerDetailPresenterProvider(playerId, season: season));

    return Scaffold(
      appBar: _appBar(context, ref, isManaging),
      body: presenterState.when(
        data: (data) => _body(context, data, ref),
        error: (error, _) => Center(child: Text('기록을 불러오지 못했습니다: $error')),
        loading: () =>
            Center(child: CircularProgressIndicator(color: BRColors.greyDa)),
      ),
    );
  }

  PreferredSizeWidget _appBar(
      BuildContext context, WidgetRef ref, ValueNotifier<bool> isManaging) {
    final adminMode = ref.watch(_adminModeProvider);
    final viewedSeason = season ?? ref.watch(selectedSeasonProvider);
    final isCurrentSeason = viewedSeason == ref.watch(currentSeasonProvider);

    return AppBar(
      toolbarHeight: 70,
      centerTitle: true,
      backgroundColor: BRColors.greenB2,
      title: Text(
        '$playerName 기록',
        style: TextStyle(
          fontSize: 24.0.responsiveFontSize(context, minFontSize: 18),
          color: BRColors.white,
        ),
      ),
      actions: !adminMode || !isCurrentSeason
          ? []
          : [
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

                          final presenter = ref.read(
                              playerDetailPresenterProvider(playerId,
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
                                    content:
                                        Text('선수 정보를 변경하지 못했습니다. 다시 시도하세요.')));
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
    );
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
    final int selectedSeason =
        int.parse(season ?? ref.read(selectedSeasonProvider));
    final List<PlayerRecordColumn> columns = selectedSeason >= 2026
        ? PlayerRecordColumn.currentYearColumns
        : PlayerRecordColumn.allColumns;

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
