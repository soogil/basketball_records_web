import 'package:flutter/material.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/views/widgets/compact_number_field.dart';

/// 팀 카드가 한 줄 표 형태를 유지할 수 있는 최소 폭.
/// 화면은 이 값을 기준으로 한 줄에 놓을 팀 카드 수를 정한다.
const double kTeamCardMinWidth = _TeamTableRow.minWidth + 42;

/// 넓은 화면에서 이름과 입력칸 사이가 지나치게 벌어지지 않도록 하는 최대 폭.
const double kTeamCardMaxWidth = 480;

/// 팀 카드: 헤더 → 팀 일괄 입력 → 선수 한 줄씩의 표 형태.
class TeamInputSection extends StatelessWidget {
  const TeamInputSection({
    super.key,
    required this.teamIndex,
    required this.teamCount,
    required this.team,
    required this.meta,
    required this.isSelected,
    required this.showDeleteButton,
    required this.onTap,
    required this.onRemoveTeam,
    required this.onRemovePlayer,
    required this.onMovePlayer,
    required this.onAttendanceChanged,
    this.showWinScore = true,
  });

  final int teamIndex;
  final int teamCount;
  final List<PlayerGameInput> team;
  final TeamMeta meta;
  final bool isSelected;
  final bool showDeleteButton;
  final VoidCallback onTap;
  final VoidCallback onRemoveTeam;
  final void Function(PlayerGameInput) onRemovePlayer;
  final void Function(PlayerGameInput, int toTeam) onMovePlayer;
  final VoidCallback onAttendanceChanged;

  /// 승점을 쓰지 않는 시즌이면 승점 열을 숨긴다.
  final bool showWinScore;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(10);

    return Listener(
      // 입력칸을 눌러도 해당 팀이 선수 추가 대상으로 선택되도록 한다.
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => onTap(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEFF5F7) : BRColors.whiteE8,
          borderRadius: borderRadius,
          border: Border.all(
            color: isSelected ? BRColors.greenB2 : BRColors.greyDa,
            width: isSelected ? 2 : 1,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: LayoutBuilder(builder: (context, constraints) {
          // 이름 칸이 최소 폭을 확보하지 못하면 두 줄 배치로 바꾼다.
          final isNarrow = constraints.maxWidth < _TeamTableRow.minWidth + 14;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(),
              const SizedBox(height: 10),
              if (!isNarrow) ...[
                Padding(
                  padding: _rowInset,
                  child: _TeamTableRow(
                    name: const _OneLine('이름', style: _columnLabelStyle),
                    attendance: const _OneLine('출석', style: _columnLabelStyle),
                    games: const _OneLine('경기', style: _columnLabelStyle),
                    wins: const _OneLine('승리', style: _columnLabelStyle),
                    score: showWinScore
                        ? const _OneLine('승점', style: _columnLabelStyle)
                        : null,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              Padding(padding: _rowInset, child: _teamValuesRow(isNarrow)),
              const Divider(height: 16),
              if (team.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: _OneLine(
                    isSelected ? '선수 목록에서 이름을 누르세요' : '눌러서 이 팀에 추가',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.black45, fontSize: 13),
                  ),
                )
              else
                Column(
                  spacing: 6,
                  children: [
                    for (final playerInput in team)
                      PlayerGameInputRow(
                        key: ValueKey(playerInput.playerId),
                        playerInput: playerInput,
                        meta: meta,
                        isNarrow: isNarrow,
                        showWinScore: showWinScore,
                        teamIndex: teamIndex,
                        teamCount: teamCount,
                        onMove: (to) => onMovePlayer(playerInput, to),
                        onFocus: onTap,
                        onRemove: () => onRemovePlayer(playerInput),
                        onAttendanceChanged: onAttendanceChanged,
                      ),
                  ],
                ),
            ],
          );
        }),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Container(
          height: 28,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: isSelected ? BRColors.greenB2 : BRColors.greyDa,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            '팀 ${teamIndex + 1}',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: isSelected ? BRColors.white : BRColors.black,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: isSelected
              ? const _OneLine(
                  '추가 대상',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                      fontSize: 12,
                      color: BRColors.greenB2,
                      fontWeight: FontWeight.bold),
                )
              : const SizedBox(),
        ),
        if (showDeleteButton)
          IconButton(
            tooltip: '팀 삭제',
            icon: const Icon(Icons.delete_outline, size: 20),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: onRemoveTeam,
          ),
      ],
    );
  }

  Widget _teamValuesRow(bool isNarrow) {
    final games = CompactNumberField(
        controller: meta.gamesController,
        onFocus: onTap,
        fillColor: const Color(0xFFFFFBEA));
    final wins = CompactNumberField(
        controller: meta.winsController,
        decimal: true,
        onFocus: onTap,
        fillColor: const Color(0xFFFFFBEA));
    final score = showWinScore
        ? CompactNumberField(
            controller: meta.scoreController,
            onFocus: onTap,
            fillColor: const Color(0xFFFFFBEA))
        : null;
    const label = _OneLine(
      '팀 전체',
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    );

    if (isNarrow) {
      return _NarrowValues(
          label: label, games: games, wins: wins, score: score);
    }
    return _TeamTableRow(
      name: const Tooltip(
        message:
            '입력하면 이 팀의 참석·조퇴 선수에게 같은 값이 들어갑니다.\n선수 이름을 누르면 다른 팀으로 옮길 수 있습니다.',
        child: label,
      ),
      games: games,
      wins: wins,
      score: score,
    );
  }
}

