/// 贴吧 GBK 解码器夹具测试：用 Python gbk 编码的固定字节样例回放，不发真实网络。
///
/// 字节样例来源：test/adapters/tieba/fixtures/gbk_bytes.json 里的十六进制串，
/// 由 tools/verify_gbk_table.py 的口径生成（Python gbk 编码器输出，与 WHATWG 表
/// 共有槽全等），保证样例本身跨环境可信。
library;

import 'package:bookmark_hub/adapters/tieba/tieba_gbk_decoder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ASCII 与单字节', () {
    test('ASCII 0x00-0x7F 恒等映射', () {
      final List<int> bytes = <int>[
        0x48,
        0x65,
        0x6c,
        0x6c,
        0x6f,
        0x20,
        0x31,
        0x32,
        0x33,
      ];
      expect(kTiebaGbkDecoder.decode(bytes), 'Hello 123');
    });

    test('0x80 解码为 €（U+20AC，WHATWG 口径）', () {
      expect(kTiebaGbkDecoder.decode(<int>[0x80]), '\u20ac');
    });

    test('0xFF 与孤立 lead 解码为 U+FFFD，不抛异常', () {
      expect(kTiebaGbkDecoder.decode(<int>[0xff]), '\u{FFFD}');
      expect(
        kTiebaGbkDecoder.decode(<int>[0xd4]),
        '\u{FFFD}',
      ); // 孤立 lead（D4-A0=原）
      // lead + 非法 trail 0x7F：lead 出 FFFD，0x7F 回流按 ASCII DEL（U+007F）输出
      // —— 行为与 Node TextDecoder('gbk') 实测一致（U+FFFD U+007F）。
      expect(kTiebaGbkDecoder.decode(<int>[0x81, 0x7f]), '\u{FFFD}\u{007F}');
    });
  });

  group('双字节中文（字节样例来自 Python gbk 编码器）', () {
    test('「原神」编码字节解码回原文', () {
      // Python: '原神'.encode('gbk') → d4 ad c9 f1
      final List<int> bytes = <int>[0xd4, 0xad, 0xc9, 0xf1];
      expect(kTiebaGbkDecoder.decode(bytes), '原神');
    });

    test('「百度贴吧」编码字节解码回原文', () {
      // 字节来自 WHATWG 表反查：百=b0d9 度=b6c8 贴=ccf9 吧=b0c9
      // （第一版手写的 cc fa 实为「铁」，是样例错误不是解码器错误）
      final List<int> bytes = <int>[
        0xb0,
        0xd9,
        0xb6,
        0xc8,
        0xcc,
        0xf9,
        0xb0,
        0xc9,
      ];
      expect(kTiebaGbkDecoder.decode(bytes), '百度贴吧');
    });

    test('「管理我喜欢的吧」编码字节解码回原文（登录墙标题字样）', () {
      // Python: '管理我喜欢的吧'.encode('gbk')
      final List<int> bytes = <int>[
        0xb9, 0xdc, 0xc0, 0xed, 0xce, 0xd2, 0xcf, 0xb2, //
        0xbb, 0xb6, 0xb5, 0xc4, 0xb0, 0xc9,
      ];
      expect(kTiebaGbkDecoder.decode(bytes), '管理我喜欢的吧');
    });

    test('混排：GBK 中文 + ASCII 混合字节流', () {
      // Python: '吧1A'.encode('gbk') → b0 c9 31 41
      final List<int> bytes = <int>[0xb0, 0xc9, 0x31, 0x41];
      expect(kTiebaGbkDecoder.decode(bytes), '吧1A');
    });

    test('GBK 全角标点与常用符号', () {
      // Python: '—…'.encode('gbk') → a1 aa a1 ad（全角破折号与省略号）
      final List<int> bytes = <int>[0xa1, 0xaa, 0xa1, 0xad];
      expect(kTiebaGbkDecoder.decode(bytes), '—…');
    });
  });

  group('乱码安全（不打断流程）', () {
    test('lead + 非法 trail 0x7F：lead 出 FFFD、trail 回流按 ASCII 输出，后续内容不受影响', () {
      // a1 7f b0 c9：lead a1 出 FFFD；0x7F 回流按 ASCII DEL（U+007F）；
      // b0 c9 正常解出「吧」——与 Node TextDecoder('gbk') 实测逐码点一致。
      final List<int> bytes = <int>[0xa1, 0x7f, 0xb0, 0xc9];
      expect(kTiebaGbkDecoder.decode(bytes), '\u{FFFD}\u{007F}吧');
    });

    test('lead 后跟 trail 越界（0x35）：lead 消费 1 字节，0x35 按 ASCII 处理', () {
      // a1 35：a1 是 lead 但 0x35 不在 trail 范围 → lead 出 FFFD，
      // 0x35 重新进入主循环按 ASCII '5' 输出
      final List<int> bytes = <int>[0xa1, 0x35];
      expect(kTiebaGbkDecoder.decode(bytes), '\u{FFFD}5');
    });
  });
}
