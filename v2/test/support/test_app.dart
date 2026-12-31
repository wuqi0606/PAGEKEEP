import 'package:fluent_ui/fluent_ui.dart';

import 'legacy_api.dart';
import 'package:bookmarkhub_android/app/app_container.dart';
import 'package:bookmarkhub_android/app/home_shell.dart';
import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/data/content/zhihu_content.dart';
import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/data/platform/default_adapter_factories.dart';
import 'package:bookmarkhub_android/domain/auth/account_session.dart';
import 'package:bookmarkhub_android/domain/backup/data_privacy_controller.dart';
import 'package:bookmarkhub_android/domain/content/content_source.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_models.dart';
import 'package:bookmarkhub_android/domain/notifications/notification_models.dart';
import 'package:bookmarkhub_android/domain/platform/platform.dart';
import 'package:bookmarkhub_android/domain/platform/platform_registry.dart';
import 'package:bookmarkhub_android/domain/search/search.dart';
import 'package:bookmarkhub_android/domain/settings/storage_settings.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_repository.dart';
import 'package:bookmarkhub_android/domain/trash/trash_models.dart';
import 'package:bookmarkhub_android/features/auth/login_page.dart';
import 'package:bookmarkhub_android/features/settings/settings_page.dart';
import 'package:bookmarkhub_android/features/tags/tag_models.dart';
import 'package:bookmarkhub_android/domain/tags/tag.dart';
import 'package:bookmarkhub_android/main.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/data/auth/account_storage.dart';

import 'in_memory_backup.dart';
import 'in_memory_notifications.dart';
import 'in_memory_storage_settings_repository.dart';
import 'in_memory_sync_unit_repository.dart';
import 'in_memory_tag_repository.dart';
import 'in_memory_trash_repository.dart';

/// 测试用平台适配器：B 站登录态委托给测试的 [ApiClient] 假实现。
class _ClientBilibiliAdapter extends PlatformAdapter {
  _ClientBilibiliAdapter(this._client, this._cookie);

  final ApiClient _client;
  final String _cookie;

  @override
  String get platform => platformBilibili;

  @override
  String get label => 'B站';

  @override
  List<String> get requiredCookieKeys => const <String>['SESSDATA'];

  @override
  Future<LoginStatus> checkLogin() async {
    _client.setCookie(_cookie);
    final ProbeResult result = await _client.probe();
    switch (result.kind) {
      case ProbeKind.valid:
        return LoginStatus.valid;
      case ProbeKind.notLoggedIn:
        return LoginStatus.notLoggedIn;
      case ProbeKind.riskControl:
        return LoginStatus.riskControl;
      case ProbeKind.networkError:
        return LoginStatus.networkError;
    }
  }

  @override
  Future<List<RemoteFolder>> listFolders() async => const <RemoteFolder>[];

  @override
  Future<FetchPage> fetchPage(RemoteFolder folder, int page) async =>
      const FetchPage(items: <PlatformItem>[]);
}

PlatformRegistry _testRegistry({ApiClient? client, HttpTransport? transport}) {
  final Map<String, AdapterFactory> factories = defaultAdapterFactories(
    transport ?? const RealHttpTransport(),
  );
  if (client != null) {
    factories[platformBilibili] = (String cookie) =>
        _ClientBilibiliAdapter(client, cookie);
  }
  return PlatformRegistry(factories: factories);
}

AccountSession testAccountSession({
  required AccountStorage storage,
  ApiClient? client,
  HttpTransport? transport,
}) => AccountSession(
  store: storage,
  registry: _testRegistry(client: client, transport: transport),
);

