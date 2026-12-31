import 'package:drift/drift.dart';

import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/search/search.dart';
import 'package:bookmarkhub_android/data/db/database.dart';

// ── 检索数据层（#221 / #181 §3.1 的 LIKE 兜底路径）───────────────────

/// 七类检索字段各对应 `items` 表的哪一列 / 哪个表达式（#181 §2.1 的七行，
/// **顺序照文档**）。交单里这张对照表就是验收要的「七类分别对应哪一列」。
///
/// | #181 §2.1 | items 表 |
/// | --- | --- |
/// | 标题 | `title` |
/// | 正文/简介 | `summary`（文档写明「平台的简介或摘要，模型里没有独立 body 字段」） |
/// | 作者 | `authorName` |
/// | 备注 | `note` |
/// | 标签名 | `tags`（JSON 数组，按元素比，见 [_tagsExpression]） |
/// | 来源收藏夹 | `sourceFolderName` |
/// | 平台 | `platform` 经 [platformLabels] 还原的**显示名**（不是 `bilibili` 标识串） |
const Map<String, String> searchFieldSources = <String, String>{
  '标题': 'title',
  '正文/简介': 'summary',
  '作者': 'authorName',
  '备注': 'note',
  '标签名': 'tags',
  '来源收藏夹': 'sourceFolderName',
  '平台': 'platform（显示名）',
};

/// 在库里按关键词检索（#181 §3.1 的 LIKE 兜底路径）。
///
/// - **大小写不敏感**：每处 LIKE **显式写 `NOCASE`**（#181 §3.1 第 55 行要求，
///   **不靠 SQLite 碰巧成立的默认行为**——V1 没写，ASCII 上才碰巧成立）；
/// - **正文中间命中可查**：`%词%` 子串匹配（#212 实测确认的行为）；
/// - **多词 AND**：每个词都要命中参与字段之一（#181 §3.4）；
/// - 参与字段：见 [searchableColumns] 的七类（#181 §2.1）。其中**平台按显示名
///   比对**（§2.1 第 32 行「按平台显示名命中（如搜『B站』）」），所以查的是
///   [platformLabels] 里该行的显示名，**不查 `bilibili` 这类平台标识串**；
/// - **V2 的 `tags` 列存的是标签名的 JSON 数组**，子串匹配能命中其中的标签名；
///   **没有另建 `tags_text` 列**——建列要升 schema 版本，而升版本要动备份逻辑，
///   而 LIKE 本来也用不上普通索引（取舍见交单）。
///
/// 检索 SQL 使用 `json_each`、动态 `CASE` 与「扫描上限 + 全表命中数」双查询，
/// 属于 drift 类型化查询无法直接表达的部分，因此走 drift 的 `customSelect`
/// 参数绑定执行（连接、事务与表定义仍由 drift 管理）。
Future<SearchOutcome> searchItems(AppDatabase db, String rawKeyword) async {
  final List<String> words = splitSearchKeywords(rawKeyword);
  if (words.isEmpty) {
    return const SearchOutcome(
      entries: <FavEntry>[],
      totalCount: 0,
      returnedCount: 0,
      truncatedByResultLimit: false,
      truncatedByScanLimit: false,
    );
  }

  // 每个词一组条件：词与字段之间「任一字段命中即可」，词与词之间 AND。
  final List<String> wordClauses = <String>[];
  final List<Variable<Object>> likeArgs = <Variable<Object>>[];
  for (final String word in words) {
    final String like = _likeSubstringPattern(word);
    final List<String> parts = <String>[];
    for (final String source in searchFieldSources.values) {
      if (source == 'tags') {
        // 标签：逐个元素比，而不是比 `["甲","乙"]` 这整串 JSON。
        // 整串比会让「甲」「乙」这种跨引号边界的词误命中。
        parts.add(
          'EXISTS (SELECT 1 FROM json_each(s.tags) AS t '
          "WHERE t.value LIKE ? COLLATE NOCASE ESCAPE '\\')",
        );
      } else if (source.startsWith('platform')) {
        parts.add(
          "${_platformLabelCase('platform')} "
          "LIKE ? COLLATE NOCASE ESCAPE '\\'",
        );
      } else {
        parts.add("$source LIKE ? COLLATE NOCASE ESCAPE '\\'");
      }
      likeArgs.add(Variable<String>(like));
    }
    wordClauses.add('(${parts.join(' OR ')})');
  }
  final String where = wordClauses.join(' AND ');

  // 兜底扫描：单次最多扫 searchScanLimit 行（#181 §3.1 兜底行）。
  // 子查询要带别名 `s`：标签那一路要在 EXISTS 里引用这一行的 `tags`；
  // 同时把 `rowid` 作为 `_seq` 带出来，外层才能按同一顺序取前 N 行。
  const String scanned =
      '(SELECT *, rowid AS _seq FROM items ORDER BY rowid LIMIT ?) AS s';

  // 全表（不设扫描上限）用同一个别名 `s`，让 $where 里的 `s.tags` 在两处都能解析。
  const String wholeTable = '(SELECT *, rowid AS _seq FROM items) AS s';

  // ① 扫描上限内的命中数（前 searchScanLimit 行里数出来）。
  final List<QueryRow> countRows = await db
      .customSelect(
        'SELECT COUNT(*) AS n FROM $scanned WHERE $where',
        variables: <Variable<Object>>[
          const Variable<int>(searchScanLimit),
          ...likeArgs,
        ],
      )
      .get();
  final int totalCount = countRows.first.read<int>('n');

  // 外层按 `_seq` 排序再取前 searchResultLimit 行：内层排序不保证透到外层。
  final List<QueryRow> rows = await db
      .customSelect(
        'SELECT * FROM $scanned WHERE $where ORDER BY _seq LIMIT ?',
        variables: <Variable<Object>>[
          const Variable<int>(searchScanLimit),
          ...likeArgs,
          const Variable<int>(searchResultLimit),
        ],
      )
      .get();

  // ② 全表命中数（**不设扫描上限**）——用来判断「扫描有没有真的漏掉命中」。
  //
  // 扫描上限真正生效 ⇔ 有命中被挡在扫描上限之外，即「全表命中数 > 前 N 行内
  // 命中数」。**不能判「库里总行数 > 扫描上限」**：那样库里条目一多、结果其实
  // 是完整的，也会冒出「结果可能不完整」（#230 的口径是「只在真触到上限时出现」）。
  final List<QueryRow> fullRows = await db
      .customSelect(
        'SELECT COUNT(*) AS n FROM $wholeTable WHERE $where',
        variables: likeArgs,
      )
      .get();
  final int fullCount = fullRows.first.read<int>('n');
  final bool truncatedByScanLimit = fullCount > totalCount;

  final List<FavEntry> entries = rows
      .map(
        (QueryRow row) => favEntryFromRow(Map<String, Object?>.from(row.data)),
      )
      .toList();
  return SearchOutcome(
    entries: entries,
    totalCount: totalCount,
    returnedCount: entries.length,
    // 「结果条数被截断」是对**扫描范围内那批命中**说的：上限挡掉的是看得见的
    // 那部分。扫描本身漏掉的条数，由 truncatedByScanLimit 那条单独表达。
    truncatedByResultLimit: totalCount > entries.length,
    truncatedByScanLimit: truncatedByScanLimit,
  );
}

