import 'package:flutter/material.dart';
import 'package:iggys_point/core/util/utils.dart';
import 'package:iggys_point/models/player_model.dart';

/// 누적 점수와 다음 300점 구간까지의 진행 바
class PlayerAccumulatedCell extends StatelessWidget {
  const PlayerAccumulatedCell({
    super.key,
    required this.player,
    required this.isCurrentSeason,
  });

  final PlayerModel player;
  final bool isCurrentSeason;

  @override
  Widget build(BuildContext context) =>
      _ProgressBarCell(player: player, isCurrentSeason: isCurrentSeason);
}

class _ProgressBarCell extends StatelessWidget {
  const _ProgressBarCell({required this.player, required this.isCurrentSeason});
  final PlayerModel player;
  final bool isCurrentSeason;

  @override
  Widget build(BuildContext context) {
    final barColor = player.progressBarColor;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${player.accumulatedScore}',
                style: TextStyle(
                  fontSize: 14.0.responsiveFontSize(context, minFontSize: 11),
                  fontWeight: FontWeight.bold,
                  color: barColor,
                ),
              ),
              Text(
                ' / ${player.nextMilestone}',
                style: TextStyle(
                  fontSize: 11.0.responsiveFontSize(context, minFontSize: 9),
                  color: Colors.grey.shade600,
                ),
              ),
              if (player.scoreAchieved && isCurrentSeason) ...[
                const SizedBox(width: 3),
                const Icon(Icons.emoji_events, color: Colors.amber, size: 16),
              ],
            ],
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  Container(
                    height: 6,
                    width: constraints.maxWidth,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Container(
                    height: 6,
                    width: constraints.maxWidth * player.milestoneProgress,
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
