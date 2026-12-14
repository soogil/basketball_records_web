import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iggys_point/core/theme/br_color.dart';

/// 기록 입력용 작은 숫자 칸.
/// 포커스를 받으면 기존 값을 전체 선택해서 "0" 뒤에 이어 쓰는 실수를 막고,
/// 오류는 칸 높이를 늘리지 않도록 빨간 테두리와 툴팁으로만 표시한다.
class CompactNumberField extends StatefulWidget {
  const CompactNumberField({
    super.key,
    required this.controller,
    this.decimal = false,
    this.enabled = true,
    this.errorText,
    this.hintText,
    this.onFocus,
    this.fillColor = BRColors.white,
  });

  final TextEditingController controller;
  final bool decimal;
  final bool enabled;
  final String? errorText;
  final String? hintText;
  final VoidCallback? onFocus;
  final Color fillColor;

  @override
  State<CompactNumberField> createState() => _CompactNumberFieldState();
}

class _CompactNumberFieldState extends State<CompactNumberField> {
  late final FocusNode _focusNode = FocusNode()..addListener(_onFocusChange);

  void _onFocusChange() {
    if (!_focusNode.hasFocus) return;
    widget.onFocus?.call();
    // 클릭으로 커서가 놓인 뒤에 전체 선택해야 선택이 유지된다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_focusNode.hasFocus) return;
      final text = widget.controller.text;
      widget.controller.selection =
          TextSelection(baseOffset: 0, extentOffset: text.length);
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasError = widget.errorText != null;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: color, width: width),
        );

    final field = TextField(
      controller: widget.controller,
      focusNode: _focusNode,
      enabled: widget.enabled,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: widget.enabled ? BRColors.black : Colors.black38,
      ),
      keyboardType: TextInputType.numberWithOptions(decimal: widget.decimal),
      inputFormatters: [
        widget.decimal
            ? FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}$'))
            : FilteringTextInputFormatter.digitsOnly,
      ],
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.hintText,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
        filled: true,
        fillColor: widget.enabled ? widget.fillColor : BRColors.whiteE8,
        enabledBorder: border(hasError ? Colors.red : Colors.black26),
        disabledBorder: border(Colors.black12),
        focusedBorder: border(hasError ? Colors.red : BRColors.greenB2, 2),
      ),
    );

    return hasError ? Tooltip(message: widget.errorText!, child: field) : field;
  }
}
