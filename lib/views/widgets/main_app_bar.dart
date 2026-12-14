import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iggys_point/core/router/app_pages.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/core/util/utils.dart';
import 'package:iggys_point/presenters/contracts/main_contract.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:iggys_point/views/widgets/inactive_players_dialog.dart';

final mainAdminModeProvider = StateProvider<bool>((ref) => false);

/// 앱 전체에서 Ctrl+Shift+A로 관리자 모드를 켜고 끈다. 단축키는 이곳 한 곳에서만 처리한다.
class AdminShortcutScope extends HookConsumerWidget {
  const AdminShortcutScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    useEffect(() {
      bool handleKeyEvent(KeyEvent event) {
        if (event is KeyDownEvent &&
            HardwareKeyboard.instance.isControlPressed &&
            HardwareKeyboard.instance.isShiftPressed &&
            event.logicalKey == LogicalKeyboardKey.keyA) {
          ref.read(mainAdminModeProvider.notifier).update((on) => !on);
          return true;
        }
        return false;
      }

      HardwareKeyboard.instance.addHandler(handleKeyEvent);
      return () => HardwareKeyboard.instance.removeHandler(handleKeyEvent);
    }, const []);
    return child;
  }
}

class MainAppBar extends ConsumerWidget {
  const MainAppBar({
    super.key,
    required this.state,
    required this.isCapturing,
    required this.onCapture,
  });

  final MainState state;
  final bool isCapturing;
  final Future<void> Function(MainState) onCapture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool adminMode = ref.watch(mainAdminModeProvider);
    final String selectedSeason = ref.watch(selectedSeasonProvider);
    final isCurrentSeason = ref.watch(isCurrentSeasonProvider);

    return SliverAppBar(
      toolbarHeight: 70,
      backgroundColor: BRColors.greenB2,
      centerTitle: true,
      title: PopupMenuButton<String>(
        onSelected: (String season) {
          ref.read(selectedSeasonProvider.notifier).state = season;
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '이기스 포인트 $selectedSeason',
              style: TextStyle(
                fontSize: 24.0.responsiveFontSize(context, minFontSize: 18),
                color: BRColors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_drop_down, color: Colors.white),
          ],
        ),
        itemBuilder: (BuildContext context) {
          return state.seasons
              .map((season) => PopupMenuItem<String>(
                    value: season,
                    child: Text('이기스 포인트 $season'),
                  ))
              .toList();
        },
      ),
      actions: !adminMode
          ? []
          : [
              const AdminModeChip(),
              const SizedBox(width: 8),
              IconButton(
                tooltip: '전체 목록 이미지 저장',
                icon: isCapturing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.camera_alt, color: Colors.white),
                onPressed: isCapturing ? null : () => onCapture(state),
              ),
              if (isCurrentSeason) ...[
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white)),
                  onPressed: () async {
                    final String? name = await _showPlayerNameDialog(context);
                    if (!context.mounted) return;
                    if (!(name?.isNotEmpty ?? false)) return;
                    try {
                      final presenter =
                          ref.read(mainPresenterProvider.notifier);
                      await presenter.addPlayer(name!);
                      if (context.mounted) {
                        ref.invalidate(mainPresenterProvider);
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                e.toString().replaceFirst('Exception: ', '')),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
                  child: Text(
                    '선수 추가',
                    style: TextStyle(
                      fontSize:
                          15.0.responsiveFontSize(context, minFontSize: 12),
                      color: Colors.white,
                    ),
                  ),
                ),
                SizedBox(
                    width: 10.0.responsiveFontSize(context, minFontSize: 8)),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white)),
                  onPressed: () {
                    context
                        .pushNamed(
                      AppPage.recordAdd.name,
                    )
                        .then((_) {
                      if (context.mounted) {
                        ref.invalidate(mainPresenterProvider);
                      }
                    });
                  },
                  child: Text(
                    '기록 추가',
                    style: TextStyle(
                      fontSize:
                          15.0.responsiveFontSize(context, minFontSize: 12),
                      color: Colors.white,
                    ),
                  ),
                ),
                SizedBox(
                    width: 10.0.responsiveFontSize(context, minFontSize: 8)),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white)),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => InactivePlayersDialog(
                        onRestored: () {
                          if (context.mounted) {
                            ref.invalidate(mainPresenterProvider);
                          }
                        },
                      ),
                    );
                  },
                  child: Text(
                    '휴면 선수',
                    style: TextStyle(
                      fontSize:
                          15.0.responsiveFontSize(context, minFontSize: 12),
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 50),
              ],
            ],
    );
  }

  Future<String?> _showPlayerNameDialog(BuildContext context) {
    return showDialog<String>(
      context: context,
      builder: (context) => HookBuilder(builder: (context) {
        final controller = useTextEditingController();
        return AlertDialog(
          title: const Text('선수 이름 입력'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: '이름을 입력하세요'),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('취소'),
            ),
            TextButton(
              onPressed: () {
                final name = controller.text.trim();
                if (name.isNotEmpty) {
                  Navigator.of(context).pop(name);
                }
              },
              child: const Text('확인'),
            ),
          ],
        );
      }),
    );
  }
}

/// 관리자 모드가 켜져 있음을 알리고, 누르면 끈다.
class AdminModeChip extends ConsumerWidget {
  const AdminModeChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ActionChip(
      avatar: const Icon(Icons.lock_open, size: 16, color: BRColors.greenB2),
      label: const Text('관리자 모드 ✕'),
      tooltip: '눌러서 관리자 모드 끄기',
      labelStyle: const TextStyle(
        color: Colors.black87,
        fontSize: 13,
        fontWeight: FontWeight.bold,
      ),
      backgroundColor: BRColors.white,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
      onPressed: () => ref.read(mainAdminModeProvider.notifier).state = false,
    );
  }
}
