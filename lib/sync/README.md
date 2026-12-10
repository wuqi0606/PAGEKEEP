# 同步引擎 v0.1

本目录实现同步引擎：调度（状态机）、增量判重、限流退避与失败分类。
依据 `arch/技术架构方案-v0.1.md` 第 5 节同步策略与 `arch/adapter-contract.json`
各平台限流参数；数据层直接对接 #9 已验收接口（`lib/core/`，不复制 schema）；
平台适配器差异收敛在 [SyncSourcePort] 端口，不直接依赖任何平台适配器。

注意：任务书写的 `app/lib/data/` 实际不存在，#9 数据层交付在 `app/lib/core/`，
本卡直接使用 core 既有接口，未改 core 任何文件。

## 文件

```text
lib/sync/
├── sync.dart           # 导出入口
├── sync_engine.dart    # SyncEngine：主循环（状态机/判重/游标/重试/截断）
├── sync_models.dart    # SyncJobStatus / SyncPhase / SyncScope / SyncErrorCategory / SyncPageResult / SyncRunResult / SyncPageFailure / mapCategory
├── sync_ports.dart     # SyncSourcePort / CredentialPort / Sleeper / SyncCancellation
├── sync_sources.dart   # 同步源装配：五平台适配器 → SyncSourcePort（10 个端口 + MapCredentialPort）
└── sync_throttle.dart  # 退避序列 / 重试上限 / 截断阈值（纯函数）
```

## 装配（#47）

`sync_sources.dart` 把五平台只读适配器装配成 [SyncSourcePort]，只 import
adapters/ 不改其任何文件：

| 平台 | 收藏来源 | 点赞来源 | 游标 |
| --- | --- | --- | --- |
| B站 | `BilibiliFavoriteSource`（真实拉取） | `BilibiliLikeSource`（真实拉取） | pn 页码（cursorValue=下一页页码） |
| 知乎 | `ZhihuFavoriteSource`（真实拉取） | `ZhihuLikeSource`（透传 unsupported） | offset（paging.is_end 判定） |
| 贴吧 | `TiebaFavoriteSource`（透传 unsupported：老入口已死） | `TiebaLikeSource`（透传 unsupported：无个人维度） | — |
| 小红书 | `XiaohongshuFavoriteSource`（透传 unsupported：接口未捕获） | `XiaohongshuLikeSource`（透传 unsupported） | — |
| 小黑盒 | `XiaoheiheFavoriteSource`（透传 unsupported：接口未定位） | `XiaoheiheLikeSource`（透传 unsupported） | — |

- 透传语义：适配器的 `unsupported` 结论原样带出（错误码 + 证据路径），经
  `mapCategory` 归入 unknown 分类，引擎按「非重试」整批失败处理——如实呈现
  「该来源本版不支持」，不伪装成功也不虚构条目；
- 贴吧「我喜欢的吧」（fetchLikedForums）**不装配为同步来源**（PMO 已拍板，
  2026-12-08，#47 Thread seq 4）：它返回的是吧列表不是帖子条目（无 tid），
  装进条目库会虚构条目语义；以后要做另开卡评估；
- B站条目标准化失败（缺 bvid/aid）整页按 parse 分类失败，不静默丢弃；
- 凭证：端口只接收「按平台取 cookie 原文」回调；[MapCredentialPort] 是
  内存注入示例（安全存储后续卡接入时替换该层），不落盘不回显；
- 限流参数逐端口透传各适配器 rateLimit（契约值，D4 建议值 verified=false）。

### 完整调用方式（引擎 + 端口 + 真实适配器）

```dart
final engine = SyncEngine(
  items: SqliteItemRepository(coreDb),
  cursors: SqliteSyncCursorRepository(coreDb),
  credentials: MapCredentialPort({'bilibili': cookie, 'zhihu': zhihuCookie}),
);
final result = await engine.run(
  accountId: accountId,
  cursorKey: 'fav:p1', // 游标键由装配层定，建议形如 <范围>:<游标字段>
  source: BilibiliFavoriteSource(
    adapter: BilibiliAdapter(),
    folderId: mediaId,
    credential: () async => cookie, // 每次拉取前取最新
  ),
);
```

仍待接入：凭证安全存储（flutter_secure_storage）、知乎/小红书/小黑盒能力缺口
（列表接口待抓包确认）、频控实测回填契约。


## 设计

### 端口收敛平台差异

五个适配器的返回类型不同（B站 `Page<RawItem>`+`ItemDraft.toItem`、知乎/贴吧
`Page<Item>`、小红书 `unsupported`），引擎只对 [SyncSourcePort] 编程：

```dart
abstract class SyncSourcePort {
  String get platform;        // bilibili / zhihu / ...
  SyncScope get scope;        // favorite / like
  int get batchSize;          // 契约参数
  int get intervalMs;
  int get maxRetries;
  String get rateLimitSource; // 出处写进明细
  bool get rateLimitVerified; // D4 建议值=false，不伪装实测
  Future<SyncPageResult> fetchPage(String? cursor);
}
```

端口实现（把各平台类型转成统一 [SyncPageResult]）由装配层后续接入；
测试用假端口回放，不发真实网络。

### 凭证与时间

- [CredentialPort]：按平台取凭证（cookie 原文），无凭证按 `authExpired`
  整批失败；本卡不实现安全存储、不落盘；
- [Sleeper]：页间隔与退避等待走端口，测试注入立即返回（零等待）；
  生产用 [WallClockSleeper]。

### 状态机（arch 5.1）

`queued → running(fetching → normalizing → upserting) → succeeded | partial | failed | cancelled`

