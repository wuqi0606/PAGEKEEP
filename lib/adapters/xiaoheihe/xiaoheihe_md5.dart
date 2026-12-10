/// 自包含 MD5 实现（RFC 1321），仅依赖 Dart 标准库。
///
/// 为什么不用 package:crypto：pubspec.yaml 不在本卡写作用域（与 #27 sha1.dart 同一先例）。
/// 实现按 RFC 1321 伪码逐行翻译；正确性由 RFC 1321 官方测试向量与边界长度向量钉死
/// （向量值先用 Node crypto 实测确认后写入测试，本文件不含任何硬编码期望）。
library;

/// 计算 [data]（UTF-8 编码前的码元序列，调用方传 utf8.encode 结果）的 MD5，
/// 返回 32 位小写十六进制字符串。
String md5Hex(List<int> data) {
  final _Md5Engine engine = _Md5Engine()..update(data);
  return engine.finishHex();
}

class _Md5Engine {
  static const List<int> _s = <int>[
    7,
    12,
    17,
    22,
    7,
    12,
    17,
    22,
    7,
    12,
    17,
    22,
    7,
    12,
    17,
    22,
    5,
    9,
    14,
    20,
    5,
    9,
    14,
    20,
    5,
    9,
    14,
    20,
    5,
    9,
    14,
    20,
    4,
    11,
    16,
    23,
    4,
    11,
    16,
    23,
    4,
    11,
    16,
    23,
    4,
    11,
    16,
    23,
    6,
    10,
    15,
    21,
    6,
    10,
    15,
    21,
    6,
    10,
    15,
    21,
    6,
    10,
    15,
    21,
  ];

  static const List<int> _k = <int>[
    0xd76aa478,
    0xe8c7b756,
    0x242070db,
    0xc1bdceee,
    0xf57c0faf,
    0x4787c62a,
    0xa8304613,
    0xfd469501,
    0x698098d8,
    0x8b44f7af,
    0xffff5bb1,
    0x895cd7be,
    0x6b901122,
    0xfd987193,
    0xa679438e,
    0x49b40821,
    0xf61e2562,
    0xc040b340,
    0x265e5a51,
    0xe9b6c7aa,
    0xd62f105d,
    0x02441453,
    0xd8a1e681,
    0xe7d3fbc8,
    0x21e1cde6,
    0xc33707d6,
    0xf4d50d87,
    0x455a14ed,
    0xa9e3e905,
    0xfcefa3f8,
    0x676f02d9,
    0x8d2a4c8a,
    0xfffa3942,
    0x8771f681,
    0x6d9d6122,
    0xfde5380c,
    0xa4beea44,
    0x4bdecfa9,
    0xf6bb4b60,
    0xbebfbc70,
    0x289b7ec6,
    0xeaa127fa,
    0xd4ef3085,
    0x04881d05,
    0xd9d4d039,
    0xe6db99e5,
    0x1fa27cf8,
    0xc4ac5665,
    0xf4292244,
    0x432aff97,
    0xab9423a7,
    0xfc93a039,
    0x655b59c3,
    0x8f0ccc92,
    0xffeff47d,
    0x85845dd1,
    0x6fa87e4f,
    0xfe2ce6e0,
    0xa3014314,
    0x4e0811a1,
    0xf7537e82,
    0xbd3af235,
    0x2ad7d2bb,
    0xeb86d391,
  ];

  int _a = 0x67452301;
  int _b = 0xefcdab89;
  int _c = 0x98badcfe;
  int _d = 0x10325476;
  int _buffered = 0;
  final List<int> _block = List<int>.filled(64, 0);
  int _low = 0;
  int _high = 0;

  void update(List<int> data) {
    int offset = 0;
    int remaining = data.length;
    _low = (_low + (data.length << 3)) & 0xffffffff;
    if (_low < (data.length << 3) & 0xffffffff) {
      _high++;
    }
    _high += data.length >>> 29;
    while (remaining > 0) {
      final int take = remaining < 64 - _buffered ? remaining : 64 - _buffered;
      for (int i = 0; i < take; i++) {
        _block[_buffered + i] = data[offset + i] & 0xff;
      }
      _buffered += take;
      offset += take;
      remaining -= take;
      if (_buffered == 64) {
        _processBlock(_block, 0);
        _buffered = 0;
      }
    }
  }

  String finishHex() {
    // 补位：0x80 + 若干 0x00，使长度 ≡ 56 (mod 64)，再写 8 字节小端位长度。
    final int padLen = _buffered < 56 ? 56 - _buffered : 120 - _buffered;
    final List<int> padding = List<int>.filled(padLen, 0)..[0] = 0x80;
    final List<int> lengthBytes = List<int>.filled(8, 0);
    for (int i = 0; i < 4; i++) {
      lengthBytes[i] = (_low >>> (8 * i)) & 0xff;
      lengthBytes[4 + i] = (_high >>> (8 * i)) & 0xff;
    }
    update(padding);
    update(lengthBytes);

    final StringBuffer out = StringBuffer();
    for (final int word in <int>[_a, _b, _c, _d]) {
      for (int i = 0; i < 4; i++) {
        out.write(
          ((word >>> (8 * i)) & 0xff).toRadixString(16).padLeft(2, '0'),
        );
      }
    }
    return out.toString();
  }

  void _processBlock(List<int> block, int offset) {
    final List<int> m = List<int>.filled(16, 0);
    for (int i = 0; i < 16; i++) {
      m[i] =
          (block[offset + 4 * i] & 0xff) |
          ((block[offset + 4 * i + 1] & 0xff) << 8) |
          ((block[offset + 4 * i + 2] & 0xff) << 16) |
          ((block[offset + 4 * i + 3] & 0xff) << 24);
    }
    int a = _a, b = _b, c = _c, d = _d;
    for (int i = 0; i < 64; i++) {
      int f;
      int g;
      if (i < 16) {
        f = (b & c) | (~b & 0xffffffff & d);
        g = i;
      } else if (i < 32) {
        f = (d & b) | (~d & 0xffffffff & c);
        g = (5 * i + 1) % 16;
      } else if (i < 48) {
        f = b ^ c ^ d;
        g = (3 * i + 5) % 16;
      } else {
        f = c ^ (b | (~d & 0xffffffff));
        g = (7 * i) % 16;
      }
      final int tmp = d;
      d = c;
      c = b;
      final int sum = (a + f + _k[i] + m[g]) & 0xffffffff;
      final int shift = _s[i];
      b =
          (b + ((sum << shift) & 0xffffffff | (sum >>> (32 - shift)))) &
          0xffffffff;
      a = tmp;
    }
    _a = (_a + a) & 0xffffffff;
    _b = (_b + b) & 0xffffffff;
    _c = (_c + c) & 0xffffffff;
    _d = (_d + d) & 0xffffffff;
  }
}
