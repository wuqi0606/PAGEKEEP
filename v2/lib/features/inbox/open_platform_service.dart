import 'package:bookmarkhub_android/features/inbox/detail_strings.dart';
import 'package:bookmarkhub_android/features/inbox/entry_detail_models.dart';

/// 打开动作执行器：安卓 scheme 优先、失败静默回退浏览器；PC 只有浏览器。
class OpenPlatformService {
  OpenPlatformService({
    required this.entry,
    required this.device,
    required this.onOpenBrowser,
    required this.onOpenScheme,
    required this.onFailed,
  });

  final EntryDetail entry;
  final DevicePlatform device;
  final Future<void> Function(String url) onOpenBrowser;
  final Future<void> Function(String scheme) onOpenScheme;
  final void Function(String message) onFailed;

  Future<void> open(OpenAction action) async {
    switch (action.mode) {
      case OpenMode.browser:
        try {
          await onOpenBrowser(entry.url);
        } catch (_) {
          onFailed(failOpenPlatform);
        }
      case OpenMode.app:
        try {
          await onOpenScheme(entry.scheme);
        } catch (_) {
          if (entry.url.isNotEmpty) {
            // 未装 App：静默回退浏览器，不让用户看到失败。
            try {
              await onOpenBrowser(entry.url);
            } catch (_) {
              onFailed(failOpenPlatform);
            }
          } else {
            onFailed(failOpenPlatformUnsupported);
          }
        }
      case OpenMode.search:
      case OpenMode.hidden:
        return;
    }
  }
}
