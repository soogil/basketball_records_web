import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/presenters/main_presenter.dart';

class InactivePlayersDialog extends HookConsumerWidget {
  const InactivePlayersDialog({super.key, required this.onRestored});
  final VoidCallback onRestored;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playersState = useState<List<PlayerModel>?>(null);
    final loadingState = useState<bool>(true);
    final errorState = useState<String?>(null);
    final restoringId = useState<String?>(null);
    final requestVersion = useRef(0);

    Future<void> loadPlayers() async {
      final version = ++requestVersion.value;
      loadingState.value = true;
      errorState.value = null;
      try {
        final players =
            await ref.read(mainPresenterProvider.notifier).getInactivePlayers();
        if (!context.mounted || version != requestVersion.value) return;
        playersState.value = players;
      } catch (error) {
        if (!context.mounted || version != requestVersion.value) return;
        errorState.value = '휴면 선수 목록을 불러오지 못했습니다.';
      } finally {
        if (context.mounted && version == requestVersion.value) {
          loadingState.value = false;
        }
      }
    }

    useEffect(() {
      loadPlayers();
      return null;
    }, const []);

    Future<void> restore(String playerId) async {
      if (restoringId.value != null) return;
      restoringId.value = playerId;
      try {
        await ref.read(mainPresenterProvider.notifier).restorePlayer(playerId);
        if (!context.mounted) return;
        onRestored();
        if (context.mounted) await loadPlayers();
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('선수를 복귀시키지 못했습니다. 다시 시도하세요.')));
        }
      } finally {
        if (context.mounted) restoringId.value = null;
      }
    }

    return AlertDialog(
      title: const Text('휴면 선수 목록'),
      content: loadingState.value
          ? const SizedBox(
              height: 100,
              child: Center(child: CircularProgressIndicator()),
            )
          : errorState.value != null
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(errorState.value!),
                  TextButton(
                      onPressed: loadPlayers, child: const Text('다시 시도')),
                ])
              : (playersState.value ?? []).isEmpty
                  ? const Text('휴면 선수가 없습니다.')
                  : SizedBox(
                      width: 320,
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: playersState.value!.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final player = playersState.value![index];
                          return ListTile(
                            title: Text(player.name),
                            trailing: TextButton(
                              onPressed: restoringId.value != null
                                  ? null
                                  : () => restore(player.id),
                              child: Text(restoringId.value == player.id
                                  ? '복귀 중'
                                  : '복귀'),
                            ),
                          );
                        },
                      ),
                    ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('닫기'),
        ),
      ],
    );
  }
}
