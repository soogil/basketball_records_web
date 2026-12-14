import 'dart:ui' as ui;
import 'package:iggys_point/core/platform/browser.dart' as browser;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/presenters/contracts/main_contract.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:iggys_point/core/theme/br_color.dart';

import 'package:iggys_point/views/widgets/main_app_bar.dart';
import 'package:iggys_point/views/widgets/player_table_row.dart';

class MainScreen extends HookConsumerWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final captureKey = useMemoized(() => GlobalKey());
    final isCapturingState = useState<bool>(false);
    final captureState = useState<MainState?>(null);

    Future<void> captureFullList(MainState state) async {
      if (isCapturingState.value) return;
      final filename = '이기스포인트_${ref.read(selectedSeasonProvider)}.png';
      isCapturingState.value = true;
      captureState.value = state;

      await WidgetsBinding.instance.endOfFrame;
      await Future.delayed(const Duration(milliseconds: 80));

      try {
        if (!context.mounted) return;
        final boundary = captureKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
        if (boundary == null) return;

        final image = await boundary.toImage(pixelRatio: 2.0);
        try {
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          if (byteData != null && context.mounted) {
            browser.downloadPng(byteData.buffer.asUint8List(), filename);
          }
        } finally {
          image.dispose();
        }
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('이미지 저장에 실패했습니다. 다시 시도하세요.')));
        }
      } finally {
        if (context.mounted) {
          isCapturingState.value = false;
          captureState.value = null;
        }
      }
    }

    /// 당겨서 새로고침: 페이지는 그대로 두고 선수 목록만 다시 불러온다.
    Future<void> refresh() async {
      ref.invalidate(mainPresenterProvider);
      try {
        await ref.read(mainPresenterProvider.future);
      } catch (_) {
        // 실패하면 화면에 오류와 다시 시도 버튼이 표시된다.
      }
    }

    final presenterState = ref.watch(mainPresenterProvider);
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: BRColors.white,
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: refresh,
            child: presenterState.when(
              skipLoadingOnReload: true,
              data: (state) => CustomScrollView(
                physics: const ClampingScrollPhysics(),
                slivers: [
                  MainAppBar(
                    state: state,
                    isCapturing: isCapturingState.value,
                    onCapture: captureFullList,
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.only(bottom: 32),
                    sliver: SliverStickyHeader(
                      header: PlayerTableHeader(
                        sortColumn: state.sortColumn,
                        sortAscending: state.sortAscending,
                        onSort: ref
                            .read(mainPresenterProvider.notifier)
                            .sortPlayersOnTable,
                      ),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          for (final (index, player) in state.players.indexed)
                            PlayerTableRow(
                              player: player,
                              index: index,
                              rank: state.ranks[index],
                              sortColumn: state.sortColumn,
                              summary: state.summaries[player.id],
                            ),
                        ]),
                      ),
                    ),
                  ),
                ],
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => _LoadError(
                onRetry: () => ref.invalidate(mainPresenterProvider),
              ),
            ),
          ),
          if (isCapturingState.value && captureState.value != null)
            Positioned(
              left: -(screenWidth + 100),
              top: 0,
              width: screenWidth,
              child: RepaintBoundary(
                key: captureKey,
                child: Container(
                  color: BRColors.white,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PlayerTableHeader(
                        sortColumn: captureState.value!.sortColumn,
                        sortAscending: captureState.value!.sortAscending,
                      ),
                      for (final (index, player)
                          in captureState.value!.players.indexed)
                        PlayerTableRow(
                          player: player,
                          index: index,
                          rank: captureState.value!.ranks[index],
                          sortColumn: captureState.value!.sortColumn,
                          summary: captureState.value!.summaries[player.id],
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 불러오기 실패 화면. 오류 원문 대신 안내와 다시 시도 버튼을 보여준다.
class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('선수 목록을 불러오지 못했습니다.'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh),
            label: const Text('다시 시도'),
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}