- 取消在页边界生效（[SyncCancellation]），已入库数据保留，终态 cancelled；
- 限流/登录失效整批止损（后续页不再拉），已有产出记 partial；
- permission（隐私 53013 类）跳过该范围：有产出 partial，无产出 failed；
- parse/unknown 整批 failed（结构不符说明适配器需要修，继续拉没有意义）；
- 每页成功入库即写 `sync_cursors`（account+scope+cursorKey），崩溃后按游标续跑；
- 重试恢复的失败页保留在 `failures` 明细里（`recovered=true`），供 UI 展示
  「该页曾失败、重试成功」，但**不拉低批次终态**——arch 5.6 的退避重试是
  恢复路径，不是失败；终态 partial 只由未恢复的失败页决定。

v0.1 说明：状态机的 `queued/running` 两态由调用方持有（批次开始前的排队与
运行中标记属于 job 管理，P-06 同步页的职责）；本引擎返回的 [SyncRunResult]
携带终态与全部明细，写入 sync_jobs 由装配层落库。

### 增量与判重（arch 5.2）

- 判重键 `content_key + source_type`：直接复用 #9 `upsert` 的既有语义
  （命中更新可变字段、保留 tags/note/importBatchId），不自造判重；
- 游标：每页成功后写 [SyncCursorRepository]；下次 run 传入上次值续传。

### 限流与退避（arch 5.3 / 5.4）

- 页间隔 `intervalMs` 来自端口（契约值，D4 建议值 verified=false）；
- 退避序列 30s → 2min → 10min（`kSyncBackoffSequence`），最多 2 次
  （`kSyncMaxBackoffRetries`）；只有 network 可重试；
- 限流/验证码（rateLimited）不自动重试，整批止损；
- 截断：条数 ≥1000 或页数 ≥50 停止，`truncated=true`（D4 假设值，未实测）。

### 失败分类（arch 5.6，含 permission 共六类）

| 分类 | 来源（mapCategory） | 处理 | 自动重试 |
| --- | --- | --- | --- |
| authExpired | notLoggedIn | 无凭证整批失败；页中命中整批止损 | 否 |
| rateLimited | rateLimited / riskControl | 停止该来源 | 否 |
| network | network | 退避后重试，≤2 次 | 是 |
| parse | parse | 整批失败 | 否 |
| permission | privacyHidden / hide | 跳过该范围 | 否 |
| unknown | unsupported / apiError / unknown / 其他 | 记失败明细 | 否 |

### 状态一致性（arch 5.5）

同 content_key 的收藏/点赞状态是内容级事实（docs 2.5：不允许一条 on 一条 off）。
入库时对 unknown 状态先与库内已知值合并（`_mergeKnownStates`）：本行 unknown 的
维度若库内已有 on/off（含同 content_key 另一来源行的已知值），沿用已知值入库，
不让 #9 upsert 的可变列把已知值打回 unknown；两维都已知则原样入库。
入库后非 unknown 维度用 #9 的 `updateStates(contentKey, ...)` 把同内容全部行
一起更新；`unknown` 不参与覆盖（平台没给状态不能覆盖已知值）。

## 测试

```powershell
cd app
cmd /c "C:\Users\Lolit\devtools\flutter-gitee\bin\flutter.bat" test test\sync
```

- 数据层用 #9 真实实现（`CoreDatabase.openInMemory` + SQLite 仓储），不是自造
  假仓储——判重/游标/状态一致性都打在真实行为上；
- 平台端口用假实现回放页序列与错误；Sleeper 注入立即返回（测试零等待）；
  不发真实网络、不用真实账号；
- 测试文件：`test/sync/sync_engine_test.dart`（24 个用例）+
  `test/sync/sync_sources_test.dart`（23 个装配用例：真实适配器+假传输）+
  `test/sync/fake_ports.dart`（回放假端口/固定凭证/记录型 Sleeper）+
  `test/sync/test_fixtures.dart`（内存库装配与中性样例条目）；
- 装配用例覆盖：B站收藏/点赞与知乎收藏的拉取成功（条目数/字段/URI 参数）、
  分页续传游标（pn=2、offset=20）、unsupported 透传（知乎点赞、贴吧收藏帖/
  点赞、小红书收藏/点赞、小黑盒收藏/点赞，全部零请求）、B站 -101/-412/53013
  分类、知乎缺凭证/403 挑战页、限流参数沿契约 verified=false、与引擎端到端
  （缺凭证 authExpired 前置零请求、两页同步入库游标落库、unsupported 经引擎
  批次失败带证据）；
- 覆盖：全流程成功（多页+游标推进+页间隔）、游标续传（第二次 run 从上次游标
  开始）、判重计数、取消（页边界生效已入库保留）、截断条数（满 1000 停）、
  截断页数（满 50 停）、限流不重试（止损 partial）、permission 跳过（partial）、
  authExpired 中途止损、parse/unknown 整批失败、无凭证与空凭证（不进页循环）、
  network 退避恢复（失败页 recovered 不拉低终态）、重试耗尽（30s→2min 恰两次
  后 failed）、同 content_key 双来源状态一致、unknown 不覆盖库内已知值、
  全新条目 unknown 保持、退避/重试/映射纯函数与常量对齐。

## 已知边界

- 端口到五个真实适配器的装配（bilibili RawItem→Item 转换器等）属装配层/各平台
  卡的后续工作，本卡只定义抽象并提供测试假端口；
- sync_jobs / import_batches 表的落库（批次历史）属 P-06 同步页与装配层职责，
  本引擎只返回 [SyncRunResult]；
- 限流参数全部来自契约（D4 建议值 verified=false），引擎不做二次判定；
- 写操作路由不在本卡（另行开卡 #40）。
