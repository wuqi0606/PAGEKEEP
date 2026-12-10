/// 应用装配层 v0.1：把数据层、同步引擎、同步源端口、写路由与执行器注册表
/// 在启动时装配成整体。
///
/// 依据 #49 卡面：
/// - 单一装配入口 [AppGraph]：页面实现卡从这里取用引擎与写路由（见 README）；
/// - 凭证默认空注入（[MapCredentialPort] 口径，内存、不落盘）；#103 起生产
///   启动可注入 [PersistentCredentialPort]（DPAPI 密文读回，见 main.dart），
///   缺凭证时同步如实走 authExpired 前置路径；
/// - 不实现任何 UI 页面、不改外壳页面语义；adapters/core/sync/write 既有文件
///   零改动，只 import 引用；
/// - v0.1 数据库默认内存（测试用 [AppGraph.openInMemory]）；#103 起生产
///   用 [AppGraph.open] 传 dbPath 落盘，两端口径同一装配路径。
library;

import 'package:sqflite_common_ffi/sqflite_ffi.dart' show DatabaseFactory;

import '../core/core.dart';
import '../sync/sync.dart';
import '../write/write.dart';

/// 应用装配图：一次性构造，全 app 共享。
///
/// 通过 [AppGraph.open]（生产）或 [AppGraph.openInMemory]（测试）创建；
/// 页面卡经构造注入拿到本对象后按需取用字段。
class AppGraph {
  AppGraph._(
    this.database,
    this.items,
    this.tags,
    this.collections,
    this.cursors,
    this.jobs,
    this.credentials,
    this.engine,
    this.writeRouter,
    this.writeExecutors,
  );

  /// 打开装配图（异步：含建库与建表）。
  ///
  /// [dbPath] 数据库文件路径；null 时默认内存库（测试口径）。生产由
  /// `main.dart` 传 `AppPaths.databasePath`（#103 落盘）。
  /// [factory] 便于测试注入（见 [AppGraph.openInMemory]）。
  /// [cookieSource] 凭证来源：平台标识 → cookie 原文；缺省空映射（无凭证）。
  /// [credentialPort] 凭证端口：生产注入 [PersistentCredentialPort]
  /// （安全存储读回）；不传时按 [cookieSource] 组 [MapCredentialPort]。
  /// [writePolicyGate] 写开关（D9），缺省全开（#40 已验收默认口径）。
  /// [bilibiliTransport] B站写传输（生产缺省 HttpBiliWriteTransport，测试注入假实现）。
  static Future<AppGraph> open({
    String? dbPath,
    DatabaseFactory? factory,
    Map<String, String?>? cookieSource,
    CredentialPort? credentialPort,
    WritePolicyGate? writePolicyGate,
    BiliWriteTransport? bilibiliTransport,
  }) async {
    final CoreDatabase database = dbPath == null
        ? await CoreDatabase.openInMemory(factory: factory)
        : await CoreDatabase.open(path: dbPath, factory: factory);
    return _assemble(
      database,
      cookieSource,
      credentialPort,
      writePolicyGate,
      bilibiliTransport,
    );
  }

  /// 打开内存装配图（测试用；与生产同一装配路径）。
  static Future<AppGraph> openInMemory({
    DatabaseFactory? factory,
    Map<String, String?>? cookieSource,
    WritePolicyGate? writePolicyGate,
    BiliWriteTransport? bilibiliTransport,
  }) {
    return open(
      factory: factory,
      cookieSource: cookieSource,
      writePolicyGate: writePolicyGate,
      bilibiliTransport: bilibiliTransport,
    );
  }

  static Future<AppGraph> _assemble(
    CoreDatabase database,
    Map<String, String?>? cookieSource,
    CredentialPort? credentialPort,
    WritePolicyGate? writePolicyGate,
    BiliWriteTransport? bilibiliTransport,
  ) async {
    final ItemRepository items = SqliteItemRepository(database);
    final TagRepository tags = SqliteTagRepository(database, items);
    final CollectionRepository collections = SqliteCollectionRepository(
      database,
      items,
    );
    final SyncCursorRepository cursors = SqliteSyncCursorRepository(database);
    final WriteJobRepository jobs = SqliteWriteJobRepository(database);

    // 凭证：默认空注入（MapCredentialPort 口径，内存不落盘）；生产启动由
    // main.dart 注入 PersistentCredentialPort（DPAPI 密文读回，#103）。
    final CredentialPort credentials =
        credentialPort ??
        MapCredentialPort(cookieSource ?? const <String, String?>{});

    // 同步引擎（#39）+ 同步源端口装配在 lib/sync/sync_sources.dart（#47）。
    final SyncEngine engine = SyncEngine(
      items: items,
      cursors: cursors,
      credentials: credentials,
    );

    // 写路由（#40）+ B站执行器注册表（#45）：B站凭证与同步走同一来源注入；
    // 传输缺省生产实现（HttpBiliWriteTransport），测试注入假实现。
    final Map<Platform, WriteExecutor> executors = buildWriteExecutors(
      bilibiliCredentials: () async {
        final String? cookie = await credentials.credentialFor('bilibili');
        if (cookie == null || cookie.isEmpty) {
          return null;
        }
        return BiliWriteCredentials(cookie);
      },
      bilibiliTransport: bilibiliTransport,
    );
    final WriteRouter writeRouter = WriteRouter(
      items: items,
      jobs: jobs,
      policyGate: writePolicyGate ?? const AllWritePolicyGate(),
      executors: executors,
    );

    return AppGraph._(
      database,
      items,
      tags,
      collections,
      cursors,
      jobs,
      credentials,
      engine,
      writeRouter,
      executors,
    );
  }

  /// 核心数据库句柄。
  final CoreDatabase database;

  /// 条目仓储。
  final ItemRepository items;

  /// 标签仓储。
  final TagRepository tags;

  /// 集合仓储（本地集合，多对多，条目带集合内顺序；#70）。
  final CollectionRepository collections;

  /// 同步游标仓储。
  final SyncCursorRepository cursors;

  /// 写任务仓储。
  final WriteJobRepository jobs;

  /// 凭证端口（生产为 [PersistentCredentialPort]，默认空注入）。
  final CredentialPort credentials;

  /// 同步引擎。
  final SyncEngine engine;

  /// 写操作路由。
  final WriteRouter writeRouter;

  /// 平台写执行器注册表（当前仅 bilibili）。
  final Map<Platform, WriteExecutor> writeExecutors;

  /// 关闭数据库（进程退出或测试收尾用）。
  Future<void> close() => database.close();
}
