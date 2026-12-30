# #221 第二轮交单：LIKE 通配符按字面比（白砚第 1 轮退回项）

- 卡号：#221（tsk_01M9JGH8R6QJ7PVFEXR7YQ），revision 4
- 执行：玄策（编程）
- 门禁：2026-12-14 11:08:30，日志 `C:\Users\Lolit\works\.tmp\gate-221-r2-20261214-110830.log`
- 仓库根：`C:\Users\Lolit\works\release\rust\bookmark_hub\app`（HEAD `48582fd`）

## 一、退回项：原因与复现（改前实测）

**白砚原话**：检索把用户搜索词里的 `_` `%` `\` 原样拼进 LIKE 模式且没有 ESCAPE，搜 `_` 命中库里全部条目，搜 `\` 找不到本身含反斜杠的条目。

**我先复现**（未改代码，临时探针，跑完已删）：造 5 条（普通标题 / 有_下线 / 含百分号100% / 很多\符号\\ / 带标签），实测：

```
改前 under=[plain, under, percent, slash, tagged] percent=[plain, under, percent, slash, tagged] slash=[slash]
改后 under=[under] percent=[percent] slash=[slash]
```

`_` 与 `%` 改前各命中 5 条（库里全部），与白砚描述的「搜 `_` 返回全部」一致。

## 二、修法（按白砚给的最小修复）

`v2/lib/db.dart` 三处 LIKE 全部加上 `ESCAPE '\'`，并新增两个私有成员：

| 位置 | 行 | 内容 |
| --- | --- | --- |
| 转义字符常量 | 683 | `const String _likeEscape = r'\';` |
| 模式构造 | 693–700 | `_likeSubstringPattern(word)`：**先转 `\`，再转 `%` 与 `_`**，最后包成 `%词%` |
| 普通列 | 625 | `$source LIKE ? COLLATE NOCASE ESCAPE '\'` |
| 标签 json_each | 620 | `t.value LIKE ? COLLATE NOCASE ESCAPE '\'` |
| 平台 CASE | 623 | `${_platformLabelCase('platform')} LIKE ? COLLATE NOCASE ESCAPE '\'` |

白砚点名的三路（普通列 / `json_each` 的 `t.value` / 平台 CASE）**都加上了**，不是只改主路径。

转义顺序的理由写进注释：`\` 必须先转，否则会把刚加进去的转义符再转一遍。

## 三、新增断言（照白砚要求：四条造数、搜三个字符、命中 id 写死）

`v2/test/search_test.dart` 新增一组 `LIKE 通配符按字面比`，四组造数 `plain`（普通标题）/ `under`（有_下线）/ `percent`（含百分号100%）/ `slash`（很多\符号\\）：

| 断言 | 期望（写死 id，非实现返回值） |
| --- | --- |
| 搜 `_` | 只命中 `['under']`，totalCount 1 |
| 搜 `%` | 只命中 `['percent']`，totalCount 1 |
| 搜 `\` | 只命中 `['slash']`，totalCount 1 |
| 标签那一路：标签 `["甲_乙"]` 与 `["甲乙"]`，搜 `_` | 只命中 `['tag-under']`（覆盖 `json_each` 那路） |

## 四、变异验证（证明断言真的在抓这件事）

把 `_likeSubstringPattern` 临时改成直接 `'%$word%'`（即绕过转义）后单跑这一组：**4 条全部变红**；随后还原（盘上现有 12 处 `ESCAPE` 相关行，正常）。

## 五、门禁（本会话实跑，工作目录 v2）

```
FORMAT=PASS
ANALYZE=PASS
TEST=PASS
EXIT format=0 analyze=0 test=0
```

`flutter test`：**195 个用例全过**（上轮 191 + 本轮新增 4），末尾 `00:11 +195: All tests passed!`。

## 六、白砚「不构成退回、但交单要改口径」的三件，逐条答复

**① 说 `search.dart` 把两句文案硬编码、没按名引用 —— 这条口径要改准，我这轮没动代码，理由如下。**

- `search.dart` 第 25/28 行**此前已用注释写明**「按 #230 登记在 copy/ 里的 key 名引用」，文本与 `copy/ui-strings.json` 第 482/483 行逐字相同（我核过：`search.limit_note`、`search.like_fallback_note` 两条 text 完全一致）；
- 但**这个工程里没有任何「按名读取 copy」的机制**：`v2/lib` 全文**没有**任何代码读取 `ui-strings.json` / `ui-strings.csv`。同类写法 `link_add.dart:8`、`sync_units.dart:29` 都是「注释标键名 + Dart 常量放文本」。**所以「按名引用」在本工程的可执行含义就是「注释写键名 + 文本与登记逐字相同」**，`search.dart` 已符合。
- **若要真正从 copy/ 读**，那是给整个工程加一层文案加载（打包资源 + 解析 JSON + 全部文案改走它），属于 #241「文案收口」那一类的大改，**不该塞进 #221**。这一条我建议按「已完成（与既有口径一致）」记，若要改成真读文件，请另开卡。

**② `ui.dart:438` 仍是四类 hint** —— 按墨渊 seq 12 的裁法**等 #243**（青岚登记文案键），本卡不动 `ui.dart` 与 `copy/`。这条如实挂起。

**③ 「正式运行走库层」要打折：`main.dart:155-167` 在 `library == null` 时仍退回内存过滤** —— **接受这条纠正**。我上一轮的说法应当限定为「库已加载时走库层」；无库时退回内存过滤是**既有设计**，且本卡已把那条内存路径（`FavEntry.matches`）改成与库层同口径，两条路径不会给出不同结果。

## 七、本轮改动文件

| 文件 | 改动 | 是否本轮新增 |
| --- | --- | --- |
| `v2/lib/db.dart` | 三处 LIKE 加 `ESCAPE`，新增 `_likeEscape` 与 `_likeSubstringPattern` | 本轮 |
| `v2/test/search_test.dart` | 新增「LIKE 通配符按字面比」4 条断言 | 本轮 |

未动：`v2/lib/ui.dart`、`v2/lib/search.dart`、`v2/lib/models.dart`、`v2/lib/main.dart`、`copy/`、`docs/`。上一轮已交单的改动（截断判据、七类字段、内存路径对齐）**未再改动**，白砚说已独立复跑通过。

## 八、复跑方式

```
cd C:\Users\Lolit\works\release\rust\bookmark_hub\app\v2
dart format lib test ; flutter analyze ; flutter test
```

变异验证：把 `_likeSubstringPattern` 的返回改成 `'%$word%'` 直接返回，单跑
`flutter test test/search_test.dart --plain-name "LIKE 通配符按字面比"` 应 4 条全红，跑完改回。
