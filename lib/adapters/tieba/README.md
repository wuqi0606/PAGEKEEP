# 贴吧只读适配器 v0.1

本目录实现贴吧（tieba）的只读适配器：登录态检查、「我喜欢的吧」列表拉取与跳转链接。
依据 `arch/adapter-contract.json` 的 tieba 能力块、`poc/records/03-tieba.md`（含第八节登录态实测）
与 `poc/evidence/11-tieba.log`。目录结构与知乎适配器（`lib/adapters/zhihu/`）同构。

## 文件

```text
lib/adapters/tieba/
├── tieba_adapter.dart      # TiebaAdapter：checkLogin / fetchLikedForums / fetchFavorites / fetchLikes / buildJumpUrl / rateLimit
├── tieba_credentials.dart  # 凭证值对象（只存 cookie 原文，toString 不含值，不落盘）
├── tieba_gbk_decoder.dart  # GBK 解码器（按 WHATWG 规范表）
├── tieba_gbk_table.dart    # 生成的 GBK 双字节表（勿手改；生成与核对见 test/adapters/tieba/tools/）
├── tieba_models.dart       # TiebaLikedForum / LoginState / RateLimitPolicy
├── tieba_result.dart       # AdapterResult / AdapterError / AdapterErrorKind / Page
└── tieba_transport.dart    # TiebaTransport 抽象 + dart:io 实现（可注入假传输）
```

## 能力边界（与 POC 结论一致）

| 能力 | 状态 | 说明 |
| --- | --- | --- |
| 登录态检查 | 已实现 | `GET /mo/q/newmoindex`；判定口径：**只看 `data.uid`**（第八节实测：匿名也下发 tbs，「有 tbs」不是登录标志） |
| 我喜欢的吧 | 已实现 | `GET /f/like/mylike?pn=`，GBK 解码；`tl_list`/`j_forum_list` 缺失判登录墙 → `notLoggedIn` |
| 收藏的帖子 | **未实现（实测失效）** | #11 登录态实测带 Cookie 与 tbs 仍 302 到 tb/error.html；`fetchFavorites()` 返回 `unsupported` + 证据路径，不发请求 |
| 点赞列表 | **未实现（平台没有）** | 赞按楼计数，无个人维度列表；`fetchLikes()` 返回 `unsupported` + 证据路径 |
| 写操作 | **未实现** | 只读适配器；且 #11 未做净零（`/f/like/commit` 语义未确认，盲写可能改掉关注列表） |

## 字段映射（我喜欢的吧）

| 统一字段 | 贴吧来源 |
| --- | --- |
| name | `<a href="/f?kw=...">` 的文本（HTML 实体解码后） |
| forumId | HTML 页面解析不到数字 fid，记 -1；登录态 JSON（`like_forum.forum_id`）有值但属同步层职责 |
| userLevel | 页面结构未实测，恒 null |
| detailUrl | `https://tieba.baidu.com/f?kw={原始编码}` |

注：本卡 v0.1 只把「吧列表」结构化；吧→帖子的两级拉取（吧页帖子列表）在 POC 实测被
风控拦截（匿名 403 百度安全验证；登录态 200 但帖子字段结构未入库），留待后续卡片。

## GBK 解码表（生成物，勿手改）

- 数据源：WHATWG Encoding 规范官方索引 `indexes.json` 的 `gb18030` 数组
  （GBK 解码器复用 gb18030 双字节索引；23940 槽全定义，含用户区/兼容区补洞映射）。
- 生成：`node app/test/adapters/tieba/tools/gen_gbk_table.mjs`（本地缓存规范文件）。
- 核对：`python app/test/adapters/tieba/tools/verify_gbk_table.py` 三方核对：
  dump 与规范索引逐槽全等（23940 槽）；与 Python 内置 gbk 编解码器共有槽全等（21791 槽，
  Python 缺的 2149 槽是 WHATWG 补洞、属已知实现差异）；单字节口径 0x80→€（U+20AC）。
  无 Python 环境时可用 `node app/test/adapters/tieba/tools/roundtrip_gbk_check.mjs`
  （dump 表 ↔ Node 运行时往返一致）加对生成表与 dump 的逐槽 diff 替代核对。
- 解码行为：非法序列/越界 trail → U+FFFD，不抛异常（与浏览器一致）。

## 错误分类

所有方法返回 `AdapterResult`，业务失败不抛异常：

| 分类 | 触发条件 |
| --- | --- |
| `notLoggedIn` | 缺 BDUSS（不发请求）、newmoindex 无 `data.uid`、mylike 登录墙（无列表标记）、302 到错误页 |
| `rateLimited` | 403「百度安全验证」 |
| `network` | 传输层异常（超时/连接失败）、5xx |
| `parse` | 响应不是合法 JSON、页码非法、吧列表解析失败 |
| `unsupported` | 收藏的帖子（老入口实测失效）、点赞列表（平台没有）、写操作 |
| `apiError` | 保留分类，当前贴吧只读路径未触发 |

## 测试

```powershell
cd app
cmd /c "C:\Users\Lolit\devtools\flutter-gitee\bin\flutter.bat" test test\adapters\tieba
```

- 夹具在 `test/adapters/tieba/`：登录态 JSON 按真实响应形状合成；HTML 夹具经
  GBK 表反查编码成真实 GBK 字节再回放（保证「GBK 解码」不是摆设）。
- 测试用 `FakeTiebaTransport` 回放，**不发真实网络、不用真实账号**；覆盖登录态口径
  （有 tbs 无 uid → 未登录）、登录墙/正常列表两种 GBK 返回、302/403/500 分类、
  收藏与点赞 unsupported、跳转链接与限流参数。
- cookie 只在请求头里传递；`TiebaCredentials.toString()` 只输出长度，测试断言不会泄漏值。

## 已知限制

- 「我喜欢的吧」的 `hasMore` 依赖页面「下一页」链接，属推断信号（页面结构未在登录态
  逐项实测），`Page.total` 恒为 -1。
- 应用跳转 scheme `tieba://thread?tid={tid}` 未验证（arch 契约 jump.note 标注）。
- 限流参数来自研究建议值，未实测（`verified=false`）。
