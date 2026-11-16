import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/models/player_model.dart';

class TeamInputSection extends StatelessWidget {
  const TeamInputSection({
    super.key,
    required this.teamIndex,
    required this.team,
    required this.meta,
    required this.isFirst,
    required this.isLast,
    required this.isSelected,
    required this.showDeleteButton,
    required this.onTap,
    required this.onRemoveTeam,
    required this.onRemovePlayer,
    required this.onAttendanceChanged,
  });

  final int teamIndex;
  final List<PlayerGameInput> team;
  final TeamMeta meta;
  final bool isFirst;
  final bool isLast;
  final bool isSelected;
  final bool showDeleteButton;
  final VoidCallback onTap;
  final VoidCallback onRemoveTeam;
  final void Function(PlayerGameInput) onRemovePlayer;
  final VoidCallback onAttendanceChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 420;
        final borderRadius = BorderRadius.circular(8);

        Widget headerField({
          required String label,
          required TextEditingController controller,
          required TextInputType keyboardType,
          required List<TextInputFormatter> inputFormatters,
        }) {
          return TextField(
            decoration: InputDecoration(labelText: label, isDense: true),
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            controller: controller,
            textAlign: TextAlign.center,
          );
        }

        final headerFields = [
          Expanded(
            child: headerField(
              label: '경기',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              controller: meta.gamesController,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: headerField(
              label: '승리',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}$')),
              ],
              controller: meta.winsController,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: headerField(
              label: '승점',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              controller: meta.scoreController,
            ),
          ),
        ];

        final teamTitle = Text(
          '팀 ${teamIndex + 1}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        );
        final deleteButton = showDeleteButton
            ? IconButton(
                icon: const Icon(Icons.delete, color: BRColors.greenB2),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                  minWidth: 36,
                  minHeight: 36,
                ),
                onPressed: onRemoveTeam,
              )
            : null;

        Widget header = isCompact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: teamTitle),
                      if (deleteButton != null) deleteButton,
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(children: headerFields),
                ],
              )
            : Row(
                children: [
                  SizedBox(width: 48, child: teamTitle),
                  const SizedBox(width: 12),
                  ...headerFields,
                  if (deleteButton != null) ...[
                    const SizedBox(width: 4),
                    deleteButton,
                  ],
                ],
              );

        return Material(
          color: isSelected ? BRColors.greenCf : BRColors.greyDa,
          borderRadius: borderRadius,
          child: InkWell(
            borderRadius: borderRadius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  header,
                  const SizedBox(height: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.max,
                    spacing: 8,
                    children: team
                        .map(
                          (playerInput) => PlayerGameInputCard(
                            key: ValueKey(playerInput.playerId),
                            playerInput: playerInput,
                            meta: meta,
                            onRemove: () => onRemovePlayer(playerInput),
                            onAttendanceChanged: onAttendanceChanged,
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class PlayerGameInputCard extends StatelessWidget {
  const PlayerGameInputCard({
    super.key,
    required this.playerInput,
    required this.meta,
    required this.onRemove,
    required this.onAttendanceChanged,
  });

  final PlayerGameInput playerInput;
  final TeamMeta meta;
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
        builder: (context, child) => LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 440;

                Widget attendanceDropdown() {
                  return DropdownButton<int>(
                    value: playerInput.attendanceScore,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(value: 15, child: Text('참석')),
                      DropdownMenuItem(value: 10, child: Text('조퇴')),
                      DropdownMenuItem(value: -5, child: Text('노쇼')),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        playerInput.attendanceScore = v;
                        if (v == -5) {
                          playerInput.totalGamesController.text = '0';
                          playerInput.winGamesController.text = '0';
                          playerInput.winScoreController.text = '0';
                        } else {
                          playerInput.applyTeam(meta);
                        }
                        onAttendanceChanged();
                      }
                    },
                    style: const TextStyle(fontSize: 14, color: BRColors.black),
                    underline: const SizedBox(),
                  );
                }

                Widget scoreField({
                  required String label,
                  required TextEditingController controller,
                  required TextInputType keyboardType,
                  required List<TextInputFormatter> inputFormatters,
                  String? errorText,
                }) {
                  return TextField(
                    decoration: InputDecoration(
                        labelText: label, isDense: true, errorText: errorText),
                    readOnly: playerInput.attendanceScore <= 0,
                    keyboardType: keyboardType,
                    inputFormatters: inputFormatters,
                    controller: controller,
                    textAlign: TextAlign.center,
                  );
                }

                final scoreFields = [
                  Expanded(
                    child: scoreField(
                      label: '경기',
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      controller: playerInput.totalGamesController,
                      errorText: playerInput.totalGamesError,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: scoreField(
                      label: '승리',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,2}$')),
                      ],
                      controller: playerInput.winGamesController,
                      errorText: playerInput.winGamesError,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: scoreField(
                      label: '승점',
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      controller: playerInput.winScoreController,
                      errorText: playerInput.winScoreError,
                    ),
                  ),
                ];

                final playerName = Text(
                  playerInput.player.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                );

                return Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.black12),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: isCompact
                      ? Column(
                          children: [
                            Row(
                              children: [
                                Expanded(child: playerName),
                                const SizedBox(width: 8),
                                SizedBox(
                                    width: 92, child: attendanceDropdown()),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  onPressed: onRemove,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(children: scoreFields),
                          ],
                        )
                      : Row(
                          children: [
                            SizedBox(width: 72, child: playerName),
                            const SizedBox(width: 10),
                            SizedBox(width: 86, child: attendanceDropdown()),
                            const SizedBox(width: 10),
                            ...scoreFields,
                            IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              onPressed: onRemove,
                            ),
                          ],
                        ),
                );
              },
            ));
  }
}
