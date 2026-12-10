# 小红书只读适配器 v0.1

本目录实现小红书（xiaohongshu）的只读适配器：登录态检查（WebView 页面内判定）、
页面内拦截与报文解析、跳转链接。依据 `arch/adapter-contract.json` 的 xiaohongshu
能力块、`poc/records/04-xiaohongshu.md`（含第八节登录态实测）、
`poc/xiaohongshu-webview/interceptor.js`（POC 拦截器）与 `poc/evidence/11-xiaohongshu.log`。
目录结构照知乎（`lib/adapters/zhihu/`）与贴吧（`lib/adapters/tieba/`）已定型样式。

## 与其他平台适配器的结构差异

小红书接口要 `x-s`/`x-t` 签名（缺失一律 406），**纯 HTTP 读不到数据**。定型结构里
「传输层」的位置换成「WebView 通道」：打开页面、注入脚本、执行 JS、取回报文。
其余分层（凭证 / 模型 / 结果 / 适配器）与知乎、贴吧同构。

## 文件

```text
lib/adapters/xiaohongshu/
├── xiaohongshu_adapter.dart            # XhsAdapter：checkLogin / fetchFavorites / fetchLikes / write / buildJumpUrl / rateLimit / normalize / normalizeDump
├── xiaohongshu_credentials.dart        # 凭证值对象（web_session；只存 cookie 原文，toString 不含值，不落盘）
├── xiaohongshu_interceptor.dart        # 截获报文解析纯逻辑（与 POC pickNotes 逐字段对齐，不依赖 UI）
├── xiaohongshu_interceptor_script.dart # 注入脚本源码（POC 拦截器移植 + loginState() 读取；纯常量）
├── xiaohongshu_models.dart             # XhsNote / LoginState / RateLimitPolicy
├── xiaohongshu_result.dart             # AdapterResult / AdapterError / AdapterErrorKind / Page
└── xiaohongshu_webview_channel.dart    # XhsWebViewChannel 抽象（宿主实现，测试注入假通道）
```

## 能力边界（与 POC / #11 实测结论一致）

| 能力 | 状态 | 说明 |
| --- | --- | --- |
| 登录态检查 | 已实现 | WebView 打开页面 + 注入脚本，读 `__INITIAL_STATE__.user.loggedIn`（第八节实测口径：Cookie 注入 16 条成功后 loggedIn=true）；纯 HTTP 的 302/406 不作为判定依据 |
| 收藏列表 | **未实现（接口未捕获）** | 预计路径 `/api/sns/web/v1/user_faved`，但 #11 实测未截到该请求（测试号收藏为空、首屏 SSR）；`fetchFavorites()` 返回 `unsupported` + 证据路径，不发请求 |
| 点赞列表 | **未实现（接口名未确认）** | 「赞过」猜测路径 404；`fetchLikes()` 返回 `unsupported` + 证据路径 |
| 写操作 | **未实现（未验证）** | 四动作在 #11 均未验证；页面内触发方案仅离线夹具验证过（POC 第五节），本卡为只读 |
| 拦截与解析 | 已实现（纯逻辑） | 注入脚本 + 报文解析与 UI 解耦，夹具可测；真实账号数据未验证 |

## 登录态判定口径

- 凭证可用：cookie 里有 `web_session`（缺 → `notLoggedIn`，不发请求）；
- 确认登录：页面内 `window.__INITIAL_STATE__.user.loggedIn === true`
  （poc/records/04-xiaohongshu.md 第八节）；`user_id` 脱敏后回显；
- `login.inAntiSpamChecking === true` 作为风控信号透出（第八节风控观察），不当作失败。

## 字段映射（拦截报文 → Item）

| 统一字段 | 小红书来源 |
| --- | --- |
| id / contentKey | `xiaohongshu:{noteId}:favorite` / `xiaohongshu:{noteId}` |
| nativeId | `noteId`（24 位十六进制；缺失的条目整批 parse 失败，不静默丢弃） |
| title | `displayTitle`（camelCase）→ `title` → `desc`；全空为「（无标题）」 |
| url / jumpUrl | `https://www.xiaohongshu.com/explore/{noteId}`（契约 webFallback） |
| coverUrl | `noteCard.cover.url`（缺省 `image_list[0].url`） |
| authorName | `noteCard.user.nickname` |
| collectedAt | `time`（毫秒时间戳）→ `exact`；页面未给 → null + `unknown` |
| favoriteState / likeState | 收藏来源恒 `on`；点赞状态平台未返回，恒 `unknown` |

注：`time` 的语义随接口不同（user_faved 的才是收藏时间），列表接口本身未捕获，
字段口径待真实登录态拦截确认后回填。

## 错误分类

所有方法返回 `AdapterResult`，业务失败不抛异常：

| 分类 | 触发条件 |
| --- | --- |
| `notLoggedIn` | 缺 `web_session`（不发请求）；页面状态 `loggedIn=false` 时返回成功但 `loggedIn=false`（与贴吧一致：未登录是有效状态不是异常） |
| `rateLimited` | 保留分类：`inAntiSpamChecking` 只透出不判失败；安全验证页 300031 由宿主处理 |
| `network` | WebView 通道异常（打不开页面、执行 JS 失败） |
| `parse` | 页面未返回登录状态（脚本未注入/未就绪）、页面状态带 JS error、dump 不是合法 JSON、笔记缺 noteId |
| `unsupported` | 收藏列表（接口未捕获）、点赞列表（接口名未确认）、写操作（未验证） |
| `apiError` | 保留分类，当前只读路径未触发 |

## 测试

```powershell
cd app
cmd /c "C:\Users\Lolit\devtools\flutter-gitee\bin\flutter.bat" test test\adapters\xiaohongshu
```

- 夹具在 `test/adapters/xiaohongshu/fixtures/`：拦截报文按 POC 离线夹具形状合成
  （含 user_posted / user_faved / feed 三种笔记载体 + 噪声记录 + 坏 body），
  内容为合成数据，不含真实账号信息。
- 测试用 `FakeXhsWebViewChannel` 回放，**不开真实页面、不发真实网络、不用真实账号**。
- cookie 只在内存传递；`XhsCredentials.toString()` 只输出长度，测试断言不会泄漏值。

## 已知限制

- 生产 WebView 通道（flutter_inappwebview / Android WebView）由平台层后续接入，
  本卡只定义接口与注入脚本；安卓端专用（PC 按 D2 默认假设不接入，无 PC 入口代码）。
- 收藏/点赞列表接口路径未捕获，`fetchFavorites`/`fetchLikes` 恒返回 unsupported；
  真实登录态拦截确认接口后，按 `normalizeDump` 的既有解析路径增量接入。
- 端内 scheme `xhsdiscover://item/{noteId}` 未验证（arch 契约 jump.note），默认网页链接。
- 限流参数来自研究建议值（200 条 / 3000ms / 重试 1 次），未实测（`verified=false`）。
