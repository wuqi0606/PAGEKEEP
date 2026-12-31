import 'package:pagekeep/app/library_entry_service.dart';
import 'package:pagekeep/core/http_transport.dart';
import 'package:pagekeep/data/content/xiaoheihe_content.dart';
import 'package:pagekeep/data/content/xiaohongshu_content.dart';
import 'package:pagekeep/data/content/zhihu_content.dart';
import 'package:pagekeep/data/db/library.dart';
import 'package:pagekeep/data/notifications/key_value_notification_settings_repository.dart';
import 'package:pagekeep/data/platform/adapters.dart';
import 'package:pagekeep/data/platform/default_adapter_factories.dart';
import 'package:pagekeep/data/settings/local_storage_settings_repository.dart';
import 'package:pagekeep/domain/auth/account_session.dart';
import 'package:pagekeep/domain/backup/data_privacy_controller.dart';
import 'package:pagekeep/domain/content/content_source.dart';
import 'package:pagekeep/domain/entries/entry.dart';
import 'package:pagekeep/domain/link_add/link_add_models.dart';
import 'package:pagekeep/domain/notifications/notification_models.dart';
import 'package:pagekeep/domain/platform/platform_registry.dart';
import 'package:pagekeep/domain/search/search.dart';
import 'package:pagekeep/domain/settings/storage_settings.dart';
import 'package:pagekeep/domain/sync/sync_unit_repository.dart';
import 'package:pagekeep/domain/sync/sync_unit_service.dart';
import 'package:pagekeep/domain/trash/trash_models.dart';
import 'package:pagekeep/domain/tags/tag.dart';
import 'package:pagekeep/features/xiaohongshu/xiaohongshu_web_gateway.dart';
import 'package:pagekeep/data/auth/account_storage.dart';

/// 唯一组合根：创建并持有全部服务、仓储与平台注册表。
class AppContainer {
  AppContainer({
    required this.registry,
    required this.session,
    required this.trashRepository,
    required this.storageSettings,
    required this.notificationSettings,
    required this.permissionGateway,
    required this.tagRepository,
    required this.dataPrivacyController,
    required this.syncUnitRepository,
    required this.linkAddRepository,
    required this.loadEntries,
    required this.searchEntries,
    required this.zhihuContentSource,
    required this.xiaoheiheContentSource,
    this.xiaohongshuContentSource,
    this.dispose,
  });

  final PlatformRegistry registry;
  final AccountSession session;
  final TrashRepository trashRepository;
  final StorageSettingsRepository storageSettings;
  final NotificationSettingsRepository notificationSettings;
  final NotificationPermissionGateway permissionGateway;
  final TagRepository tagRepository;
  final DataPrivacyController dataPrivacyController;
  final SyncUnitRepository syncUnitRepository;
  final LinkAddRepository? linkAddRepository;
  final Future<List<FavEntry>> Function() loadEntries;
  final Future<SearchOutcome> Function(String keyword) searchEntries;
  final ZhihuContentSource? zhihuContentSource;
  final ContentSource? xiaoheiheContentSource;
  final ContentSource? xiaohongshuContentSource;
  final Future<void> Function()? dispose;

  /// 生产装配：真实库 + 安全存储 + 真实网络适配器。
  static Future<AppContainer> bootstrap({
    HttpTransport transport = const RealHttpTransport(),
  }) async {
    final AccountStorage storage = AccountStorage();
    final Library library = await Library.openDefault();
    final XiaohongshuWebViewGateway xiaohongshuGateway =
        XiaohongshuWebViewGateway();
    final Map<String, AdapterFactory> factories = defaultAdapterFactories(
      transport,
      xiaohongshuGateway: xiaohongshuGateway,
    );
    final PlatformRegistry registry = PlatformRegistry(factories: factories);
    final AccountSession session = AccountSession(
      store: storage,
      registry: registry,
    );
    final LibraryEntryService entries = LibraryEntryService(
      library: library,
      credentials: storage,
      adapterFactories: factories,
    );
    return AppContainer(
      registry: registry,
      session: session,
      trashRepository: library.trash,
      storageSettings: LocalStorageSettingsRepository(library.path),
      notificationSettings: KeyValueNotificationSettingsRepository(
        library.settings,
      ),
      permissionGateway: const NoopNotificationPermissionGateway(),
      tagRepository: library.tagRepository,
      dataPrivacyController: library.dataPrivacy,
      syncUnitRepository: SyncUnitService(
        store: library.syncUnitStore,
        credentials: storage,
        adapterFactories: factories,
        pipelineStore: library.syncStore,
      ),
      linkAddRepository: library.linkAdd,
      loadEntries: entries.loadEntries,
      searchEntries: entries.searchEntries,
      zhihuContentSource: ZhihuContentService(
        cache: library.contentCache,
        credentials: storage,
      ),
      xiaoheiheContentSource: XiaoheiheContentService(
        cache: library.contentCache,
        credentials: storage,
      ),
      xiaohongshuContentSource: XiaohongshuContentService(
        cache: library.contentCache,
        credentials: storage,
        gateway: xiaohongshuGateway,
      ),
      dispose: library.close,
    );
  }
}
