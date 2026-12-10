# 知乎只读适配器 v0.1

本目录实现知乎（zhihu）的只读适配器：登录态检查、收藏夹列表、收藏条目拉取与标准化。
依据 `arch/adapter-contract.json` 的 zhihu 能力块与 `poc/records/02-zhihu.md`（含 #11 的登录态实测记录）。

## 文件

```text
lib/adapters/zhihu/
├── zhihu_adapter.dart      # ZhihuAdapter：checkLogin / fetchFavorites / fetchFavoriteItems / fetchLikes / write / buildJumpUrl / rateLimit / normalize
├── zhihu_credentials.dart  # 凭证值对象（只存 cookie 原文，toString 不含值，不落盘）
├── zhihu_models.dart       # ZhihuFolder / LoginState / RateLimitPolicy
├── zhihu_result.dart       # AdapterResult / AdapterError / AdapterErrorKind / Page
└── zhihu_transport.dart    # ZhihuTransport 抽象 + dart:io 实现（可注入假传输）
```

## 能力边界（与 POC 结论一致）

| 能力 | 状态 | 说明 |
| --- | --- | --- |
| 登录态检查 | 已实现 | `GET /api/v4/me`；401/302 到 signin → `notLoggedIn` |
| 收藏夹列表 | 已实现 | `GET /api/v4/members/{url_token}/favlists?offset=&limit=` |
| 收藏条目 | 已实现 | `GET /api/v4/collections/{id}/items?offset=&limit=`，标准化为 core `Item` |
| 点赞列表 | **未实现（未验证）** | POC 未找到「我赞同过的内容」接口；`fetchLikes()` 返回 `unsupported` + 证据路径，不做推断实现 |
| 写操作 | **未实现** | 只读适配器；#11 只验证到 404/422，未确认成功路径 |

## 字段映射

| 统一字段 | 知乎来源 |
| --- | --- |
| id / contentKey | `zhihu:{content.id}:favorite` / `zhihu:{content.id}` |
| title | 答案取 `content.question.title`；专栏取 `content.title`；都没有用 `excerpt` |
| url / jumpUrl | `content.url` 规范化：`api.zhihu.com`→`www.zhihu.com`、`/questions/`→`/question/`、去 utm 与 fragment；端内 scheme 未验证，统一网页 |
| authorName | `content.author.name` |
| authorUrl | `content.author.url_token` → `https://www.zhihu.com/people/{token}` |
| collectedAt | 条目级 `created`（ISO 8601，收藏时间）→ `exact`；缺失时退回 `content.created_time`（发布时间）→ `approx` |
| summary / coverUrl | `content.excerpt` / `content.thumbnail`（空串视为 null） |
| favoriteState / likeState | 收藏来源恒 `on`；单条点赞状态平台未返回，恒 `unknown` |
| status | `content.is_deleted == true` → `gone`，否则 `available` |

## 错误分类

所有方法返回 `AdapterResult`，业务失败不抛异常：

| 分类 | 触发条件 |
| --- | --- |
| `notLoggedIn` | 缺少 z_c0（不发请求）、401、302 到 login/signin |
| `rateLimited` | 403 且响应是 html/zse-ck 挑战页；302 到非登录页（疑似风控） |
| `network` | 传输层异常（超时/连接失败）、5xx |
| `parse` | 响应不是合法 JSON、字段缺失（如缺 content.id/url） |
| `unsupported` | 点赞列表、写操作按 POC 结论不实现 |
| `apiError` | 其他非 200、或响应体带 `error` 对象 |

## 测试

```powershell
cd app
cmd /c "C:\Users\Lolit\devtools\flutter-gitee\bin\flutter.bat" test test\adapters\zhihu
```

- 夹具在 `test/adapters/zhihu/fixtures/`：结构按真实响应（`{paging, data:[{content, created}]}`），内容为合成数据，不含真实账号信息。
- 测试用 `FakeZhihuTransport` 回放，**不发真实网络、不用真实账号**；覆盖登录态、收藏夹分页、条目标准化（答案 + 专栏）、错误分类、点赞/写操作 unsupported、URL 规范化与限流参数。
- cookie 只在请求头里传递；`ZhihuCredentials.toString()` 只输出长度，测试断言不会泄漏值。
