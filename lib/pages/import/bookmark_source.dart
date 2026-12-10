/// 书签来源：检测本机浏览器书签文件、读取用户选择的文件。
///
/// 页面不直接碰 `dart:io`，只依赖 [ImportSource] 接口；桌面默认实现见
/// [DesktopBookmarkSource]（Chrome / Edge 的 `User Data` 目录）。
///
/// 桌面端默认实现没有接入系统文件选择框（那需要宿主/路由卡注入平台
/// picker），[DesktopBookmarkSource.pickFile] 返回 `null`，表示用户没选文件；
/// 接入方式见本目录 README。
library;

import 'dart:io';

import 'package:bookmark_hub/importers/bookmarks_importer.dart';

/// 浏览器类型（P-16 卡片的标题 key 由它决定）。
enum BookmarkBrowser {
  /// Chrome。
  chrome('guide.bookmark_source_chrome'),

  /// Edge。
  edge('guide.bookmark_source_edge');

  const BookmarkBrowser(this.titleKey);

  /// 卡片标题的文案 key。
  final String titleKey;
}

/// 一个可导入的来源（一个浏览器的全部书签文件，或用户选的单个文件）。
class BookmarkSourceCandidate {
  /// 创建候选来源。
  const BookmarkSourceCandidate({
    required this.browser,
    required this.files,
    required this.entryCount,
    required this.folderCount,
  });

  /// 浏览器类型。
  final BookmarkBrowser browser;

  /// 该来源包含的文件路径（Chrome 可能有 Default + Profile 1 两个）。
  final List<String> files;

  /// 解析出的条目数（检测阶段只用于展示）。
  final int entryCount;

  /// 解析出的文件夹数（检测阶段只用于展示）。
  final int folderCount;

  /// 卡片副标题：文件数 / 文件夹数（`guide.bookmark_detected`）。
  String get titleKey => browser.titleKey;
}

/// 用户选中的书签文件内容。
class BookmarkFilePayload {
  /// 创建载荷。
  const BookmarkFilePayload({
    required this.content,
    required this.format,
    this.path,
  });

  /// 文件路径（拖拽/选择时给出；粘贴内容为空时页面只展示格式）。
  final String? path;

  /// 原始内容（Chromium JSON 或 Netscape HTML）。
  final String content;

  /// 识别出的格式。
  final BookmarkFormat format;
}

/// 书签来源接口：页面只依赖这三个方法。
abstract class ImportSource {
  /// 检测本机浏览器书签（桌面端）；没有检测到返回空列表。
  Future<List<BookmarkSourceCandidate>> detect();

  /// 让用户选一个书签文件；用户取消返回 `null`。
  Future<BookmarkFilePayload?> pickFile();

  /// 按路径读取文件（拖拽落点/宿主 picker 共用）。
  Future<BookmarkFilePayload> readPath(String path);
}

/// 桌面端默认实现：读 Chrome / Edge 的 `User Data` 目录。
///
/// 安卓端不自动检测（避免把状态栏/缓存里的 HTML 误当成书签文件），
/// 只提供手动选文件。检测失败（文件不存在、JSON 损坏）时跳过该文件，
/// 不抛出、不影响其它来源。
class DesktopBookmarkSource implements ImportSource {
  /// 创建桌面来源。
  const DesktopBookmarkSource();

  /// 只出现在 User Data 根目录下的文件。
  static const String _defaultProfile = 'Default';

  @override
  Future<List<BookmarkSourceCandidate>> detect() async {
    if (Platform.isAndroid) {
      return const <BookmarkSourceCandidate>[];
    }
    final List<BookmarkSourceCandidate> candidates =
        <BookmarkSourceCandidate>[];
    for (final BookmarkBrowser browser in BookmarkBrowser.values) {
      final String? root = _userDataRoot(browser);
      if (root == null) {
        continue;
      }
      final List<String> files = _bookmarkFilesUnder(root);
      if (files.isEmpty) {
        continue;
      }
      int entries = 0;
      int folders = 0;
      final List<String> readable = <String>[];
      for (final String path in files) {
        try {
          final String content = await File(path).readAsString();
          final BookmarkParseResult result = BookmarkImporter.parse(content);
          entries += result.entries.length;
          folders += result.folderCount;
          readable.add(path);
        } on Exception {
          // 单个文件坏了就跳过，检测结果只展示能读的。
        }
      }
      if (readable.isEmpty) {
        continue;
      }
      candidates.add(
        BookmarkSourceCandidate(
          browser: browser,
          files: readable,
          entryCount: entries,
          folderCount: folders,
        ),
      );
    }
    return candidates;
  }

  @override
  Future<BookmarkFilePayload?> pickFile() async {
    // 系统文件选择框由宿主注入（路由卡接平台 picker）；本卡不引入插件。
    return null;
  }

  @override
  Future<BookmarkFilePayload> readPath(String path) async {
    final String content = await File(path).readAsString();
    return BookmarkFilePayload(
      path: path,
      content: content,
      format: BookmarkImporter.detectFormat(content),
    );
  }

  /// 某个浏览器 User Data 目录。
  String? _userDataRoot(BookmarkBrowser browser) {
    final Map<String, String> env = Platform.environment;
    final String? home = env['HOME'] ?? env['USERPROFILE'];
    if (Platform.isWindows) {
      final String? local = env['LOCALAPPDATA'];
      if (local == null || local.isEmpty) {
        return null;
      }
      final String relative = switch (browser) {
        BookmarkBrowser.chrome => 'Google/Chrome/User Data',
        BookmarkBrowser.edge => 'Microsoft/Edge/User Data',
      };
      return _join(local, relative);
    }
    if (Platform.isMacOS) {
      if (home == null || home.isEmpty) {
        return null;
      }
      final String relative = switch (browser) {
        BookmarkBrowser.chrome => 'Library/Application Support/Google/Chrome',
        BookmarkBrowser.edge => 'Library/Application Support/Microsoft Edge',
      };
      return _join(home, relative);
    }
    if (home == null || home.isEmpty) {
      return null;
    }
    final String relative = switch (browser) {
      BookmarkBrowser.chrome => '.config/google-chrome',
      BookmarkBrowser.edge => '.config/microsoft-edge',
    };
    return _join(home, relative);
  }

  /// `User Data` 下所有 Bookmarks 文件：Default + Profile N。
  List<String> _bookmarkFilesUnder(String root) {
    final Directory dir = Directory(root);
    if (!dir.existsSync()) {
      return const <String>[];
    }
    final List<String> files = <String>[];
    final String defaultFile = _join(_join(root, _defaultProfile), 'Bookmarks');
    if (File(defaultFile).existsSync()) {
      files.add(defaultFile);
    }
    for (final FileSystemEntity entity in dir.listSync()) {
      if (entity is! Directory) {
        continue;
      }
      final String name = entity.uri.pathSegments.lastWhere(
        (String segment) => segment.isNotEmpty,
        orElse: () => '',
      );
      if (!name.startsWith('Profile ')) {
        continue;
      }
      final String candidate = _join(entity.path, 'Bookmarks');
      if (File(candidate).existsSync()) {
        files.add(candidate);
      }
    }
    files.sort();
    return files;
  }

  static String _join(String base, String relative) =>
      '$base${Platform.pathSeparator}${relative.replaceAll('/', Platform.pathSeparator)}';
}
