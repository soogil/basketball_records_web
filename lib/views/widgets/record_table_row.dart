import 'package:flutter/material.dart';
import 'package:iggys_point/core/theme/br_color.dart';
import 'package:iggys_point/core/util/utils.dart';
import 'package:iggys_point/models/record_model.dart';

class RecordTableHeader extends StatelessWidget {
  const RecordTableHeader({super.key, required this.columns});

  final List<PlayerRecordColumn> columns;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: columns.map((col) {
        return Expanded(
          flex: col.flex,
          child: Container(
            color: BRColors.greenCf,
            height: 50,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.max,
              children: [
                Text(
                  col.label,
                  style: TextStyle(
                    fontSize: 16.0.responsiveFontSize(context, minFontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class RecordTableRow extends StatelessWidget {
  const RecordTableRow({
    super.key,
    required this.record,
    required this.index,
    required this.columns,
    this.onTap,
  });

  final RecordModel record;
  final int index;
  final List<PlayerRecordColumn> columns;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isEven = index.isEven;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: 50,
      onTap: onTap,
      tileColor: isEven ? BRColors.greyDa : BRColors.whiteE8,
      title: Row(
        mainAxisSize: MainAxisSize.max,
        children: columns.map((col) {
          final text = Text(
            record.valueByColumn(col),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18.0.responsiveFontSize(context, minFontSize: 15),
            ),
          );
          return Expanded(
            flex: col.flex,
            // 수정할 수 있는 행은 날짜 옆에 연필 아이콘을 보여준다.
            child: onTap != null && col == PlayerRecordColumn.date
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(child: text),
                      const SizedBox(width: 6),
                      const Icon(Icons.edit, size: 16, color: Colors.black45),
                    ],
                  )
                : text,
          );
        }).toList(),
      ),
    );
  }
}
