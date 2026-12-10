import 'package:bookmark_hub/importers/sha1.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('sha1', () {
    test('空串', () {
      expect(sha1Hex(''), 'da39a3ee5e6b4b0d3255bfef95601890afd80709');
    });

    test('abc（标准测试向量）', () {
      expect(sha1Hex('abc'), 'a9993e364706816aba3e25717850c26c9cd0d89d');
    });

    test('The quick brown fox（标准测试向量）', () {
      expect(
        sha1Hex('The quick brown fox jumps over the lazy dog'),
        '2fd4e1c67a2d28fced849ee1bb76e7391b93eb12',
      );
    });

    test('补位边界长度 55 / 56 字节', () {
      // 55 字节正好不触发额外分块，56 字节要补一整个分块，用来验证补位逻辑。
      expect(sha1Hex('a' * 55), 'c1c8bbdc22796e28c0e15163d20899b65621d65a');
      expect(sha1Hex('a' * 56), 'c2db330f6083854c99d4b5bfb6e8f29f201be699');
    });

    test('跨分块长度 64 / 112 / 1000 字节', () {
      expect(sha1Hex('a' * 64), '0098ba824b5c16427bd7a1122a5a442a25ec644d');
      expect(sha1Hex('a' * 112), '689993727ba37386bb032495e9dbdfb4dd1ba744');
      expect(sha1Hex('a' * 1000), '291e9a6c66994949b57ba5e650361e98fc36b1ba');
    });
  });
}
