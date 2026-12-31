import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// 小黑盒 Web 接口的 `hkey` 签名与随机 `nonce`。
///
/// 口径对照 better-XiaoHeiHe `src/content/api-signing.js`：
/// - 归一化路径前后各带 `/`；
/// - 参与计算的随机串为当前秒级时间 `timestamp + 1`（请求参数 `_time` 仍为 `timestamp`）；
/// - 三段分别映射到字符表后按字符交错，取前 20 个字符做 MD5；
/// - 前 5 位摘要映射为 5 位前缀，后 6 位摘要混合后对 100 取余补成 2 位校验码。
class XiaoheiheSigner {
  const XiaoheiheSigner._();

  static const String _alphabet = 'AB45STUVWZEFGJ6CH01D237IXYPQRKLMN89';
  static final Random _random = Random.secure();

  /// 生成 32 位十六进制大写随机串。
  static String randomNonce() {
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < 16; i++) {
      buffer.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString().toUpperCase();
  }

  /// 计算 `hkey`。`path` 可带查询串，会被忽略。
  static String hkey({
    required String path,
    required int timestamp,
    required String nonce,
  }) {
    final String normalizedPath =
        '/${path.split('?').first.split('/').where((String s) => s.isNotEmpty).join('/')}/';
    final List<String> parts = <String>[
      _mapByAlphabet('${timestamp + 1}', _alphabet.length - 2),
      _mapByAlphabet(normalizedPath, _alphabet.length),
      _mapByAlphabet(nonce, _alphabet.length),
    ];
    final int maxLength = parts
        .map((String s) => s.length)
        .reduce((int a, int b) => a > b ? a : b);
    final StringBuffer seed = StringBuffer();
    for (int i = 0; i < maxLength; i++) {
      for (final String part in parts) {
        if (i < part.length) seed.write(part[i]);
      }
    }
    final String digest = md5
        .convert(utf8.encode(seed.toString().substring(0, 20)))
        .toString();
    final int checksum =
        _mixColumns(
          digest.substring(digest.length - 6).codeUnits.toList(growable: false),
        ).fold<int>(0, (int sum, int value) => sum + value) %
        100;
    return '${_mapByAlphabet(digest.substring(0, 5), _alphabet.length - 4)}'
        '${checksum.toString().padLeft(2, '0')}';
  }

  static String _mapByAlphabet(String input, int take) {
    final String chars = _alphabet.substring(0, take);
    return input
        .split('')
        .map((String char) => chars[char.codeUnitAt(0) % chars.length])
        .join();
  }

  static int _shift(int value) {
    final int v = value & 0xff;
    return (v & 0x80) != 0 ? ((v << 1) ^ 0x1b) & 0xff : (v << 1) & 0xff;
  }

  static int _mix(int value) => _shift(value) ^ value;

  static int _mix2(int value) => _mix(_shift(value));

  static int _mix3(int value) => _mix2(_mix(_shift(value)));

  static int _mix4(int value) => _mix3(value) ^ _mix2(value) ^ _mix(value);

  static List<int> _mixColumns(List<int> codes) {
    final int a =
        _mix4(codes[0]) ^ _mix3(codes[1]) ^ _mix2(codes[2]) ^ _mix(codes[3]);
    final int b =
        _mix(codes[0]) ^ _mix4(codes[1]) ^ _mix3(codes[2]) ^ _mix2(codes[3]);
    final int c =
        _mix2(codes[0]) ^ _mix(codes[1]) ^ _mix4(codes[2]) ^ _mix3(codes[3]);
    final int d =
        _mix3(codes[0]) ^ _mix2(codes[1]) ^ _mix(codes[2]) ^ _mix4(codes[3]);
    return <int>[a, b, c, d, ...codes.sublist(4)];
  }
}
