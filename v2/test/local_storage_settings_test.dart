import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:bookmarkhub_android/data/settings/local_storage_settings_repository.dart';
import 'package:path/path.dart' as p;

void main() {
  test('重新检测按数据库所在目录检查，文件已存在时不报 PathExistsException', () async {
    final Directory dir = await Directory.systemTemp.createTemp('bh-storage-');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final File db = File(p.join(dir.path, 'bookmarkhub.db'));
    await db.writeAsString('existing');

    final LocalStorageSettingsRepository repo = LocalStorageSettingsRepository(
      db.path,
    );

    expect(repo.currentPath, dir.path);
    final detection = await repo.redetect();
    expect(detection.ok, isTrue, reason: detection.reason);
    expect(repo.readonly, isFalse);
    expect(repo.lastCheckedAt, isNotNull);
  });
}