/// LIKE 模式里的转义字符（配合每处 `LIKE … ESCAPE '\'` 使用）。
///
/// 反斜杠在 Dart 与 SQL 两个字面量里都要转义，所以单独提成常量，
/// 免得某处漏写变成「没有 ESCAPE 的裸通配符」。
const String _likeEscape = r'\';

/// 把用户搜索词转成「按字面比」的 LIKE 子串模式：`%词%`。
///
/// **`%`、`_`、`\` 必须转义**：它们在 LIKE 里分别是「任意串」「任意单字符」
/// 「转义字符本身」。不转义时用户搜 `_` 会把库里所有条目都命中（`_` 匹配任意
/// 一个字符），搜 `\` 也找不到真正含反斜杠的条目——**子串匹配应当按字面比**
/// （白砚 #221 第 1 轮验收退回的那一处）。
///
/// 转义顺序要紧：**先转 `\` 再转 `%` 与 `_`**，否则会把刚加进去的转义符又转一遍。
String _likeSubstringPattern(String word) {
  // 用 `${_likeEscape}_` 而不是 `$_likeEscape_`：后者会被当成标识符 `_likeEscape_`。
  final String escaped = word
      .replaceAll(_likeEscape, '$_likeEscape$_likeEscape')
      .replaceAll('%', '$_likeEscape%')
      .replaceAll('_', '${_likeEscape}_');
  return '%$escaped%';
}

/// 平台标识列 → 显示名的 CASE 表达式（`bilibili` → `B站`，同 [platformLabels]）。
///
/// 直接查 `platform` 列只能命中 `bilibili` 这类内部标识，而 #181 §2.2 明确
/// 「内部标识串不参与匹配」、§2.1 要求「按平台显示名命中」。显示名只存在于
/// Dart 侧的 [platformLabels]，所以在 SQL 里用 CASE 还原成显示名再比。
///
/// **映射没有第二份**：CASE 的分支直接由 [platformLabels] 生成，改一处两边都变。
String _platformLabelCase(String column) {
  String quoted(String value) => "'${value.replaceAll("'", "''")}'";
  final StringBuffer buffer = StringBuffer('CASE $column');
  for (final MapEntry<String, String> entry in platformLabels.entries) {
    buffer.write(' WHEN ${quoted(entry.key)} THEN ${quoted(entry.value)}');
  }
  buffer.write(' ELSE $column END');
  return buffer.toString();
}
