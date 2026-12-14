import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:iggys_point/core/util/utils.dart';
import 'package:iggys_point/models/player_model.dart';
import 'package:iggys_point/models/record_model.dart';

/// 선수 한 명의 하루 기록을 수정하는 다이얼로그.
/// 저장을 누르면 검증된 [PlayerRecordInput]을, 취소하면 null을 돌려준다.
Future<PlayerRecordInput?> showRecordEditDialog(
  BuildContext context, {
  required String playerId,
  required String playerName,
  required RecordModel record,
  bool showWinScore = true,
}) {
  return showDialog<PlayerRecordInput>(
    context: context,
    builder: (_) => _RecordEditDialog(
      playerId: playerId,
      playerName: playerName,
      record: record,
      showWinScore: showWinScore,
    ),
  );
}

class _RecordEditDialog extends HookWidget {
  const _RecordEditDialog({
    required this.playerId,
    required this.playerName,
    required this.record,
    required this.showWinScore,
  });

  final String playerId;
  final String playerName;
  final RecordModel record;

  /// 승점을 쓰지 않는 시즌이면 승점 칸을 숨기고 0으로 저장한다.
  final bool showWinScore;

  static const _attendanceOptions = {15: '참석', 10: '조퇴', 0: '결석', -5: '노쇼'};

  @override
  Widget build(BuildContext context) {
    final attendance = useState(
        _attendanceOptions.containsKey(record.attendanceScore)
            ? record.attendanceScore
            : 15);
    final totalGames = useTextEditingController(text: '${record.totalGames}');
    final winGames =
        useTextEditingController(text: _formatWins(record.winningGames));
    final winScore = useTextEditingController(text: '${record.winScore}');
    final errorText = useState<String?>(null);
    final attended = attendance.value > 0;

    void submit() {
      try {
        final input = PlayerRecordInput(
          playerId: playerId,
          playerName: playerName,
          attendanceScore: attendance.value,
          // 기존 팀 번호는 유지하고, 결석으로 바꾸면 팀에서 뺀다.
          team: attendance.value == 0 ? null : record.team,
          totalGames: attended ? _parseInt(totalGames.text, '경기 수') : 0,
          winGames: attended ? _parseDouble(winGames.text, '승리') : 0,
          winScore:
              attended && showWinScore ? _parseInt(winScore.text, '승점') : 0,
        )..validate();
        Navigator.of(context).pop(input);
      } on FormatException catch (e) {
        errorText.value = e.message;
      }
    }

    final labelStyle =
        TextStyle(fontSize: 15.0.responsiveFontSize(context, minFontSize: 12));

    Widget numberField(String label, TextEditingController controller,
        {bool decimal = false}) {
      return TextField(
        controller: controller,
        enabled: attended,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
              decimal ? RegExp(r'[0-9.]') : RegExp(r'[0-9]')),
        ],
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onSubmitted: (_) => submit(),
      );
    }

    return AlertDialog(
      title: Text(
        '$playerName · ${record.date} 기록 수정',
        style: TextStyle(
            fontSize: 19.0.responsiveFontSize(context, minFontSize: 15)),
      ),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<int>(
              initialValue: attendance.value,
              decoration: const InputDecoration(
                labelText: '출석',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final entry in _attendanceOptions.entries)
                  DropdownMenuItem(
                    value: entry.key,
                    child: Text('${entry.value} (${entry.key}점)'),
                  ),
              ],
              onChanged: (value) {
                if (value == null) return;
                attendance.value = value;
                errorText.value = null;
                if (value <= 0) {
                  totalGames.text = '0';
                  winGames.text = '0';
                  winScore.text = '0';
                }
              },
            ),
            const SizedBox(height: 12),
            numberField('경기 수', totalGames),
            const SizedBox(height: 12),
            numberField('승리', winGames, decimal: true),
            if (showWinScore) ...[
              const SizedBox(height: 12),
              numberField('승점', winScore),
            ],
            if (errorText.value != null) ...[
              const SizedBox(height: 12),
              Text(
                errorText.value!,
                style: const TextStyle(color: Colors.red),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('취소', style: labelStyle),
        ),
        TextButton(
          onPressed: submit,
          child: Text('저장', style: labelStyle),
        ),
      ],
    );
  }

  String _formatWins(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : '$value';

  int _parseInt(String text, String label) {
    final value = text.trim();
    final parsed = value.isEmpty ? 0 : int.tryParse(value);
    if (parsed == null || parsed < 0) {
      throw FormatException('$label 값은 0 이상의 정수로 입력하세요.');
    }
    return parsed;
  }

  double _parseDouble(String text, String label) {
    final value = text.trim();
    final parsed = value.isEmpty ? 0.0 : double.tryParse(value);
    if (parsed == null || !parsed.isFinite || parsed < 0) {
      throw FormatException('$label 값은 0 이상의 숫자로 입력하세요.');
    }
    return parsed;
  }
}
