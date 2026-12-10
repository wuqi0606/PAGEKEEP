import 'package:bookmark_hub/importers/url_normalizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isSupportedUrl', () {
    test('http / https 可用', () {
      expect(isSupportedUrl('http://example.com'), isTrue);
      expect(isSupportedUrl('https://example.com/a/b'), isTrue);
      expect(isSupportedUrl('  https://example.com  '), isTrue);
    });

    test('其他 scheme 与空值不可用', () {
      expect(isSupportedUrl(''), isFalse);
      expect(isSupportedUrl('chrome://settings'), isFalse);
      expect(isSupportedUrl('edge://favorites'), isFalse);
      expect(isSupportedUrl('javascript:void(0)'), isFalse);
      expect(isSupportedUrl('file:///C:/temp/a.html'), isFalse);
      expect(isSupportedUrl('ftp://example.com'), isFalse);
      expect(isSupportedUrl('example.com'), isFalse);
    });
  });

  group('normalizeUrl', () {
    test('scheme 与域名转小写，去默认端口', () {
      expect(
        normalizeUrl('HTTPS://Example.COM:443/Path'),
        'https://example.com/Path',
      );
      expect(normalizeUrl('http://Example.com:80'), 'http://example.com');
    });

    test('非默认端口保留', () {
      expect(
        normalizeUrl('https://example.com:8443/a'),
        'https://example.com:8443/a',
      );
      expect(
        normalizeUrl('http://example.com:8080'),
        'http://example.com:8080',
      );
    });

    test('根路径的单独斜杠被去掉', () {
      expect(normalizeUrl('https://example.com/'), 'https://example.com');
      expect(normalizeUrl('https://example.com'), 'https://example.com');
      // 非根路径保持原样，不做尾部斜杠合并。
      expect(normalizeUrl('https://example.com/a/'), 'https://example.com/a/');
    });

    test('跟踪参数被剥离', () {
      expect(
        normalizeUrl(
          'https://example.com/a?utm_source=news&utm_medium=mail&fbclid=1&id=7',
        ),
        'https://example.com/a?id=7',
      );
      expect(
        normalizeUrl('https://example.com/a?spm=abc&vd_source=x&keep=1'),
        'https://example.com/a?keep=1',
      );
    });

    test('剩余查询参数按名、值排序', () {
      expect(
        normalizeUrl('https://example.com/s?z=1&a=2&a=1'),
        'https://example.com/s?a=1&a=2&z=1',
      );
      expect(
        normalizeUrl('https://example.com/s?b=2&a=1'),
        'https://example.com/s?a=1&b=2',
      );
    });

    test('无值参数保留', () {
      expect(
        normalizeUrl('https://example.com/s?flag'),
        'https://example.com/s?flag',
      );
    });

    test('fragment 保留在存库 URL 里', () {
      expect(
        normalizeUrl('https://example.com/a#top'),
        'https://example.com/a#top',
      );
    });

    test('不支持的输入抛 FormatException', () {
      expect(() => normalizeUrl(''), throwsFormatException);
      expect(() => normalizeUrl('chrome://settings'), throwsFormatException);
      expect(() => normalizeUrl('ftp://example.com'), throwsFormatException);
      expect(() => normalizeUrl('https://'), throwsFormatException);
    });
  });

  group('dedupeKey', () {
    test('丢弃 fragment，其余与 normalizeUrl 一致', () {
      expect(dedupeKey('https://example.com/a#top'), 'https://example.com/a');
      expect(
        dedupeKey('https://example.com/a#bottom'),
        'https://example.com/a',
      );
      expect(
        normalizeUrl('https://example.com/a#top'),
        'https://example.com/a#top',
      );
    });

    test('跟踪参数与大小写不同的同一页面得到同一个键', () {
      final String keyA = dedupeKey(
        'HTTPS://Example.com/a?utm_source=x&b=2&a=1',
      );
      final String keyB = dedupeKey('https://example.com/a?a=1&b=2');
      expect(keyA, keyB);
    });
  });

  group('nativeIdForUrl', () {
    test('是 16 位小写十六进制', () {
      final String id = nativeIdForUrl('https://example.com/a');
      expect(id, hasLength(16));
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(id), isTrue);
    });

    test('同一页面的不同写法得到同一个 ID', () {
      expect(
        nativeIdForUrl('https://example.com/a?utm_source=x'),
        nativeIdForUrl('https://Example.COM/a'),
      );
    });

    test('不同页面得到不同 ID', () {
      expect(
        nativeIdForUrl('https://example.com/a'),
        isNot(nativeIdForUrl('https://example.com/b')),
      );
    });
  });
}