const _columnLabelStyle = TextStyle(fontSize: 12, color: Colors.black54);

/// 선수 행 컨테이너의 안쪽 여백(테두리 포함)과 열을 맞추기 위한 여백.
const _rowInset = EdgeInsets.fromLTRB(11, 0, 3, 0);

const _attendanceLabels = {15: '참석', 10: '조퇴', -5: '노쇼'};
const _attendanceColors = {
  15: Color(0xFF2E7D32),
  10: Color(0xFFEF6C00),
  -5: Color(0xFFC62828),
};

/// 이름 | 출석 | 경기 | 승리 | 승점 | 삭제 열을 같은 폭으로 맞춘다.
class _TeamTableRow extends StatelessWidget {
  const _TeamTableRow({
    required this.name,
    this.attendance,
    required this.games,
    required this.wins,
    this.score,
    this.trailing,
  });

  static const _attendanceWidth = 62.0;
  static const _valueWidth = 46.0;
  static const _trailingWidth = 26.0;
  static const _gap = 4.0;
  static const _minNameWidth = 64.0;

  /// 이름 칸 최소 폭을 포함한 한 줄 배치의 최소 폭.
  static const minWidth = _minNameWidth +
      _attendanceWidth +
      _valueWidth * 3 +
      _trailingWidth +
      _gap * 5;

  final Widget name;
  final Widget? attendance;
  final Widget games;
  final Widget wins;

  /// null이면 승점 열 자체를 그리지 않는다.
  final Widget? score;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    Widget cell(double width, Widget? child) => SizedBox(
          width: width,
          child: child == null ? null : Center(child: child),
        );

    return Row(
      spacing: _gap,
      children: [
        Expanded(child: name),
        cell(_attendanceWidth, attendance),
        cell(_valueWidth, games),
        cell(_valueWidth, wins),
        if (score != null) cell(_valueWidth, score),
        cell(_trailingWidth, trailing),
      ],
    );
  }
}

/// 좁은 화면에서는 값 칸 위에 라벨을 붙여 두 줄로 보여준다.
class _NarrowValues extends StatelessWidget {
  const _NarrowValues({
    required this.label,
    required this.games,
    required this.wins,
    this.score,
  });

  final Widget label;
  final Widget games;
  final Widget wins;
  final Widget? score;

  @override
  Widget build(BuildContext context) {
    Widget labeled(String text, Widget field) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _OneLine(text,
                  textAlign: TextAlign.center, style: _columnLabelStyle),
              const SizedBox(height: 2),
              field,
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label,
        const SizedBox(height: 4),
        Row(spacing: 6, children: [
          labeled('경기', games),
          labeled('승리', wins),
          if (score != null) labeled('승점', score!),
        ]),
      ],
    );
  }
}

class PlayerGameInputRow extends StatelessWidget {
  const PlayerGameInputRow({
    super.key,
    required this.playerInput,
    required this.meta,
    required this.isNarrow,
    required this.showWinScore,
    required this.teamIndex,
    required this.teamCount,
    required this.onMove,
    required this.onFocus,
    required this.onRemove,
    required this.onAttendanceChanged,
  });

