/// 封面缩略图测试（#85 M11）：CmpItemCard / CmpDetail 三态——有图、无图、
/// 加载失败回退占位。
///
/// 不依赖真实网络：每个用例把 [HttpOverrides.global] 换成本文件的假
/// HttpClient（URL 含 `ok` 返回 200 + 1×1 PNG，含 `fail` 返回 500），覆盖
/// Image.network 的真实加载路径。两个注意点：
/// 1. Image 解码在假时钟里推不动，成功态先用 [precacheTestImage]（内部走
///    runAsync 真实事件循环）把图解码进 imageCache，再挂组件。
/// 2. NetworkImage 的 HttpClient 是进程内静态单例：一旦被创建就会一直复用，
///    所以假客户端按 URL 路由成功/失败，而不是每个用例换 override。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bookmark_hub/ui/cmp_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// 1×1 透明 PNG（解码后能画出第一帧）。
final Uint8List _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
  'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

Widget _host(Widget child) => MaterialApp(
  theme: buildCmpLightTheme(),
  home: Scaffold(body: child),
);

/// 共用假网络层（进程内 NetworkImage 复用同一 HttpClient）。
final _FakeHttpOverrides _fakeNetwork = _FakeHttpOverrides();

void main() {
  HttpOverrides? previous;

  setUp(() {
    previous = HttpOverrides.current;
    HttpOverrides.global = _fakeNetwork;
  });

  tearDown(() {
    HttpOverrides.global = previous!;
  });

  group('CmpItemCard 封面缩略图（M11）', () {
    testWidgets('无封面 / 空串 / 非 http 地址：渲染占位块，不建 Image', (
      WidgetTester tester,
    ) async {
      for (final String? url in <String?>[null, '', '   ', 'not-a-url']) {
        await tester.pumpWidget(
          _host(CmpItemCard(title: 't', metaText: 'm', coverUrl: url)),
        );
        expect(find.byType(Image), findsNothing, reason: 'URL=$url 不应建 Image');
        expect(
          find.byIcon(Icons.image_outlined),
          findsOneWidget,
          reason: 'URL=$url 应显示占位块',
        );
      }
    });

    testWidgets('有封面：渲染 Image.network，加载成功后占位块消失', (WidgetTester tester) async {
      const String url = 'https://i0.hdslb.com/bfs/archive/ok1.png';
      await precacheTestImage(const NetworkImage(url));

      await tester.pumpWidget(
        _host(CmpItemCard(title: 't', metaText: 'm', coverUrl: url)),
      );
      final Image image = tester.widget<Image>(find.byType(Image));
      expect(image.image, isA<NetworkImage>());
      expect((image.image as NetworkImage).url, url);

      await tester.pumpAndSettle();

      expect(
        _fakeNetwork.requests,
        greaterThan(0),
        reason: '图片应经假 HttpClient 加载',
      );
      expect(find.byType(Image), findsOneWidget);
      expect(
        find.byIcon(Icons.image_outlined),
        findsNothing,
        reason: '加载成功后应显示图片而不是占位块',
      );
    });

    testWidgets('加载失败：回退占位块', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CmpItemCard(
            title: 't',
            metaText: 'm',
            coverUrl: 'https://i0.hdslb.com/bfs/archive/fail1.png',
          ),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();

      expect(
        find.byIcon(Icons.image_outlined),
        findsOneWidget,
        reason: '加载失败应回退占位块',
      );
    });
  });

  group('CmpDetail 封面缩略图（M11）', () {
    testWidgets('无封面：占位块；有封面：Image.network 且 URL 正确', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CmpDetail(title: '详情')));
      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);

      const String url = 'https://i0.hdslb.com/bfs/archive/ok2.png';
      await tester.pumpWidget(
        _host(const CmpDetail(title: '详情', coverUrl: url)),
      );
      final Image image = tester.widget<Image>(find.byType(Image));
      expect(image.image, isA<NetworkImage>());
      expect((image.image as NetworkImage).url, url);
    });

    testWidgets('加载失败：回退占位块', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          const CmpDetail(
            title: '详情',
            coverUrl: 'https://i0.hdslb.com/bfs/archive/fail2.png',
          ),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();

      expect(
        find.byIcon(Icons.image_outlined),
        findsOneWidget,
        reason: '加载失败应回退占位块',
      );
    });
  });
}

/// 假网络层：URL 含 `fail` 返回 500，其余（含 `ok`）返回 200 + 1×1 PNG。
class _FakeHttpOverrides extends HttpOverrides {
  /// 假客户端被请求的次数（断言确实走了假网络层）。
  int requests = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _FakeHttpClient(this, _tinyPng);
}

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this._overrides, this._png);

  final _FakeHttpOverrides _overrides;
  final Uint8List _png;

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    _overrides.requests++;
    final bool fail = url.path.contains('fail');
    return _FakeHttpRequest(
      statusCode: fail ? HttpStatus.internalServerError : HttpStatus.ok,
      bytes: fail ? Uint8List(0) : _png,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpRequest implements HttpClientRequest {
  _FakeHttpRequest({required this.statusCode, required this.bytes});

  final int statusCode;
  final Uint8List bytes;

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  Future<HttpClientResponse> close() async =>
      _FakeHttpResponse(statusCode, bytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpResponse implements HttpClientResponse {
  _FakeHttpResponse(this.statusCode, this._bytes);

  @override
  final int statusCode;

  final Uint8List _bytes;

  @override
  int get contentLength => _bytes.length;

  @override
  String get reasonPhrase => statusCode == HttpStatus.ok ? 'OK' : 'Error';

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.decompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(_bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  Future<E> drain<E>([E? futureValue]) async => futureValue as E;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
