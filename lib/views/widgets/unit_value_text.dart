import 'package:flutter/material.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/core/util/utils.dart';

/// '395점'·'65%'·'3경기'처럼 숫자는 크고 굵게, 단위는 작고 흐리게 보여준다.
/// 칸이 좁으면 넘치지 않고 글자를 줄여서 맞춘다.
class UnitValueText extends StatelessWidget {
  const UnitValueText({
    super.key,
    required this.number,
    this.unit = '',
    this.highlighted = false,
    this.color,
  });

  /// '395점' 같은 문자열을 숫자와 단위(점·%·경기)로 나눠 만든다.
  factory UnitValueText.parse(String text,
      {bool highlighted = false, Color? color}) {
    for (final unit in const ['경기', '점', '%']) {
      if (text.endsWith(unit)) {
        return UnitValueText(
          number: text.substring(0, text.length - unit.length),
          unit: unit,
          highlighted: highlighted,
          color: color,
        );
      }
    }
    return UnitValueText(number: text, highlighted: highlighted, color: color);
  }

  final String number;
  final String unit;

  /// 정렬 중인 열처럼 강조할 값
  final bool highlighted;

  /// 지정하면 숫자와 단위를 이 색으로 쓴다.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final numberColor = color ?? (highlighted ? BRColors.accent : BRColors.ink);
    final unitColor =
        color ?? (highlighted ? BRColors.accent : BRColors.inkMuted);

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
            text: number,
            style: TextStyle(
              fontSize: 17.0.responsiveFontSize(context, minFontSize: 14),
              fontWeight: highlighted ? FontWeight.bold : FontWeight.w600,
              color: numberColor,
            ),
          ),
          if (unit.isNotEmpty)
            TextSpan(
              text: unit,
              style: TextStyle(
                fontSize: 12.0.responsiveFontSize(context, minFontSize: 10),
                color: unitColor,
              ),
            ),
        ]),
        maxLines: 1,
      ),
    );
  }
}
