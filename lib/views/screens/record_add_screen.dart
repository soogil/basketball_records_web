import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/core/util/utils.dart';
import 'package:flutter/material.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/presenters/record_add_presenter.dart';
import 'package:iggys_point/presenters/main_presenter.dart';
import 'package:iggys_point/views/widgets/team_input_section.dart';

class RecordAddScreen extends HookConsumerWidget {
  const RecordAddScreen({
    super.key,
    required this.allPlayers,
  });

  final List<PlayerModel> allPlayers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final availablePlayers = useState<List<PlayerModel>>(
      List.from(allPlayers)..sort((a, b) => a.name.compareTo(b.name)),
    );
    final teams = useState<List<List<PlayerGameInput>>>([[], []]);
    final teamMetas = useMemoized(() => [TeamMeta(), TeamMeta()], []);
    final selectedTeam = useState<int>(0);
    final recordLookup = useState<AsyncValue<bool>>(const AsyncData(false));
    final lookupVersion = useRef(0);
    final isBusy = useState(false);
    final isCurrentSeason = ref.watch(isCurrentSeasonProvider);
    final selectedDate = useState<DateTime?>(null);
    final playerSearchController = useTextEditingController();
    final playerQuery = useState<String>('');

    void bindTeamInputListeners(int teamIdx) {
      final meta = teamMetas[teamIdx];
      meta.gamesController.addListener(() {
        final games = meta.gamesController.text;
        for (var player in teams.value[teamIdx]) {
          if (player.attendanceScore <= 0) continue;
          player.totalGamesController.text = games;
        }
      });
      meta.winsController.addListener(() {
        final wins = meta.winsController.text;
        for (var player in teams.value[teamIdx]) {
          if (player.attendanceScore <= 0) continue;
          player.winGamesController.text = wins;
        }
      });
      meta.scoreController.addListener(() {
        final score = meta.scoreController.text;
        for (var player in teams.value[teamIdx]) {
          if (player.attendanceScore <= 0) continue;
          player.winScoreController.text = score;
        }
      });
    }

    useEffect(() {
      for (int i = 0; i < teamMetas.length; i++) {
        bindTeamInputListeners(i);
      }
      return () {
        for (final team in teams.value) {
          for (final player in team) {
            player.dispose();
          }
        }
        for (var meta in teamMetas) {
          meta.dispose();
        }
      };
    }, []);

    useEffect(() {
      void listener() {
        playerQuery.value = playerSearchController.text.trim().toLowerCase();
      }

      playerSearchController.addListener(listener);
      return () => playerSearchController.removeListener(listener);
    }, [playerSearchController]);

    String formattedDate(DateTime? date) => date == null
        ? ''
        : '${date.year}-${date.month.toString().padLeft(2, '0')}'
            '-${date.day.toString().padLeft(2, '0')}';

    void addTeam() {
      if (teams.value.length < 3) {
        teamMetas.add(TeamMeta());
        teams.value = [...teams.value, []];
        bindTeamInputListeners(teams.value.length - 1);
      }
    }

    void removeTeam(int idx) {
      for (final player in teams.value[idx]) {
        player.dispose();
      }
      final removedPlayers = teams.value[idx].map((e) => e.player);
      availablePlayers.value = [...availablePlayers.value, ...removedPlayers]
        ..sort((a, b) => a.name.compareTo(b.name));

      final newTeams = List<List<PlayerGameInput>>.from(teams.value);
      newTeams.removeAt(idx);
      teams.value = newTeams;

      teamMetas[idx].dispose();
      teamMetas.removeAt(idx);

      if (selectedTeam.value >= teams.value.length) {
        selectedTeam.value = 0;
      }
    }

    void movePlayerToTeam(PlayerModel player) {
      if (!availablePlayers.value.contains(player)) return;

      final newAvailable = List<PlayerModel>.from(availablePlayers.value);
      newAvailable.remove(player);
      availablePlayers.value = newAvailable;

      final playerInput = PlayerGameInput(player: player);
      final meta = teamMetas[selectedTeam.value];
      playerInput.applyTeam(meta);

      final newTeams = List<List<PlayerGameInput>>.from(teams.value);
      newTeams[selectedTeam.value] = [
        ...newTeams[selectedTeam.value],
        playerInput
      ];
      teams.value = newTeams;
    }

    void removePlayerFromTeam(PlayerGameInput playerInput, int teamIdx) {
      final newTeams = List<List<PlayerGameInput>>.from(teams.value);
      newTeams[teamIdx] = List<PlayerGameInput>.from(newTeams[teamIdx])
        ..remove(playerInput);
      teams.value = newTeams;

      availablePlayers.value = [...availablePlayers.value, playerInput.player]
        ..sort((a, b) => a.name.compareTo(b.name));
      playerInput.dispose();
    }

