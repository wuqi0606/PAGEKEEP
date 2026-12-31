import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pagekeep/data/db/database.dart';
import 'package:pagekeep/domain/platform/platform.dart';

/// 一次性的旧版本地数据迁移：把旧标识下的数据搬到「藏页 PAGEKEEP」的新位置。
///
/// 这是仓库里唯一保留旧标识字符串的地方，仅用于迁移；正常读写路径只使用新标识。
const String legacyCompanyName = 'com.bookmarkhub';
const String legacyProductName = 'BookmarkHub';
const String legacyLibraryFileName = 'bookmarkhub.db';
const String _legacyKeyPrefix = 'bh_';

/// 启动早期调用：必须在创建 `AccountStorage` 与打开默认数据库之前执行。
Future<void> migrateLegacyData() async {
  if (Platform.isWindows) {
    await _migrateWindowsAppData();
  }
  await _migrateSecureStorageKeys();
  await _migrateSharedPreferenceKeys();
}

Future<void> _migrateWindowsAppData() async {
  final String? appData = Platform.environment['APPDATA'];
  if (appData == null || appData.isEmpty) return;
  final Directory newDir = await getApplicationSupportDirectory();
  final Directory oldDir = Directory(
    p.join(appData, legacyCompanyName, legacyProductName),
  );
  if (!await oldDir.exists()) return;
  final File newDb = File(p.join(newDir.path, libraryFileName));
  if (await newDb.exists()) return;
  await newDir.create(recursive: true);
  await _copyDirectory(oldDir, newDir, isRoot: true);
}

Future<void> _copyDirectory(
  Directory source,
  Directory target, {
  required bool isRoot,
}) async {
  await target.create(recursive: true);
  await for (final FileSystemEntity entity in source.list(followLinks: false)) {
    final String name = p.basename(entity.path);
    if (entity is Directory) {
      await _copyDirectory(
        entity,
        Directory(p.join(target.path, name)),
        isRoot: false,
      );
    } else if (entity is File) {
      final String targetName = isRoot ? _migratedFileName(name) : name;
      final File destination = File(p.join(target.path, targetName));
      if (!await destination.exists()) {
        await entity.copy(destination.path);
      }
    }
  }
}

String _migratedFileName(String name) {
  if (name == legacyLibraryFileName) return libraryFileName;
  if (name == '$legacyLibraryFileName-wal') return '$libraryFileName-wal';
  if (name == '$legacyLibraryFileName-shm') return '$libraryFileName-shm';
  return name;
}

Future<void> _migrateSecureStorageKeys() async {
  const FlutterSecureStorage store = FlutterSecureStorage();
  final List<String> platforms = <String>[
    platformBilibili,
    platformZhihu,
    platformXiaoheihe,
    platformXiaohongshu,
  ];
  for (final String platform in platforms) {
    final String cookieKey = platform == platformBilibili
        ? 'pagekeep_cookie'
        : 'pagekeep_cookie_$platform';
    final String nameKey = platform == platformBilibili
        ? 'pagekeep_display_name'
        : 'pagekeep_display_name_$platform';
    await _moveSecureKey(
      store,
      '${_legacyKeyPrefix}cookie'
      '${platform == platformBilibili ? '' : '_$platform'}',
      cookieKey,
    );
    await _moveSecureKey(
      store,
      '${_legacyKeyPrefix}display_name'
      '${platform == platformBilibili ? '' : '_$platform'}',
      nameKey,
    );
    await _moveSecureKey(
      store,
      '${_legacyKeyPrefix}avatar_$platform',
      'pagekeep_avatar_$platform',
    );
    await _moveSecureKey(
      store,
      '${_legacyKeyPrefix}profile_url_$platform',
      'pagekeep_profile_url_$platform',
    );
  }
}

Future<void> _moveSecureKey(
  FlutterSecureStorage store,
  String oldKey,
  String newKey,
) async {
  final String? value = await store.read(key: oldKey);
  if (value == null || value.isEmpty) return;
  final String? current = await store.read(key: newKey);
  if (current == null || current.isEmpty) {
    await store.write(key: newKey, value: value);
  }
  await store.delete(key: oldKey);
}

Future<void> _migrateSharedPreferenceKeys() async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await _movePref(
    prefs,
    '${_legacyKeyPrefix}theme_accent',
    'pagekeep_theme_accent',
  );
  await _movePref(
    prefs,
    '${_legacyKeyPrefix}theme_mode',
    'pagekeep_theme_mode',
  );
}

Future<void> _movePref(
  SharedPreferences prefs,
  String oldKey,
  String newKey,
) async {
  final String? value = prefs.getString(oldKey);
  if (value == null || value.isEmpty) return;
  if (!prefs.containsKey(newKey)) {
    await prefs.setString(newKey, value);
  }
  await prefs.remove(oldKey);
}
