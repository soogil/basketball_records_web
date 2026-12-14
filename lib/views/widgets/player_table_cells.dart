import 'package:flutter/material.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/core/util/utils.dart';
import 'package:iggys_point/models/player_model.dart';

/// 누적 점수와 다음 300점 선물까지의 도장판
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
  const _ProgressBarCell({
    required this.player,
    required this.isCurrentSeason,
  });
  final PlayerModel player;
  final bool isCurrentSeason;

  @override
  Widget build(BuildContext context) {
    final barColor = player.progressBarColor;
    // 은색·동색처럼 밝은 색은 흰 배경에서 숫자가 흐려서 조금 진하게 쓴다.
    final textColor = Color.lerp(barColor, Colors.black, 0.3)!;

    final isNarrow = MediaQuery.sizeOf(context).width < 600;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isNarrow ? 4 : 16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 칸이 좁으면 넘치지 않고 글자를 줄여서 맞춘다.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${player.accumulatedScore}',
                  style: TextStyle(
                    fontSize: 14.0.responsiveFontSize(context, minFontSize: 11),
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                Text(
                  ' / ${player.nextMilestone}',
                  style: TextStyle(
                    fontSize: 11.0.responsiveFontSize(context, minFontSize: 9),
                    color: BRColors.inkMuted,
                  ),
                ),
                if (player.scoreAchieved && isCurrentSeason) ...[
                  const SizedBox(width: 3),
                  const Icon(Icons.emoji_events, color: Colors.amber, size: 16),
                ],
              ],
            ),
          ),
          const SizedBox(height: 4),
          _StampBoard(
            filled: (player.milestoneProgress * _stampCount).floor(),
            color: barColor,
          ),
        ],
      ),
    );
  }
}

/// 300점 = 참석 20번(15점씩)이라 도장 20칸으로 나눈다.
const int _stampCount = 20;

/// 참석 한 번에 한 칸씩 차는 도장판.
class _StampBoard extends StatelessWidget {
  const _StampBoard({required this.filled, required this.color});

  final int filled;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < _stampCount; i++)
          Expanded(
            child: Container(
              height: 9,
              margin: const EdgeInsets.symmetric(horizontal: 0.75),
              decoration: BoxDecoration(
                color:
                    i < filled ? color : Colors.black.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ],
    );
  }
}