/// 测试壳：构造完整组合根，默认用显式测试替身，不在生产代码里兜底。
AppContainer testContainer({
  AccountStorage? storage,
  ApiClient? client,
  Future<List<FavEntry>> Function()? loadEntries,
  SyncUnitRepository? syncRepository,
  TrashRepository? trashRepository,
  StorageSettingsRepository? storageSettings,
  NotificationSettingsRepository? notificationSettings,
  NotificationPermissionGateway? permissionGateway,
  TagRepository? tagRepository,
  DataPrivacyController? dataPrivacyController,
  LinkAddRepository? linkAddRepository,
  Future<SearchOutcome> Function(String keyword)? searchEntries,
  ZhihuContentSource? zhihuContentSource,
  ContentSource? xiaoheiheContentSource,
  HttpTransport? transport,
}) {
  final AccountStorage accountStorage = storage ?? AccountStorage();
  final HttpTransport http = transport ?? const RealHttpTransport();
  final PlatformRegistry registry = _testRegistry(
    client: client,
    transport: http,
  );
  final AccountSession session = AccountSession(
    store: accountStorage,
    registry: registry,
  );
  final Future<List<FavEntry>> Function() loader =
      loadEntries ?? () async => const <FavEntry>[];
  return AppContainer(
    registry: registry,
    session: session,
    trashRepository: trashRepository ?? InMemoryTrashRepository(),
    storageSettings: storageSettings ?? InMemoryStorageSettingsRepository(),
    notificationSettings:
        notificationSettings ?? InMemoryNotificationSettingsRepository(),
    permissionGateway:
        permissionGateway ?? const NoopNotificationPermissionGateway(),
    tagRepository: tagRepository ?? InMemoryTagRepository(),
    dataPrivacyController:
        dataPrivacyController ?? InMemoryDataPrivacyController(),
    syncUnitRepository:
        syncRepository ??
        InMemorySyncUnitRepository(
          credentials: accountStorage,
          adapterProvider: (SyncPlatform platform, String cookie) =>
              defaultAdapterProviderForTest(platform, cookie, http),
        ),
    linkAddRepository: linkAddRepository,
    loadEntries: loader,
    searchEntries:
        searchEntries ??
        (String keyword) async {
          final List<FavEntry> entries = await loader();
          return SearchOutcome(
            entries: entries
                .where((FavEntry entry) => entry.matches(keyword))
                .toList(),
            totalCount: entries.length,
            returnedCount: entries.length,
            truncatedByResultLimit: false,
            truncatedByScanLimit: false,
          );
        },
    zhihuContentSource: zhihuContentSource,
    xiaoheiheContentSource: xiaoheiheContentSource,
  );
}

Widget testStartupGate({
  AccountStorage? storage,
  ApiClient? client,
  Future<List<FavEntry>> Function()? loadEntries,
  SyncUnitRepository? syncRepository,
  TrashRepository? trashRepository,
  StorageSettingsRepository? storageSettings,
  NotificationSettingsRepository? notificationSettings,
  NotificationPermissionGateway? permissionGateway,
  TagRepository? tagRepository,
  DataPrivacyController? dataPrivacyController,
  HttpTransport? transport,
}) {
  return StartupGate(
    container: testContainer(
      storage: storage,
      client: client,
      loadEntries: loadEntries,
      syncRepository: syncRepository,
      trashRepository: trashRepository,
      storageSettings: storageSettings,
      notificationSettings: notificationSettings,
      permissionGateway: permissionGateway,
      tagRepository: tagRepository,
      dataPrivacyController: dataPrivacyController,
      transport: transport,
    ),
  );
}

Widget testHomePage({
  AccountStorage? storage,
  ApiClient? client,
  HttpTransport? transport,
  Future<List<FavEntry>> Function()? loadEntries,
}) {
  return HomePage(
    container: testContainer(
      storage: storage,
      client: client,
      transport: transport,
      loadEntries: loadEntries,
    ),
  );
}

Widget testSettingsPage({
  AccountStorage? storage,
  ApiClient? client,
  required TrashRepository trashRepository,
  required StorageSettingsRepository storageSettings,
  NotificationSettingsRepository? notificationSettings,
  NotificationPermissionGateway? permissionGateway,
  VoidCallback? onLoggedOut,
  V2AccentColor? accentColor,
  ValueChanged<V2AccentColor>? onAccentColorChange,
}) {
  final AppContainer c = testContainer(
    storage: storage,
    client: client,
    trashRepository: trashRepository,
    storageSettings: storageSettings,
    notificationSettings: notificationSettings,
    permissionGateway: permissionGateway,
  );
  return SettingsPage(
    deps: SettingsDeps(
      session: c.session,
      trashRepository: c.trashRepository,
      storageSettings: c.storageSettings,
      tagRepository: c.tagRepository,
      dataPrivacyController: c.dataPrivacyController,
      notificationSettings: c.notificationSettings,
      permissionGateway: c.permissionGateway,
    ),
    onLoggedOut: onLoggedOut,
    accentColor: accentColor,
    onAccentColorChange: onAccentColorChange,
  );
}

Widget testLoginPage({
  required AccountStorage storage,
  required ApiClient client,
  HttpTransport? transport,
  String? initialError,
  bool hadSavedCredential = false,
  VoidCallback? onLoggedIn,
  LoginWebLoginOpener? webLoginOpener,
}) {
  return LoginPage(
    session: testAccountSession(
      storage: storage,
      client: client,
      transport: transport,
    ),
    initialError: initialError,
    hadSavedCredential: hadSavedCredential,
    onLoggedIn: onLoggedIn,
    webLoginOpener: webLoginOpener,
  );
}
