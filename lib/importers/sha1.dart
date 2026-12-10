/// 自包含的 SHA-1 实现。
///
/// 书签的 `nativeId` 按 `docs/item.schema.json` 的定义是「规范化 URL 的 SHA-1
/// 前 16 位」。`app/pubspec.yaml` 目前没有直接依赖 `package:crypto`，本卡写作用域
/// 只有 `app/lib/importers/`，不能改 pubspec，所以这里带一份最小实现，避免引入
/// 未声明的传递依赖。
library;

import 'dart:convert';
import 'dart:typed_data';

/// 计算 [input] 的 SHA-1，返回小写十六进制字符串（40 字符）。
String sha1Hex(String input) {
  final List<int> message = utf8.encode(input);
  final int bitLength = message.length * 8;

  // 补位：0x80 + 若干 0，末尾 8 字节存大端位长度，总长补齐到 64 的倍数。
  final int paddedLength = ((message.length + 8) ~/ 64 + 1) * 64;
  final Uint8List padded = Uint8List(paddedLength)
    ..setRange(0, message.length, message);
  padded[message.length] = 0x80;
  final ByteData view = ByteData.sublistView(padded);
  view.setUint32(
    paddedLength - 8,
    (bitLength ~/ 0x100000000) & 0xFFFFFFFF,
    Endian.big,
  );
  view.setUint32(paddedLength - 4, bitLength & 0xFFFFFFFF, Endian.big);

  int h0 = 0x67452301;
  int h1 = 0xEFCDAB89;
  int h2 = 0x98BADCFE;
  int h3 = 0x10325476;
  int h4 = 0xC3D2E1F0;

  final Uint32List words = Uint32List(80);

  for (int chunk = 0; chunk < paddedLength; chunk += 64) {
    for (int i = 0; i < 16; i++) {
      words[i] = view.getUint32(chunk + i * 4, Endian.big);
    }
    for (int i = 16; i < 80; i++) {
      final int w = words[i - 3] ^ words[i - 8] ^ words[i - 14] ^ words[i - 16];
      words[i] = ((w << 1) | (w >> 31)) & 0xFFFFFFFF;
    }

    int a = h0;
    int b = h1;
    int c = h2;
    int d = h3;
    int e = h4;

    for (int i = 0; i < 80; i++) {
      int f;
      int k;
      if (i < 20) {
        f = (b & c) | ((~b & 0xFFFFFFFF) & d);
        k = 0x5A827999;
      } else if (i < 40) {
        f = b ^ c ^ d;
        k = 0x6ED9EBA1;
      } else if (i < 60) {
        f = (b & c) | (b & d) | (c & d);
        k = 0x8F1BBCDC;
      } else {
        f = b ^ c ^ d;
        k = 0xCA62C1D6;
      }
      final int temp =
          (((a << 5) | (a >> 27)) + f + e + k + words[i]) & 0xFFFFFFFF;
      e = d;
      d = c;
      c = ((b << 30) | (b >> 2)) & 0xFFFFFFFF;
      b = a;
      a = temp;
    }

    h0 = (h0 + a) & 0xFFFFFFFF;
    h1 = (h1 + b) & 0xFFFFFFFF;
    h2 = (h2 + c) & 0xFFFFFFFF;
    h3 = (h3 + d) & 0xFFFFFFFF;
    h4 = (h4 + e) & 0xFFFFFFFF;
  }

  final StringBuffer buffer = StringBuffer();
  for (final int h in <int>[h0, h1, h2, h3, h4]) {
    buffer.write(h.toRadixString(16).padLeft(8, '0'));
  }
  return buffer.toString();
}