    Future<void> showDialogMessage(String message) {
      return showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          contentPadding: const EdgeInsets.all(30),
          content: Text(message, style: const TextStyle(fontSize: 20)),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('확인'),
            ),
          ],
        ),
      );
    }

    Future<bool> showConfirmDialog(String message) async {
      return await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              contentPadding: const EdgeInsets.all(30),
              content: Text(
                message,
                style: TextStyle(
                  fontSize: 22.0.responsiveFontSize(context, minFontSize: 16),
                ),
              ),
              actions: [
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text(
                    '취소',
                    style: TextStyle(
                      fontSize:
                          17.0.responsiveFontSize(context, minFontSize: 11),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text(
                    '확인',
                    style: TextStyle(
                      fontSize:
                          17.0.responsiveFontSize(context, minFontSize: 11),
                    ),
                  ),
                ),
              ],
            ),
          ) ??
          false;
    }

    Future<void> checkDate(DateTime date) async {
      final version = ++lookupVersion.value;
      recordLookup.value = const AsyncLoading();
      try {
        final exists = await ref
            .read(recordAddPresenterProvider.notifier)
            .hasAnyRealRecordOnDate(formattedDate(date));
        if (context.mounted &&
            version == lookupVersion.value &&
            selectedDate.value == date) {
          recordLookup.value = AsyncData(exists);
        }
      } catch (error, stack) {
        if (context.mounted &&
            version == lookupVersion.value &&
            selectedDate.value == date) {
          recordLookup.value = AsyncError(error, stack);
        }
      }
    }

    String errorMessage(Object error) => error.toString().replaceFirst(
        RegExp(r'^(Bad state: |FormatException: |Exception: )'), '');

    Future<void> onSave() async {
      if (isBusy.value) return;
      final date = selectedDate.value;
      if (date == null) {
        await showDialogMessage('날짜를 선택하세요.');
        return;
      }
      if (recordLookup.value is! AsyncData<bool>) return;
      if (recordLookup.value.requireValue) {
        await showDialogMessage('해당 날짜에 기록이 있습니다.\n기록을 삭제하고 저장하세요.');
        return;
      }
      isBusy.value = true;
      try {
        final inputs = [
          for (final team in teams.value)
            for (final player in team) player.toRecordInput(),
        ];
        await ref.read(recordAddPresenterProvider.notifier).saveRecords(
              date,
              inputs,
              List.of(availablePlayers.value),
            );
        if (context.mounted) Navigator.pop(context);
      } catch (error) {
        if (context.mounted) await showDialogMessage(errorMessage(error));
      } finally {
        if (context.mounted) isBusy.value = false;
      }
    }

    Future<void> onRemove() async {
      if (isBusy.value) return;
      final date = selectedDate.value;
      if (date == null) return;
      isBusy.value = true;
      try {
        final confirmed = await showConfirmDialog('정말 삭제하시겠습니까?');
        if (!context.mounted || !confirmed) return;
        final success = await ref
            .read(recordAddPresenterProvider.notifier)
            .removeRecordFromDate(date);
        if (!context.mounted) return;
        if (!success) throw StateError('기록을 삭제하지 못했습니다. 다시 시도하세요.');
        recordLookup.value = const AsyncData(false);
        await showDialogMessage('${formattedDate(date)} 기록이 삭제됐습니다.');
      } catch (error) {
        if (context.mounted) await showDialogMessage(errorMessage(error));
      } finally {
        if (context.mounted) isBusy.value = false;
      }
    }

    Widget buildTeamGrid() {
      return LayoutBuilder(
        builder: (context, constraints) {
          final maxColumns = constraints.maxWidth >= 1020
              ? 3
              : constraints.maxWidth >= 680
                  ? 2
                  : 1;
          final itemCount =
              teams.value.length + (teams.value.length < 3 ? 1 : 0);
          final columns = itemCount < maxColumns ? itemCount : maxColumns;
          const spacing = 12.0;
          final cardWidth = columns == 1
              ? constraints.maxWidth
              : (constraints.maxWidth - spacing * (columns - 1)) / columns;

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: [
              for (int i = 0; i < teams.value.length; i++)
                SizedBox(
                  width: cardWidth,
                  child: TeamInputSection(
                    teamIndex: i,
                    team: teams.value[i],
                    meta: teamMetas[i],
                    isFirst: i == 0,
                    isLast: i == teams.value.length - 1,
                    isSelected: selectedTeam.value == i,
                    showDeleteButton: teams.value.length == 3 && i == 2,
                    onTap: () => selectedTeam.value = i,
                    onRemoveTeam: () => removeTeam(i),
                    onRemovePlayer: (p) => removePlayerFromTeam(p, i),
                    onAttendanceChanged: () => teams.value = [...teams.value],
                  ),
                ),
              if (teams.value.length < 3)
                SizedBox(
                  width: cardWidth,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: BRColors.black,
                      side: const BorderSide(color: BRColors.greenB2),
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('팀 추가'),
                    onPressed: addTeam,
                  ),
                ),
            ],
          );
        },
      );
    }

    Widget buildPlayerPicker() {
      final query = playerQuery.value;
      final filteredPlayers = availablePlayers.value
          .where((player) => player.name.toLowerCase().contains(query))
          .toList();

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: BRColors.whiteE8,
          border: Border.all(color: BRColors.greyDa),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '선수 추가',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: BRColors.greenCf,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('팀 ${selectedTeam.value + 1}'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: playerSearchController,
              decoration: InputDecoration(
                hintText: '선수 검색',
                isDense: true,
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: BRColors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            filteredPlayers.isEmpty
                ? const SizedBox(
                    height: 56,
                    child: Center(child: Text('추가할 선수가 없습니다.')),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: filteredPlayers
                        .map(
                          (player) => ActionChip(
                            backgroundColor: BRColors.greyDa,
                            label: Text(player.name),
                            onPressed: () => movePlayerToTeam(player),
                          ),
                        )
                        .toList(),
                  ),
            const SizedBox(height: 16),
            if (recordLookup.value.isLoading) const LinearProgressIndicator(),
            if (recordLookup.value.hasError)
              Row(children: [
                const Expanded(child: Text('기록 확인에 실패했습니다. 다시 확인하세요.')),
                TextButton(
                    onPressed: () => checkDate(selectedDate.value!),
                    child: const Text('다시 확인')),
              ]),
            SizedBox(
              height: 50,
              width: double.infinity,
              child: ElevatedButton(
                style:
                    ElevatedButton.styleFrom(backgroundColor: BRColors.greenCf),
                onPressed:
                    isBusy.value || recordLookup.value is! AsyncData<bool>
                        ? null
                        : onSave,
                child: const Text(
                  '저장',
                  style: TextStyle(fontSize: 15, color: BRColors.black),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (!isCurrentSeason) {
      return Scaffold(
          appBar: AppBar(title: const Text('기록 추가')),
          body: const Center(child: Text('과거 시즌은 조회만 할 수 있습니다.')));
    }

    return Scaffold(
      backgroundColor: BRColors.white,
      appBar: AppBar(
        toolbarHeight: 70,
        backgroundColor: BRColors.greenB2,
        title: Container(
          margin: const EdgeInsets.only(left: 30),
          width: 200,
          height: 50,
          child: InkWell(
            onTap: isBusy.value
                ? null
                : () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(DateTime.now().year, 1, 1),
                      lastDate: DateTime.now(),
                    );

                    if (context.mounted && date != null) {
                      selectedDate.value = date;
                      await checkDate(date);
                    }
                  },
            child: Row(
              children: [
                Expanded(
                    child: Text(
                  selectedDate.value == null
                      ? '날짜를 선택 하세요.'
                      : formattedDate(selectedDate.value),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: BRColors.white, fontSize: 20),
                )),
                const SizedBox(width: 5),
                const Icon(Icons.calendar_today,
                    color: BRColors.white, size: 25),
              ],
            ),
          ),
        ),
        actions: [
          if (selectedDate.value != null &&
              recordLookup.value.valueOrNull == true)
            Container(
              margin: const EdgeInsets.only(right: 30),
              height: 50,
              width: 200,
              child: ElevatedButton(
                style:
                    ElevatedButton.styleFrom(backgroundColor: BRColors.greenCf),
                onPressed: isBusy.value ? null : onRemove,
                child: Text(
                  '${formattedDate(selectedDate.value)} 기록 삭제',
                  style: const TextStyle(fontSize: 15, color: BRColors.black),
                ),
              ),
            ),
        ],
      ),
      body: AbsorbPointer(
          absorbing: isBusy.value,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 1100;

              return Padding(
                padding: EdgeInsets.all(isWide ? 24 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: isWide ? 4 : 3,
                      child: SingleChildScrollView(
                        child: buildTeamGrid(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    buildPlayerPicker(),
                  ],
                ),
              );
            },
          )),
    );
  }
}
