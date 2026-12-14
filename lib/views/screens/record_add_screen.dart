import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:iggys_point/core/config/season_rules.dart';
import 'package:iggys_point/core/router/app_pages.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/core/util/hangul_search.dart';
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
    // 기존 기록을 불러와 수정 중인 날짜 (null이면 새 기록 입력 중)
    final editingDate = useState<DateTime?>(null);
    final playerSearchController = useTextEditingController();
    final playerSearchFocus = useFocusNode();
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
      if (selectedTeam.value >= teams.value.length) selectedTeam.value = 0;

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

    void movePlayerBetweenTeams(
        PlayerGameInput playerInput, int fromIdx, int toIdx) {
      final newTeams = List<List<PlayerGameInput>>.from(teams.value);
      newTeams[fromIdx] = List<PlayerGameInput>.from(newTeams[fromIdx])
        ..remove(playerInput);
      newTeams[toIdx] = [...newTeams[toIdx], playerInput];
      playerInput.applyTeam(teamMetas[toIdx]);
      teams.value = newTeams;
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

    /// 이전 화면으로 돌아간다. 주소로 바로 들어와 이전 화면이 없으면 메인으로 간다.
    void leave() {
      final router = GoRouter.maybeOf(context);
      if (router == null || router.canPop()) {
        Navigator.of(context).maybePop();
      } else {
        ref.invalidate(mainPresenterProvider);
        router.goNamed(AppPage.main.name);
      }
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

    String errorMessage(Object error) => error.toString().replaceFirst(
        RegExp(r'^(Bad state: |FormatException: |Exception: )'), '');

    /// 입력 중인 팀 구성을 모두 비우고 처음 상태로 되돌린다.
    void resetTeams() {
      for (final team in teams.value) {
        for (final player in team) {
          player.dispose();
        }
      }
      teams.value = [[], []];
      while (teamMetas.length > 2) {
        teamMetas.removeLast().dispose();
      }
      for (final meta in teamMetas) {
        meta.gamesController.text = '0';
        meta.winsController.text = '0';
        meta.scoreController.text = '0';
      }
      availablePlayers.value = List.from(allPlayers)
        ..sort((a, b) => a.name.compareTo(b.name));
      selectedTeam.value = 0;
      editingDate.value = null;
    }

    /// 저장된 기록으로 팀 화면을 복원한다. 팀 묶기는 Presenter가 담당한다.
    Future<void> loadRecords(DateTime date) async {
      isBusy.value = true;
      try {
        final loaded = await ref
            .read(recordAddPresenterProvider.notifier)
            .loadTeamsOnDate(date, allPlayers);
        if (!context.mounted || selectedDate.value != date) return;
        resetTeams();

        if (loaded.teams.length == 3) {
          teamMetas.add(TeamMeta());
          teams.value = [...teams.value, []];
          bindTeamInputListeners(2);
        }

        String wins(double value) =>
            value == value.roundToDouble() ? '${value.toInt()}' : '$value';

        final newTeams = <List<PlayerGameInput>>[];
        for (int i = 0; i < loaded.teams.length; i++) {
          // 팀 공통 값은 선수를 넣기 전에 채워야 선수별 값을 덮어쓰지 않는다.
          final shared = loaded.sharedRecordOf(i);
          if (shared != null) {
            teamMetas[i].gamesController.text = '${shared.totalGames}';
            teamMetas[i].winsController.text = wins(shared.winningGames);
            teamMetas[i].scoreController.text = '${shared.winScore}';
          }
          newTeams.add([
            for (final (player, record) in loaded.teams[i])
              PlayerGameInput(
                player: player,
                attendanceScore: record.attendanceScore >= 15
                    ? 15
                    : record.attendanceScore > 0
                        ? 10
                        : -5,
              )
                ..totalGamesController.text = '${record.totalGames}'
                ..winGamesController.text = wins(record.winningGames)
                ..winScoreController.text = '${record.winScore}',
          ]);
        }

        final assigned = {
          for (final team in newTeams)
            for (final input in team) input.playerId,
        };
        teams.value = newTeams;
        availablePlayers.value = allPlayers
            .where((p) => !assigned.contains(p.id))
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        editingDate.value = date;
      } catch (error) {
        if (context.mounted) {
          await showDialogMessage('기록을 불러오지 못했습니다.\n${errorMessage(error)}');
        }
      } finally {
        if (context.mounted) isBusy.value = false;
      }
    }

    Future<void> onLoadRecords() async {
      final date = selectedDate.value;
      if (date == null || isBusy.value) return;
      final hasInput = teams.value.any((team) => team.isNotEmpty);
      if (hasInput && !await showConfirmDialog('입력 중인 내용을 지우고 기존 기록을 불러올까요?')) {
        return;
      }
      if (context.mounted) await loadRecords(date);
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
          final wasEditing = editingDate.value != null;
          final isEmpty = teams.value.every((team) => team.isEmpty);
          if (exists && (wasEditing || isEmpty)) {
            // 기록이 있는 날짜는 바로 불러와서 수정할 수 있게 한다.
            await loadRecords(date);
          } else if (!exists && wasEditing) {
            // 다른 날짜의 기록이 남아 새 기록으로 잘못 저장되지 않게 비운다.
            resetTeams();
          }
        }
      } catch (error, stack) {
        if (context.mounted &&
            version == lookupVersion.value &&
            selectedDate.value == date) {
          recordLookup.value = AsyncError(error, stack);
        }
      }
    }

    useEffect(() {
      final now = koreaNow();
      final today = DateTime(now.year, now.month, now.day);
      selectedDate.value = today;
      checkDate(today);
      return null;
    }, []);

    Future<void> pickDate() async {
      final now = koreaNow();
      final date = await showDatePicker(
        context: context,
        initialDate: selectedDate.value ?? now,
        firstDate: DateTime(now.year, 1, 1),
        lastDate: now,
      );
      if (context.mounted && date != null) {
        selectedDate.value = date;
        await checkDate(date);
      }
    }

    Future<void> onSave() async {
      if (isBusy.value) return;
      final date = selectedDate.value;
      if (date == null) {
        await showDialogMessage('날짜를 선택하세요.');
        return;
      }
      if (recordLookup.value is! AsyncData<bool>) return;
      final isEditing = recordLookup.value.requireValue;
      if (isEditing && editingDate.value != date) {
        await showDialogMessage('이 날짜의 기존 기록을 먼저 불러오세요.');
        return;
      }
      isBusy.value = true;
      try {
        final inputs = [
          for (final (index, team) in teams.value.indexed)
            for (final player in team) player.toRecordInput(team: index + 1),
        ];
        final presenter = ref.read(recordAddPresenterProvider.notifier);
        if (isEditing) {
          final confirmed =
              await showConfirmDialog('${formattedDate(date)} 기록을 수정할까요?');
          if (!context.mounted || !confirmed) return;
          await presenter.updateRecords(
              date, inputs, List.of(availablePlayers.value));
        } else {
          await presenter.saveRecords(
              date, inputs, List.of(availablePlayers.value));
        }
        if (context.mounted) leave();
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
        // 불러온 내용은 남겨 두어 새 기록으로 다시 저장할 수 있게 한다.
        editingDate.value = null;
        await showDialogMessage('${formattedDate(date)} 기록이 삭제됐습니다.');
      } catch (error) {
        if (context.mounted) await showDialogMessage(errorMessage(error));
      } finally {
        if (context.mounted) isBusy.value = false;
      }
    }

    final filteredPlayers = availablePlayers.value
        .where((player) => matchesHangulQuery(player.name, playerQuery.value))
        .toList();

    void addFirstSearchResult() {
      if (filteredPlayers.isEmpty) return;
      movePlayerToTeam(filteredPlayers.first);
      playerSearchController.clear();
      playerSearchFocus.requestFocus();
    }

    final isEditingDate = selectedDate.value != null &&
        editingDate.value == selectedDate.value &&
        recordLookup.value.valueOrNull == true;

    Widget buildDateBar() {
      final lookup = recordLookup.value;
      final Widget status;
      if (lookup.isLoading) {
        status = const _StatusPill(
          icon: SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          text: '기록 확인 중',
          color: BRColors.inkMuted,
        );
      } else if (lookup.hasError) {
        status = const _StatusPill(
          icon: Icon(Icons.error_outline, size: 14, color: Colors.red),
          text: '확인 실패',
          color: Colors.red,
        );
      } else if (lookup.valueOrNull == true) {
        status = _StatusPill(
          icon: const Icon(Icons.edit_note, size: 16, color: Color(0xFFEF6C00)),
          text: isEditingDate ? '기존 기록 수정 중' : '기록 있음',
          color: const Color(0xFFEF6C00),
        );
      } else {
        status = const _StatusPill(
          icon: Icon(Icons.check_circle, size: 14, color: Color(0xFF2E7D32)),
          text: '새 기록',
          color: Color(0xFF2E7D32),
        );
      }

      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: BRColors.white,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: isBusy.value ? null : pickDate,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.calendar_today,
                        size: 18, color: BRColors.accent),
                    const SizedBox(width: 8),
                    Text(
                      selectedDate.value == null
                          ? '날짜 선택'
                          : _dateWithWeekday(selectedDate.value!),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: BRColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          status,
        ],
      );
    }

    final showWinScore =
        !isAttendanceOnlySeason(ref.read(currentSeasonProvider));
    final cardMinWidth = teamCardMinWidth(showWinScore: showWinScore);

    Widget buildTeamGrid() {
      return LayoutBuilder(
        builder: (context, constraints) {
          const spacing = 12.0;
          // 카드가 표 형태를 유지할 수 있는 만큼만 한 줄에 배치한다.
          final fit =
              ((constraints.maxWidth + spacing) / (cardMinWidth + spacing))
                  .floor();
          final columns = fit.clamp(1, teams.value.length);
          final fullWidth =
              (constraints.maxWidth - spacing * (columns - 1)) / columns;
          final cardWidth =
              fullWidth > kTeamCardMaxWidth ? kTeamCardMaxWidth : fullWidth;

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: [
              for (int i = 0; i < teams.value.length; i++)
                SizedBox(
                  width: cardWidth,
                  child: TeamInputSection(
                    teamIndex: i,
                    teamCount: teams.value.length,
                    team: teams.value[i],
                    meta: teamMetas[i],
                    isSelected: selectedTeam.value == i,
                    showDeleteButton: teams.value.length == 3 && i == 2,
                    onTap: () {
                      if (selectedTeam.value != i) selectedTeam.value = i;
                    },
                    onRemoveTeam: () => removeTeam(i),
                    onRemovePlayer: (p) => removePlayerFromTeam(p, i),
                    onMovePlayer: (p, to) => movePlayerBetweenTeams(p, i, to),
                    onAttendanceChanged: () => teams.value = [...teams.value],
                    showWinScore: showWinScore,
                  ),
                ),
            ],
          );
        },
      );
    }

    Widget buildTeamSelector() {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (int i = 0; i < teams.value.length; i++)
            _PanelButton(
              label: '팀 ${i + 1}',
              selected: selectedTeam.value == i,
              onTap: () => selectedTeam.value = i,
            ),
          if (teams.value.length < 3)
            _PanelButton(label: '팀 추가', icon: Icons.add, onTap: addTeam),
        ],
      );
    }

    Widget buildPlayerChips() {
      if (filteredPlayers.isEmpty) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Center(
            child: Text('추가할 선수가 없습니다.',
                maxLines: 1, style: TextStyle(color: BRColors.inkMuted)),
          ),
        );
      }
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (index, player) in filteredPlayers.indexed)
            ActionChip(
              // 검색 중 첫 번째 결과는 Enter로 추가되므로 강조한다.
              backgroundColor: index == 0 && playerQuery.value.isNotEmpty
                  ? BRColors.accent.withValues(alpha: 0.12)
                  : BRColors.white,
              side: BorderSide(
                  color: index == 0 && playerQuery.value.isNotEmpty
                      ? BRColors.accent
                      : BRColors.tableLine),
              visualDensity: VisualDensity.compact,
              label: Text(player.name,
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(color: BRColors.ink)),
              onPressed: () => movePlayerToTeam(player),
            ),
        ],
      );
    }

    Widget buildSidePanel({required bool expandList}) {
      final chips = SingleChildScrollView(child: buildPlayerChips());
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: BRColors.tableHeaderBg.withValues(alpha: 0.5),
          border: Border.all(color: BRColors.tableLine),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: expandList ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            buildTeamSelector(),
            const SizedBox(height: 10),
            TextField(
              controller: playerSearchController,
              focusNode: playerSearchFocus,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => addFirstSearchResult(),
              decoration: InputDecoration(
                hintText: '이름·초성 검색',
                hintMaxLines: 1,
                isDense: true,
                prefixIcon: const Icon(Icons.search, color: BRColors.inkMuted),
                suffixIcon: playerQuery.value.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: playerSearchController.clear,
                      ),
                filled: true,
                fillColor: BRColors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: BRColors.tableLine),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: BRColors.tableLine),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide:
                      const BorderSide(color: BRColors.accent, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (expandList)
              Expanded(child: chips)
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 112),
                child: chips,
              ),
            const SizedBox(height: 10),
            if (recordLookup.value.hasError)
              Row(children: [
                const Expanded(
                    child: Text('기록 확인에 실패했습니다. 다시 확인하세요.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: Colors.red))),
                TextButton(
                    onPressed: () => checkDate(selectedDate.value!),
                    child: const Text('다시 확인')),
              ]),
            if (recordLookup.value.valueOrNull == true && !isEditingDate)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFEF6C00),
                    side: const BorderSide(color: Color(0xFFEF6C00)),
                    minimumSize: const Size.fromHeight(40),
                  ),
                  icon: const Icon(Icons.download, size: 18),
                  onPressed: isBusy.value ? null : onLoadRecords,
                  label: const Text('기존 기록 불러오기', maxLines: 1),
                ),
              ),
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: BRColors.accent,
                  foregroundColor: BRColors.white,
                  disabledBackgroundColor: BRColors.tableHeaderBg,
                  disabledForegroundColor: BRColors.inkMuted,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                icon: Icon(
                    isBusy.value ? Icons.hourglass_top : Icons.save_outlined),
                onPressed: isBusy.value ||
                        recordLookup.value is! AsyncData<bool> ||
                        (recordLookup.value.requireValue && !isEditingDate)
                    ? null
                    : onSave,
                label: Text(
                  isEditingDate ? '수정 저장' : '저장',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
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
        toolbarHeight: 64,
        backgroundColor: BRColors.greenB2,
        foregroundColor: BRColors.white,
        titleSpacing: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: isBusy.value ? null : leave,
        ),
        title: Row(
          children: [
            if (MediaQuery.sizeOf(context).width >= 600) ...[
              const Text(
                '기록 추가',
                maxLines: 1,
                style: TextStyle(
                    color: BRColors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 16),
            ],
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: buildDateBar(),
              ),
            ),
          ],
        ),
        actions: [
          if (selectedDate.value != null &&
              recordLookup.value.valueOrNull == true)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: BRColors.white,
                  side: const BorderSide(color: BRColors.white),
                ),
                icon: const Icon(Icons.delete_outline, size: 18),
                onPressed: isBusy.value ? null : onRemove,
                label: const Text('이날 기록 삭제', maxLines: 1),
              ),
            ),
        ],
      ),
      body: AbsorbPointer(
        absorbing: isBusy.value,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final panelWidth = constraints.maxWidth >= 1280 ? 300.0 : 280.0;
            final padding = constraints.maxWidth >= 1000 ? 16.0 : 12.0;
            // 팀 카드 한 장과 오른쪽 패널이 나란히 들어갈 때만 좌우 배치한다.
            final isWide =
                constraints.maxWidth >= cardMinWidth + panelWidth + padding * 3;
            final teamArea = SingleChildScrollView(
              padding: EdgeInsets.all(padding),
              child: buildTeamGrid(),
            );

            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: teamArea),
                  Padding(
                    padding: EdgeInsets.fromLTRB(0, padding, padding, padding),
                    child: SizedBox(
                      width: panelWidth,
                      child: buildSidePanel(expandList: true),
                    ),
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: teamArea),
                Padding(
                  padding: EdgeInsets.fromLTRB(padding, 0, padding, padding),
                  child: buildSidePanel(expandList: false),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static String _dateWithWeekday(DateTime date) {
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    return '${date.year}-${date.month.toString().padLeft(2, '0')}'
        '-${date.day.toString().padLeft(2, '0')} '
        '(${weekdays[date.weekday - 1]})';
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.text,
    required this.color,
  });

  final Widget icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: BRColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(width: 6),
          Text(text,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}

/// 오른쪽 패널의 팀 선택·팀 추가 버튼.
/// 칩 위젯은 자체 배경·상태 레이어 때문에 색 배경 위 글자가 흐려 보일 수 있어
/// 배경색과 글자만 그리는 단순한 버튼으로 만든다.
class _PanelButton extends StatelessWidget {
  const _PanelButton({
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon,
  });

  final String label;
  final VoidCallback onTap;
  final bool selected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    // 선택 여부는 테두리로만 보여주고 글자는 검정으로 쓴다.
    final foreground = icon != null ? BRColors.accent : BRColors.black;
    return Material(
      color: BRColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: selected
            ? const BorderSide(color: BRColors.accent, width: 2)
            : const BorderSide(color: BRColors.tableLine),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: foreground),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.2,
                  fontWeight: FontWeight.bold,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
