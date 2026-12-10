# B站写执行器 v0.1

本目录实现 #40 [WriteExecutor] 抽象的第一个真执行器：`BilibiliWriteExecutor`。
依据 #11 B站写操作净零实测（`poc/evidence/11-bilibili.log`：点赞 0→1→0、收藏加→删、
netZero=true、写后回读约 1 秒延迟需轮询）与 #40 已定型的路由层接线方式。
**不注册进路由代码**（路由层已验收定型），也不改 adapters/ 目录。

## 文件

```text
lib/write/executors/
└── bilibili_write_executor.dart  # BilibiliWriteExecutor + BiliWriteTransport 抽象 + HttpBiliWriteTransport + BiliWriteCredentials + BiliPollConfig
```

## 动作范围（严格按 #11 实测，不实现不猜测）

| 动作 | 接口 | 依据 |
| --- | --- | --- |
| likeOn | `POST /x/web-interface/archive/like`，表单 `aid, like=1, csrf` | #11 净零实测（write-like 步） |
| likeOff | 同上，`like=2` | #11 净零实测 |
| favoriteOn | `POST /x/v3/fav/resource/deal`，表单 `rid, type=2, add_media_ids, csrf` | #11 净零实测（write-fav 步） |
| favoriteOff | 同上，`del_media_ids` | #11 净零实测 |

- 收藏动作需要收藏夹 ID：取条目 `sourceFolderId`（#28 落库字段）或
  `extra.mediaId`；缺失时返回 `failed(missing_media_id)`（明确错误，不是未知）。
- aid：`nativeId` 是纯数字直接用；BV 号经 `extra.aid`；两者都无 →
  `failed(missing_aid)`。
- 超出上表的写接口（如小黑盒式页面内点赞等）一律返回 `unsupported`，
  不猜测接口。

## 结果分类口径

| 分类 | 触发条件 |
| --- | --- |
| `succeeded` | 写请求 code=0 **且** 回读轮询确认 |
| `failed` | 平台业务码非 0（-101 未登录、-412/-509 风控、其他业务错误）；参数缺失（missing_aid / missing_media_id）；凭证缺失（not_logged_in） |
| `unknown` | 写请求网络异常 / 响应非 JSON（结果可能已到达平台）；写成功但回读超时未确认（readback_timeout） |
| `unsupported` | 动作不在 #11 实测范围 |

## 写后回读轮询（#11 实测口径）

B站写接口返回成功后服务端有约 1 秒提交延迟，读一次就下结论会误判：

- 点赞回读：`GET /x/web-interface/archive/has/like?aid=&t=`（t 绕缓存），
  最多 8 次、间隔 1 秒，`data == 目标值` 即确认；
- 收藏回读：`GET /x/v3/fav/resource/list?media_id=&pn=1&ps=20`，
  最多 6 次、间隔 0.8 秒，medias 是否含该 aid 即确认；
- 回读网络异常等同于未确认 → `unknown`。
- 测试可注入 `BiliPollConfig` 缩短轮询与 `sleepFn` 消除真实等待。

## 接线注册方式

路由层（#40）按平台注入 `Map<Platform, WriteExecutor>`；本执行器生产接线示例：

```dart
import 'package:bookmark_hub/write/executors/bilibili_write_executor.dart';

final WriteRouter router = WriteRouter(
  // ... items / jobs / policyGate 同 #40
  executors: <Platform, WriteExecutor>{
    Platform.bilibili: BilibiliWriteExecutor(
      credentials: () async => biliCredentialsFromSecureStore(), // 见下
      transport: HttpBiliWriteTransport(),
    ),
  },
);
```

- 凭证来源（安全存储）不在本卡范围；`credentials` 回调返回
  `BiliWriteCredentials(cookie)`（整段 Cookie 原文，执行器内部解析
  `bili_jct` 作 csrf）或 null。凭证只在内存，不落盘、不打印，
  `toString` 只含长度。
- 未注册的平台保持 #40 行为：一律 `unsupported` 不发请求。

## 真实净零验证步骤（沿 #40 README 口径，需要真实凭证）

1. 读平台原状态（回读接口确认当前点赞/收藏状态）；
2. 执行写（路由 `route(action, item)` → 本执行器单次请求）；
3. 回读确认状态与预期一致（执行器内部已轮询确认）；
4. 执行反向写（`likeOn`↔`likeOff`、`favoriteOn`↔`favoriteOff`）；
5. 再次回读确认恢复原状态。
任一步对不上即停止并排查，不留下账号改动。

## 本卡的真实净零验证记录（2026-12-08 实测）

凭证可用（`C:\Users\Lolit\chuchuang-secrets\bilibili.txt` 为真实凭证：
SESSDATA 222 字符、bili_jct 32 字符）。用一次性探针（`dart run`，验证后已删除）
按上述步骤执行了两段净零，实测输出（只含 code、轮询计数与页码，凭证不出现）：

```text
[L0] likeBefore=0
[L1] 写：点赞（likeOn）→ 结果=succeeded
[L2] likeAfterOn=1
[L3] 反向写：取消点赞（likeOff）→ 结果=succeeded
[L4] likeAfterOff=0
[F0] 扫描默认收藏夹（12 页非空，第 13 页为空）→ inFavBefore=false
[F1] 写：收藏（favoriteOn）→ 结果=succeeded
[F2] 兜底回读 → page1Contains=true
[F3] 反向写：取消收藏（favoriteOff）→ 结果=succeeded
[F4] 全量重扫 → inFavAfter=false
[5] netZero=true，账号状态未改变（退出码 0）
```

与 #11 口径一致：点赞 0→1→0、收藏加→删、netZero=true；执行器返回均为
`succeeded`（内部回读轮询确认）。探针为写作用域外的临时文件，取证后已删除，
仓库内不再保留。

## 测试

```powershell
cd app
cmd /c "C:\Users\Lolit\devtools\flutter-gitee\bin\flutter.bat" test test\write\executors
```

- 传输层用 `FakeBiliWriteTransport`（GET/POST 分开记录与回放），
  **不发真实网络、不用真实账号**；凭证为合成值。
- 19 个用例：四分类（成功+回读确认、-101、-412、其他业务码、网络异常→unknown、
  非 JSON→unknown、likeOff/favoriteOff 映射）、动作与参数边界（凭证缺失、
  缺 csrf、缺收藏夹、缺 aid、纯数字 nativeId、凭证 toString 不回显）、
  轮询两分支（一次确认、多次确认、窗口超时、收藏确认/超时、回读异常）。

## 已知边界

- 开发中曾把 POST 直接用 dart:io 发（未走传输抽象），单测会打真实接口——
  已废弃，改为本卡自带 `BiliWriteTransport` 抽象（GET+POST），生产
  `HttpBiliWriteTransport`、测试假实现；教训：任何网络调用都必须经可注入传输。
- #11 实测「点赞成功后立刻取消会收到 65004」——本执行器写成功后必须等回读
  确认（轮询窗口内确认才算 succeeded），反向操作由调用方在确认后发起；
  单写动作的语义在净零步骤里由「回读确认 → 反向写」保证。
- `HttpBiliWriteTransport` 不打印任何请求头，避免 cookie 落日志。
