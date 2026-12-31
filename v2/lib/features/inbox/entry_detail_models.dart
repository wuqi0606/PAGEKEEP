import 'package:bookmarkhub_android/features/inbox/detail_strings.dart';

// ── 数据模型 ───────────────────────────────────────────────────────

enum DevicePlatform { pc, android }

class DetailSyncUnit {
  const DetailSyncUnit({
    required this.name,
    this.lastSync = '',
    this.failed = false,
    this.itemCount = 0,
  });

  final String name;
  final String lastSync;
  final bool failed;
  final int itemCount;
}

class EntryDetail {
  const EntryDetail({
    required this.title,
    required this.platform,
    this.titleMissing = false,
    this.rowId = '',
    this.author = '',
    this.summary = '',
    this.coverUrl,
    this.tags = const <String>[],
    this.note = '',
    this.collectedAt,
    this.timeUnknown = false,
    this.sourceFolder = '',
    this.url = '',
    this.scheme = '',
    this.gone = false,
    this.commentsAvailable = false,
    this.commentsFailed = false,
    this.syncUnits = const <DetailSyncUnit>[],
  });

  final String title;
  final String platform;

  /// 标题是不是我们补的（占位或猜的），由 `extra.titleMissing` 推出
  /// （#231 §5.2 第二根线：从 [FavEntry] 传下来）。为真时标题下带「标题待补」。
  final bool titleMissing;

  /// `items` 表那一行的主键。**改标题要靠它定位到行**；为空表示这条没有
  /// 库行（从 API 直读），此时不提供改标题入口——**不拼假 id 去写库**。
  final String rowId;
  final String author;
  final String summary;
  final String? coverUrl;
  final List<String> tags;
  final String note;
  final DateTime? collectedAt;
  final bool timeUnknown;
  final String sourceFolder;
  final String url;
  final String scheme;
  final bool gone;

  /// 当前版本评论接口未接入：默认 false → 评论 tab 不出现。
  final bool commentsAvailable;
  final bool commentsFailed;
  final List<DetailSyncUnit> syncUnits;

  bool get hasLink => url.isNotEmpty || scheme.isNotEmpty;
}

// ── 「在原平台打开」的可用性判定（PC / 安卓分端）──────────────────

enum OpenMode { browser, app, search, hidden }

class OpenAction {
  const OpenAction({
    required this.mode,
    this.enabled = true,
    this.label = '',
    this.note,
  });

  final OpenMode mode;
  final bool enabled;
  final String label;
  final String? note;

  bool get visible => mode != OpenMode.hidden;
}

OpenAction resolveOpenAction(
  EntryDetail entry,
  DevicePlatform device, {
  bool offline = false,
  bool appInstalled = true,
}) {
  if (entry.gone) {
    return const OpenAction(
      mode: OpenMode.search,
      label: detailOpenSearch,
      note: detailOpenSearchNote,
    );
  }
  final bool hasUrl = entry.url.isNotEmpty;
  final bool hasScheme = entry.scheme.isNotEmpty;
  if (!hasUrl && !hasScheme) {
    return const OpenAction(mode: OpenMode.hidden, note: detailNoLink);
  }
  if (device == DevicePlatform.android && hasScheme) {
    if (offline && !appInstalled) {
      return const OpenAction(
        mode: OpenMode.app,
        enabled: false,
        label: btnOpenPlatform,
        note: offlineOpenPlatform,
      );
    }
    if (!appInstalled && !hasUrl) {
      return const OpenAction(
        mode: OpenMode.app,
        enabled: false,
        label: btnOpenPlatform,
        note: failOpenPlatformUnsupported,
      );
    }
    return const OpenAction(mode: OpenMode.app, label: btnOpenPlatform);
  }
  // PC 只有浏览器一条路；安卓无 scheme 或 PC 有 scheme 都降到浏览器。
  if (!hasUrl) {
    return const OpenAction(
      mode: OpenMode.browser,
      enabled: false,
      label: btnOpenPlatform,
      note: failOpenPlatformUnsupported,
    );
  }
  return const OpenAction(
    mode: OpenMode.browser,
    label: btnOpenInBrowser,
    note: detailBrowserNote,
  );
}