  final PlayerGameInput playerInput;
  final TeamMeta meta;
  final bool isNarrow;
  final bool showWinScore;
  final int teamIndex;
  final int teamCount;
  final void Function(int toTeam) onMove;
  final VoidCallback onFocus;
  final VoidCallback onRemove;
  final VoidCallback onAttendanceChanged;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        playerInput.totalGamesController,
        playerInput.winGamesController,
        playerInput.winScoreController,
      ]),
      builder: (context, _) {
        final isNoShow = playerInput.attendanceScore <= 0;

        final attendance = DropdownButton<int>(
          value: playerInput.attendanceScore,
          isDense: true,
          isExpanded: true,
          underline: const SizedBox(),
          items: [
            for (final entry in _attendanceLabels.entries)
              DropdownMenuItem(
                value: entry.key,
                child: Text(
                  entry.value,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _attendanceColors[entry.key],
                  ),
                ),
              ),
          ],
          onChanged: (v) {
            if (v == null) return;
            playerInput.attendanceScore = v;
            if (v <= 0) {
              playerInput.totalGamesController.text = '0';
              playerInput.winGamesController.text = '0';
              playerInput.winScoreController.text = '0';
            } else {
              playerInput.applyTeam(meta);
            }
            onAttendanceChanged();
          },
        );

        final games = CompactNumberField(
          controller: playerInput.totalGamesController,
          enabled: !isNoShow,
          errorText: playerInput.totalGamesError,
          onFocus: onFocus,
        );
        final wins = CompactNumberField(
          controller: playerInput.winGamesController,
          decimal: true,
          enabled: !isNoShow,
          errorText: playerInput.winGamesError,
          onFocus: onFocus,
        );
        final score = showWinScore
            ? CompactNumberField(
                controller: playerInput.winScoreController,
                enabled: !isNoShow,
                errorText: playerInput.winScoreError,
                onFocus: onFocus,
              )
            : null;
        final otherTeams = [
          for (int i = 0; i < teamCount; i++)
            if (i != teamIndex) i,
        ];
        final nameText = Text(
          playerInput.player.name,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isNoShow ? Colors.black38 : BRColors.black,
            decoration: isNoShow ? TextDecoration.lineThrough : null,
          ),
        );
        final name = otherTeams.isEmpty
            ? nameText
            : PopupMenuButton<int>(
                // 빈 문자열이면 마우스를 올려도 툴팁이 뜨지 않는다.
                tooltip: '',
                position: PopupMenuPosition.under,
                onSelected: onMove,
                itemBuilder: (_) => [
                  for (final team in otherTeams)
                    PopupMenuItem(
                      value: team,
                      child: Row(children: [
                        const Icon(Icons.swap_horiz, size: 18),
                        const SizedBox(width: 8),
                        Text('팀 ${team + 1}${team == 2 ? '으로' : '로'} 이동'),
                      ]),
                    ),
                ],
                child: Row(children: [
                  Flexible(child: nameText),
                  const Icon(Icons.arrow_drop_down,
                      size: 18, color: Colors.black38),
                ]),
              );
        final remove = IconButton(
          tooltip: '팀에서 빼기',
          icon: const Icon(Icons.close, size: 18),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          onPressed: onRemove,
        );

        final row = isNarrow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(child: name),
                    SizedBox(width: 62, child: attendance),
                    remove,
                  ]),
                  const SizedBox(height: 4),
                  Row(spacing: 6, children: [
                    Expanded(child: games),
                    Expanded(child: wins),
                    if (score != null) Expanded(child: score),
                  ]),
                ],
              )
            : _TeamTableRow(
                name: name,
                attendance: attendance,
                games: games,
                wins: wins,
                score: score,
                trailing: remove,
              );

        return Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 2, 6),
          decoration: BoxDecoration(
            color: BRColors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.black12),
          ),
          child: row,
        );
      },
    );
  }
}

/// 폭이 모자라도 줄바꿈하지 않고 말줄임표로 자르는 한 줄 텍스트.
class _OneLine extends StatelessWidget {
  const _OneLine(this.text, {this.style, this.textAlign});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: style,
        textAlign: textAlign,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
}
