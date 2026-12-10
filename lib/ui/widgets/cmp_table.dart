/// CMP-14 table 表格 + CMP-16 tabs 分段与标签页。
///
/// table 依据 ui-qa CMP-14 与 visual §4.12：表头与行分隔线；不加斑马纹底色；
/// 状态列可读（文字由参数传入）。tabs 依据 CMP-16：选中 pill 底色、键盘可切换。
library;

import 'package:material_ui/material_ui.dart';

import '../cmp_foundation.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// 表格数据（行内文字全部由调用方传入）。
class CmpTable extends StatelessWidget {
  /// 创建表格。[rows] 为空时显示 [emptyLabel] 说明行（空表给说明）。
  ///
  /// [rows] 是纯文本行；行内需要头像、按钮等组件时改用 [rowWidgets]（两者二选一，
  /// 同时传入会在 build 时断言失败）。[columnFlex] 可按列给宽度权重（默认每列
  /// 等宽）；移动端窄屏可给「账号」列更大权重。
  const CmpTable({
    super.key,
    required this.headers,
    this.rows = const <List<String>>[],
    this.rowWidgets,
    this.emptyLabel,
    this.columnFlex,
    this.rowHeight,
    this.selectedRows = const <int>{},
    this.onRowTap,
    this.onRowLongPress,
  });

  /// 表头文字。
  final List<String> headers;

  /// 行数据（每行与 headers 等长）。
  final List<List<String>> rows;

  /// 行组件数据（每行与 headers 等长；单元格是 Widget，如头像、状态 chip、操作按钮）。
  final List<List<Widget>>? rowWidgets;

  /// 每列宽度权重（与 headers 等长；为空时等宽）。
  final List<int>? columnFlex;

  /// 空表说明行文字。
  final String? emptyLabel;

  /// 行高（CMP-14 可选口径）：传值时每行按该高度排（DUAL-02 的 PC 64 /
  /// 安卓 72），行内文字垂直居中；不传时保持原有 padding 撑高行为。
  final double? rowHeight;

  /// 选中行下标（多选高亮用）：命中的行加 primarySoft 底，不分隔线之外另加样式。
  final Set<int> selectedRows;

  /// 行点击回调（下标从 0 起，按数据行顺序；空表说明行不触发）。
  final void Function(int index)? onRowTap;

  /// 行长按回调（多选入口；空表说明行不触发）。
  final void Function(int index)? onRowLongPress;

  EdgeInsets _cellPadding() => rowHeight == null
      ? const EdgeInsets.symmetric(
          vertical: AppSpacing.s2,
          horizontal: AppSpacing.s2,
        )
      : const EdgeInsets.symmetric(horizontal: AppSpacing.s2);

  /// 单行外壳：分隔线 + 选中底色 + 行高约束 + 行点击/长按。
  Widget _rowShell(int rowIndex, List<Widget> cells, CmpPalette palette) {
    final Widget row = Row(children: cells);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onRowTap == null ? null : () => onRowTap!(rowIndex),
      onLongPress: onRowLongPress == null
          ? null
          : () => onRowLongPress!(rowIndex),
      child: Container(
        decoration: BoxDecoration(
          color: selectedRows.contains(rowIndex) ? palette.primarySoft : null,
          border: Border(bottom: BorderSide(color: palette.line)),
        ),
        child: rowHeight == null
            ? row
            : SizedBox(height: rowHeight, child: row),
      ),
    );
  }

  int _flexAt(int index) {
    final List<int>? flex = columnFlex;
    if (flex == null || index >= flex.length) {
      return 1;
    }
    return flex[index];
  }

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    assert(
      rows.every((List<String> r) => r.length == headers.length),
      'CMP-14：行数据长度必须与表头一致',
    );
    assert(
      rowWidgets == null ||
          rowWidgets!.every((List<Widget> r) => r.length == headers.length),
      'CMP-14：组件行长度必须与表头一致',
    );
    assert(
      rows.isEmpty || rowWidgets == null,
      'CMP-14：rows 与 rowWidgets 只能二选一',
    );
    final List<List<Widget>> widgetRows = rowWidgets ?? const <List<Widget>>[];
    return Semantics(
      container: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: palette.line)),
            ),
            child: Row(
              children: <Widget>[
                for (int i = 0; i < headers.length; i += 1)
                  Expanded(
                    flex: _flexAt(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.s2,
                        horizontal: AppSpacing.s2,
                      ),
                      child: Text(
                        headers[i],
                        style: TextStyle(
                          fontSize: AppTextSize.sm,
                          fontWeight: FontWeight.w600,
                          color: palette.muted,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (rows.isEmpty && widgetRows.isEmpty && emptyLabel != null)
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.s3,
                horizontal: AppSpacing.s2,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  emptyLabel!,
                  style: TextStyle(
                    fontSize: AppTextSize.bodySm,
                    color: palette.muted,
                  ),
                ),
              ),
            ),
          for (int rowIndex = 0; rowIndex < rows.length; rowIndex += 1)
            _rowShell(rowIndex, <Widget>[
              for (int i = 0; i < rows[rowIndex].length; i += 1)
                Expanded(
                  flex: _flexAt(i),
                  child: Padding(
                    padding: _cellPadding(),
                    child: rowHeight == null
                        ? Text(
                            rows[rowIndex][i],
                            style: TextStyle(
                              fontSize: AppTextSize.bodySm,
                              color: palette.text,
                            ),
                          )
                        : Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              rows[rowIndex][i],
                              style: TextStyle(
                                fontSize: AppTextSize.bodySm,
                                color: palette.text,
                              ),
                            ),
                          ),
                  ),
                ),
            ], palette),
          for (int rowIndex = 0; rowIndex < widgetRows.length; rowIndex += 1)
            _rowShell(rowIndex, <Widget>[
              for (int i = 0; i < widgetRows[rowIndex].length; i += 1)
                Expanded(
                  flex: _flexAt(i),
                  child: Padding(
                    padding: _cellPadding(),
                    child: widgetRows[rowIndex][i],
                  ),
                ),
            ], palette),
        ],
      ),
    );
  }
}

/// 分段标签项。
class CmpTabItem {
  /// 创建标签项。
  const CmpTabItem({required this.label, required this.value});

  /// 标签文字。
  final String label;

  /// 标识值。
  final String value;
}

/// 分段与标签页（CMP-16）：选中 pill 底色；键盘 Tab 聚焦 + Enter/Space 切换。
class CmpTabs extends StatelessWidget {
  /// 创建标签页。[onChanged] 切换回调；选中态底 primarySoft 字 primary。
  const CmpTabs({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
  });

  /// 标签列表。
  final List<CmpTabItem> items;

  /// 当前选中值。
  final String selectedValue;

  /// 切换回调。
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final CmpPalette palette = cmpPaletteOf(context);
    return Semantics(
      container: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final CmpTabItem item in items)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.s2),
              child: _TabPill(
                label: item.label,
                selected: item.value == selectedValue,
                onTap: () => onChanged(item.value),
                palette: palette,
              ),
            ),
        ],
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.palette,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final CmpPalette palette;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: CmpFocusable(
        onActivated: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: InkWell(
          onTap: onTap,
          // 外层 CmpFocusable 已是唯一 tab 停靠点；InkWell 再可聚焦会
          // 让一次 Tab 落两跳（内层 Focus 抢走焦点、焦点环消失）。
          canRequestFocus: false,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Container(
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? palette.primarySoft : palette.surface,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: selected ? null : Border.all(color: palette.line),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: AppTextSize.sm,
                fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                color: selected ? palette.primary : palette.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
