# 应用装配层 v0.1

本目录是应用装配入口：把核心数据层（#9）、同步引擎（#39）、同步源十端口
（#47）、写路由（#40）、B站执行器注册表（#45）在启动时装配成整体。
只 import 引用，不改 adapters/、core/、sync/、write/ 任何既有文件；
不实现 UI 页面、不改外壳页面语义（页面实现归 #46 落定后的 UI 页面卡）。

## 文件

```text
lib/bootstrap/
├── bootstrap.dart                  # AppGraph：单一装配入口
├── app_paths.dart                  # 数据目录解析（#103）
├── persistent_credential_port.dart # 凭证密文读回端口（#103）
└── README.md
```

main.dart 启动时 `AppPaths.resolve()` 解析数据目录并建目录，再
`await AppGraph.open(dbPath: paths.databasePath, credentialPort: ...)` 后把装配图
交给 `BookmarkHubApp`；装配失败应用无法启动（fail-fast，不静默降级）。

## 复用方式（页面卡怎么取用）

页面实现卡在 widget 树上层拿到 `BookmarkHubApp.graph`（或自行经构造注入）
后按需取用：

```dart
// 同步一个来源（B站收藏夹）：
final SyncRunResult result = await graph.engine.run(
  accountId: accountId,
  cursorKey: 'fav:p1',
  source: BilibiliFavoriteSource(
    adapter: BilibiliAdapter(),
    folderId: mediaId,
    credential: () => graph.credentials.credentialFor('bilibili'),
  ),
);

// 路由一次写操作（B站点赞）：
final WriteRouteResult r = await graph.writeRouter.route(WriteAction.likeOn, item);

// 数据查询：
final ItemPage page = await graph.items.query(const ItemQuery(limit: 50));

// 本地集合（#70）：
final Collection collection = await graph.collections.create(name: '稍后再看');
await graph.collections.addItem(collection.id, item.id);
final List<Item> members = await graph.collections.listItems(collection.id);
```

可注入点（均为可选参数，缺省即 v0.1 默认口径）：

| 参数 | 缺省 | 说明 |
| --- | --- | --- |
| `dbPath` / `factory` | 内存库 | 生产传 `AppPaths.databasePath` 落盘（#103）；测试仍用 `openInMemory` |
| `cookieSource` | 空映射 | 平台标识 → cookie 原文（内存、不落盘；生产不再用它，改注入 `credentialPort`） |
| `credentialPort` | 按 `cookieSource` 组 `MapCredentialPort` | 生产注入 `PersistentCredentialPort`（DPAPI 密文读回，#103） |
| `writePolicyGate` | 全开 | D9 写开关（#40 已验收默认口径） |
| `bilibiliTransport` | 生产 HTTP | 测试注入 #44 假传输（见 test/bootstrap） |

## 数据落在哪里（#103，Human 可照着找文件）

Windows 下应用首次启动会建目录 `%APPDATA%\bookmark_hub\`（展开即
`C:\Users\<用户名>\AppData\Roaming\bookmark_hub\`），里面两个文件：

| 文件 | 内容 |
| --- | --- |
| `bookmark_hub.sqlite` | 条目、标签、集合、同步游标、写任务（SQLite 单文件） |
| `credentials.dpapi` | 各平台 cookie 的整块 DPAPI 密文（Windows 用户+机器绑定，换机器/换用户解不开） |

- **备份**：退出应用后复制整个 `bookmark_hub` 目录即可；恢复时放回同一路径。
- **卸载**：本应用没有安装器/卸载脚本，删目录就是清数据；程序目录本身不含
  用户数据。
- **两个实例**：双击两次会起两个进程写同一个库，连接上设了
  `PRAGMA busy_timeout = 5000`（见 `core/db/core_database.dart`），等锁 5 秒
  再报错而不是立刻 "database is locked"。
- **出包不带数据**：`release/packaging/pack-windows-portable.ps1` 只拷
  `build\windows\x64\runner\Release` 的产物，不碰 `%APPDATA%`。

## 凭证口径

生产启动（`main.dart`）：`SecureCredentialStore(file: %APPDATA%\bookmark_hub\
credentials.dpapi)` 读回密文 → `PersistentCredentialPort` 供同步引擎与写路由；
首次读取才解密并缓存，`save(platform, cookie)` 写入后刷新缓存，供后续登录卡
（P-04 登录成功存 cookie，单独开卡）调用。

- 文件里没有明文：整块 JSON 加密后落盘，密文里不含 cookie 片段；
- 解密失败（换用户/换机器/文件损坏）：文件改名 `credentials.dpapi.corrupt-<时间戳>`
  留证，按「没有可用凭证」启动，不覆盖原文件；
- 默认空注入（`MapCredentialPort`）仍保留：缺凭证时同步走引擎 authExpired
  前置路径（零请求整批 failed），B站写执行器构造不出 isUsable 凭证如实返回
  not_logged_in。不打印凭证原文。

## 测试

```powershell
cd app
cmd /c "C:\Users\Lolit\devtools\flutter-gitee\bin\flutter.bat" test test\bootstrap test\smoke_test.dart
```

- test/bootstrap/bootstrap_test.dart（7 用例）：装配构造与类型、集合仓储经装配
  可用、凭证注入、缺凭证 authExpired、D9 开关注入 disabled、B站写路由端到端
  （假传输）、未注册平台 unsupported 回归；
- test/bootstrap/credential_persistence_test.dart（#103）：落盘文件开两遍读回
  （`RESTART_KEEP=PASS`）、DPAPI 重读（`CREDENTIAL_KEEP=PASS`）、密文不含明文；
- test/smoke_test.dart：外壳启动冒烟（装配图注入后渲染骨架文案）。

## 已知边界

- 数据库落盘只在 Windows 接好（`%APPDATA%`）；安卓应用私有目录与工厂改造在
  #100 之后接，本卡不动 pubspec 依赖（不引 path_provider）；
- 凭证安全存储只有 Windows（DPAPI）；安卓安全存储（Keystore）与 P-04 登录
  成功写 cookie 各开一卡，不塞进本卡；
- schema 版本已是 2，旧库在 `CoreDatabase.open` 时自动完成 v1→v2 建表迁移
  （#70）；
- 引擎/写路由的 UI 触发入口（同步按钮、条目操作按钮）归 UI 页面实现卡；
- sync_jobs 批次历史落库属 P-06 同步页职责，装配层不代做。
