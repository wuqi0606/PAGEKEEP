# 写操作路由 v0.1

本目录实现写操作路由（乐观更新、WriteJob 落库、D9 平台开关与 unknown 回读），
依据 `arch/技术架构方案-v0.1.md` 第 6 节。数据层走 #9 已验收的
`WriteJobRepository` / `ItemRepository` 抽象（SQLite 实现，`write_jobs` 表与
`arch/schema.sql` 一致），不复制 schema、不自建表。

## 文件

```text
lib/write/
├── write.dart                    # 导出入口
├── write_executor.dart           # WriteExecutor 抽象 + WriteExecutionResult 四分类（succeeded/failed/unknown/unsupported）
├── write_executors_registry.dart # 平台→执行器注册表装配（当前注册 bilibili，其余平台待后续卡）
├── write_policy_gate.dart        # D9 平台写开关（可注入策略；默认 AllWritePolicyGate 全开）
├── write_router.dart             # WriteRouter：路由状态机、防抖、乐观更新与回滚、unknown 回读
└── executors/                    # 平台真执行器（详见 executors/README.md）
```

## 路由流程（arch 6.1 逐条）

1. UI 点击 → 乐观更新：同 `content_key` 全行更新目标态（状态是内容级事实，
   `ItemRepository.updateStates`）；
2. 创建 `write_jobs(pending)` → 按平台执行器发**一次**请求；
3. 结果三分类：
   - `succeeded` → job 置 succeeded，目标态落库；
   - `failed` → job 置 failed（带错误码），本地回滚为路由前捕获的原状态快照；
   - `unknown` → 本地回滚为原状态快照 → 回读一次：确认则 succeeded 并盖
     `readbackAt`；读不到保持 unknown 盖 `readbackAt`（P-24「操作待确认」由
     unknown 记录驱动）；
4. `unsupported`（未注册执行器或执行器报不支持）→ 属「明确不可写」而非未知：
   job 记 failed（错误码 `unsupported`）、状态回滚，路由结果透传 unsupported。

其他约束：

- **unknown 不允许自动重试**（arch 6.1/6.3）：重新检查只能人工触发
  （`rerouteUnknown`），路由层自身不循环调执行器；
- **防抖**（6.3）：3 秒内同 `item_id + action` 重复点击合并为一次
  （返回 `debounced`，不发第二次请求）；
- **D9 开关**（6.2，已拍板）：默认全开（`AllWritePolicyGate`）；设置页按平台
  提供「允许写操作到平台」开关（P-20），关闭时**不发请求、不建 job**、
  本地状态不动，直接返回 `disabled`。最终隐藏清单「待 Human 拍板」（P-05），
  本层不写死任何平台的额外隐藏逻辑；
- 回滚用**路由前捕获的原状态快照**：乐观更新会覆盖库内原值，事后读库只能
  读到乐观值，不能用于回滚。

## 执行器接线（重要边界）

各平台适配器的 `write()` 接口在 v0.1 并不统一（知乎/小红书有返回 unsupported
的 stub；B站/贴吧/小黑盒是只读卡、没有 write 方法），所以路由层定义自己的
`WriteExecutor` 抽象，按平台注入 `Map<Platform, WriteExecutor>`：

- **bilibili 已注册**（#45 接线卡，执行器为 #44 验收的 `BilibiliWriteExecutor`，
  #11 净零实测依据）：`write_executors_registry.dart` 的
  `buildWriteExecutors()` 提供 `bilibili → BilibiliWriteExecutor` 的注册表，
  凭证回调与传输按需注入（生产凭证来源由安全存储卡提供，不经本层）；
- **其余平台（zhihu / tieba / xiaohongshu / xiaoheihe / browser）不注册**——
  未注册平台一律返回 `unsupported`，不发请求、不伪装能力，待各自写执行器卡
  验收后在 `buildWriteExecutors()` 内追加注册项；
- 五平台适配器的 `write()` stub 与本抽象无关（stub 也不会被本路由调用）；
- 应用装配层（main.dart 启动注入）留 UI 层实现卡承接，本层只保证
  「路由层拿到注册表即可用」：

```dart
final WriteRouter router = WriteRouter(
  items: items,
  jobs: jobs,
  policyGate: const AllWritePolicyGate(),
  executors: buildWriteExecutors(
    bilibiliCredentials: () => secureStore.readBiliCookie(),
  ),
);
```

## 净零验证操作步骤（开发与验收用，不在单测里真实调用）

依据 arch 6.3 与 `poc/records/01-bilibili.md`（`poc/scripts/bilibili.mjs --own --write` 已实现同流程）：

1. 读平台原状态（回读接口或同步引擎回读）并记录；
2. 执行写（路由 `route(action, item)`，平台执行器发单次请求）；
3. 回读确认状态与预期一致；
4. 执行反向写（`favoriteOn`↔`favoriteOff`、`likeOn`↔`likeOff`）；
5. 再次回读确认恢复原状态。
任一步对不上即停止并排查，不留下账号改动。**该流程需要真实账号凭证，
单测里全部用假执行器，不真实调用。**

## 错误口径

| 路由结果 | 触发条件 | 本地状态 | write_jobs |
| --- | --- | --- | --- |
| `succeeded` | 执行器确认成功，或 unknown 回读确认 | 目标态（或回读值） | succeeded（回读确认盖 readbackAt） |
| `failed` | 执行器明确拒绝（-101、业务错误码） | 回滚为原状态快照 | failed 带错误码 |
| `unknown` | 超时/网络中断/无法判定，且回读读不到 | 回滚为原状态快照 | unknown 盖 readbackAt（不自动重试） |
| `unsupported` | 平台未注册执行器，或执行器报不支持 | 未注册：不动；执行器报：回滚 | 未注册：不建 job；执行器报：failed(unsupported) |
| `disabled` | D9 开关关闭 | 不动 | 不建 job |
| `debounced` | 3 秒内同 item+action 重复点击 | 不动（沿用第一次的结果） | 不新建（返回既有 jobId） |

## 测试

```powershell
cd app
cmd /c "C:\Users\Lolit\devtools\flutter-gitee\bin\flutter.bat" test test\write
```

- 数据层用 #9 的 `CoreDatabase.openInMemory()` + 真实 SQLite 仓储实现
  （同一套表结构，不复制 schema）；执行器用可编程假实现（ScriptedExecutor）
  与假传输（FakeBiliWriteTransport）。
- 37 个用例覆盖：路由 13（成功含乐观更新时序、失败回滚、unknown 回读两分支、
  rerouteUnknown 两分支、未注册执行器与执行器报 unsupported 两形态、D9 关闭、
  默认全开、防抖窗口内外）+ 执行器 19（四分类、参数边界、轮询两分支）+
  注册表 5（bilibili 已注册、其余平台不注册、注册后经路由派发成功、
  参数缺失 failed 回滚、未注册平台 unsupported 回归）。
- **不发真实网络、不用真实账号**；凭证不经过路由层（执行器内部自理）。
