import 'package:bookmarkhub_android/data/db/library.dart';
import 'package:bookmarkhub_android/domain/auth/credential_store.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/domain/search/search.dart';
import 'package:bookmarkhub_android/domain/sync/sync_pipeline.dart';

/// 收藏箱数据入口：同步并读取条目、关键词检索。
class LibraryEntryService {
  LibraryEntryService({
    required this.library,
    required this.credentials,
    required this.adapterFactories,
  });

  final Library library;
  final CredentialStore credentials;
  final Map<String, AdapterFactory> adapterFactories;

  Future<void> syncAll() async {
    final SyncCoordinator coordinator = SyncCoordinator(
      credentials: credentials,
      store: library.syncStore,
      adapterFactories: adapterFactories,
    );
    await coordinator.runAll();
  }

  Future<List<FavEntry>> loadEntries() async {
    try {
      await syncAll();
    } catch (_) {
      // 同步失败也让用户看到库里已有条目；平台级失败由管线记入批次。
    }
    return library.items.loadAll();
  }

  Future<SearchOutcome> searchEntries(String keyword) =>
      library.searchItems(keyword);
}
