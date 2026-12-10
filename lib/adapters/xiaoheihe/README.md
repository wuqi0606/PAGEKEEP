# 小黑盒只读适配器 v0.1

本目录实现小黑盒（xiaoheihe）的只读适配器：hkey 请求签名、登录态检查、公开资料与
动态读取、跳转链接。依据 `arch/adapter-contract.json` 的 xiaoheihe 能力块、
`poc/records/05-xiaoheihe.md`（hkey 自检 S30IS57、公开资料 status=ok、信息流 show_captcha）
与 `poc/evidence/11-xiaoheihe.log`。目录结构与知乎（lib/adapters/zhihu/）、贴吧
（lib/adapters/tieba/）同构。

## 文件

```text
lib/adapters/xiaoheihe/
├── xiaoheihe_adapter.dart      # XiaoheiheAdapter：checkLogin / fetchProfile / fetchMoments / fetchFavorites / fetchLikes / buildJumpUrl / rateLimit
├── xiaoheihe_credentials.dart  # 凭证值对象（只存 cookie 原文，toString 不含值，不落盘）
├── xiaoheihe_hkey.dart         # hkey 签名纯函数（Dart 翻译自 POC 已验证实现）
├── xiaoheihe_md5.dart          # 自包含 MD5（RFC 1321；pubspec 不在本卡写作用域，与 #27 sha1 同先例）
├── xiaoheihe_models.dart       # XhhProfile / XhhMoment / LoginState / RateLimitPolicy
├── xiaoheihe_result.dart       # AdapterResult / AdapterError / AdapterErrorKind / Page
└── xiaoheihe_transport.dart    # XhhTransport 抽象 + dart:io 实现（可注入假传输）
```

## 能力边界（与 POC/#11 结论一致）

| 能力 | 状态 | 说明 |
| --- | --- | --- |
| hkey 签名 | 已实现 | 纯函数；固定输入自检 S30IS57（与 POC 同值），另有跨实现向量 |
| 登录态检查 | 已实现 | 带 Cookie 调 `profile?userid={本人 heybox_id}` 看返回 userid 是否一致；匿名读公开资料也返回 ok，**不能**作为登录依据；缺 heybox_id 直接返回未登录不发请求 |
| 公开资料 | 已实现 | `GET /bbs/app/profile/user/profile?userid=`，匿名可读（POC 实测） |
| 公开动态 | 已实现 | `GET /bbs/app/profile/events?list_type=moment&...`，游标 lastval 分页；测试账号动态为空，条目级结构未在登录态实测 |
| 收藏列表 | **未实现（接口未定位）** | #11 实测猜测路径 /bbs/app/link/user/favour 返回 404；`fetchFavorites()` 返回 `unsupported` + 证据路径，不发请求 |
| 点赞列表 | **未实现（接口未定位）** | 平台把赞叫 award，Web 包未暴露路径，猜测路径 404；`fetchLikes()` 同上 |
| 写操作 | **未实现** | 只读适配器；且 #11 未做净零（写入接口未确认，盲写会改测试号数据） |

## 签名实现说明

- 算法翻译自 `poc/lib/xhh-sign.mjs`（POC 用公开资料接口实测可用）。
- POC 实测钉死的行为细节（测试断言覆盖）：路径归一化忽略 query 与尾斜杠；
  POC 的 `av(str, -2)/(-4)` 负数语义为字符集前 33/31 位；时间戳 +1 输出不变
  （20 字符截断效应）。
- MD5 为自包含实现，正确性由 RFC 1321 七个官方向量 + 边界长度向量钉死
  （向量值先用 Node crypto 实测确认后写入测试）。
- 固定输入自检：`hkey('/bbs/app/profile/user/profile', 1770287253,
  '2B81EA33B45BA438DB1E4DFC5375B5D6')` 必须等于 `S30IS57`（POC 同值）。

## 错误分类（平台状态码口径，POC 观察值）

所有方法返回 `AdapterResult`，业务失败不抛异常：

| 分类 | 触发条件 |
| --- | --- |
| `notLoggedIn` | 缺 heybox_id（不发请求）、status=login「请登录后使用该功能」 |
| `rateLimited` | status=show_captcha 人机验证（不做绕过，该来源停止同步）、302 疑似风控 |
| `network` | 传输层异常（超时/连接失败）、5xx |
| `parse` | 响应不是合法 JSON、缺 status 字段、条目缺主键跳过 |
| `unsupported` | 收藏/点赞列表（接口未定位）、404、写操作 |
| `apiError` | status=failed 等其他业务错误（带平台 msg） |

## 测试

```powershell
cd app
cmd /c "C:\Users\Lolit\devtools\flutter-gitee\bin\flutter.bat" test test\adapters\xiaoheihe
```

- 测试用 `FakeXhhTransport` 回放固定 JSON，**不发真实网络、不用真实账号**；
  覆盖登录态口径（公开资料 ok ≠ 已登录、userid 比对、缺 heybox_id 不发请求）、
  hkey 自检与跨实现向量、MD5 官方向量、moments 解析与游标、show_captcha/login/failed
  分类、404/500/302/传输异常、unsupported 不发请求断言、跳转链接与限流参数。
- cookie 只在请求头里传递；`XhhCredentials.toString()` 只输出长度，测试断言不会泄漏值。

## 已知限制

- 登录态下 hkey 带登录参数的场景曾返回「非法请求」（#11 write-skipped 步），
  登录态请求的签名口径未完全验证；本卡只实现 Web 匿名口径。
- 应用跳转 scheme `heybox://link/{linkid}` 未验证（arch jump.note 标注）。
- 限流参数：单批 100 来自扩展实现（研究对照表 D4-A 级），间隔为统一建议值，未实测。
- moments 条目级字段（create_at 等）未在登录态实测，解析按契约假设实现，条目缺
  linkid 时跳过不造数据。
