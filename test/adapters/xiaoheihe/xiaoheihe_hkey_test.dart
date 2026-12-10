/// hkey 签名与自包含 MD5 的夹具测试。
///
/// 期望值来源（均为先实测后写入，不凭印象）：
/// - MD5：RFC 1321 官方测试向量 + 边界长度向量，先用 Node crypto 实测确认；
/// - hkey：POC 已验证实现（poc/lib/xhh-sign.mjs，#1/#11 真实请求通过）逐输入
///   实测输出，含固定输入自检 S30IS57 与跨实现向量。
library;

import 'package:bookmark_hub/adapters/xiaoheihe/xiaoheihe_hkey.dart';
import 'package:bookmark_hub/adapters/xiaoheihe/xiaoheihe_md5.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MD5（RFC 1321 官方向量）', () {
    test('七个官方测试向量', () {
      expect(md5Hex(''.codeUnits), 'd41d8cd98f00b204e9800998ecf8427e');
      expect(md5Hex('a'.codeUnits), '0cc175b9c0f1b6a831c399e269772661');
      expect(md5Hex('abc'.codeUnits), '900150983cd24fb0d6963f7d28e17f72');
      expect(
        md5Hex('message digest'.codeUnits),
        'f96b697d7cb7938d525a2f31aaf161d0',
      );
      expect(
        md5Hex('abcdefghijklmnopqrstuvwxyz'.codeUnits),
        'c3fcd3d76192e4007dfb496cca67e13b',
      );
      expect(
        md5Hex(
          'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789'
              .codeUnits,
        ),
        'd174ab98d277d9f5a5611c2c9f419d9f',
      );
      expect(
        md5Hex(
          '12345678901234567890123456789012345678901234567890123456789012345678901234567890'
              .codeUnits,
        ),
        '57edf4a22be3c955ac49da2e2107b67a',
      );
    });

    test('边界长度 55/56/63/64/1000 字节（补位路径覆盖）', () {
      final String x55 = 'x' * 55;
      expect(md5Hex(x55.codeUnits), '04364420e25c512fd958a70738aa8f72');
      expect(md5Hex(('x' * 56).codeUnits), '668a72d5ba17f08e62dabcafad6db14b');
      expect(md5Hex(('x' * 63).codeUnits), '7dc2ca208106a2f703567bdff99d8981');
      expect(md5Hex(('x' * 64).codeUnits), 'c1bb4f81d892b2d57947682aeb252456');
      expect(
        md5Hex(('x' * 1000).codeUnits),
        '398533d48111e9f664b1f64cb10c4b63',
      );
    });
  });

  group('hkey（与 POC 实现逐输入比对）', () {
    test('固定输入自检：POC 同值 S30IS57（poc/records/05-xiaoheihe.md 第二节）', () {
      expect(
        xiaoheiheHkey(
          '/bbs/app/profile/user/profile',
          1770287253,
          '2B81EA33B45BA438DB1E4DFC5375B5D6',
        ),
        'S30IS57',
      );
    });

    test('跨实现向量：不同路径、不同时间、不同 nonce（Node POC 实测输出）', () {
      expect(
        xiaoheiheHkey(
          '/bbs/app/link/favour',
          1800000000,
          '0123456789ABCDEF0123456789ABCDEF',
        ),
        '7YSPP17',
      );
      expect(
        xiaoheiheHkey('/', 1770287253, 'FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF'),
        '3VDXY27',
      );
    });

    test('路径归一化：带 query 与带尾斜杠与裸路径同值（POC 实测行为）', () {
      const int ts = 1770287253;
      const String nonce = '2B81EA33B45BA438DB1E4DFC5375B5D6';
      final String bare = xiaoheiheHkey(
        '/bbs/app/profile/user/profile',
        ts,
        nonce,
      );
      expect(
        xiaoheiheHkey(
          '/bbs/app/profile/user/profile?userid=90000001',
          ts,
          nonce,
        ),
        bare,
      );
      expect(xiaoheiheHkey('/bbs/app/profile/user/profile/', ts, nonce), bare);
    });

    test('纯函数性：同一输入重复调用输出一致；时间戳 +1 输出不变（20 字符截断效应）', () {
      const String nonce = '2B81EA33B45BA438DB1E4DFC5375B5D6';
      final String first = xiaoheiheHkey(
        '/bbs/app/profile/user/profile',
        1770287253,
        nonce,
      );
      expect(
        xiaoheiheHkey('/bbs/app/profile/user/profile', 1770287253, nonce),
        first,
      );
      expect(
        xiaoheiheHkey('/bbs/app/profile/user/profile', 1770287254, nonce),
        first,
      );
    });

    test('normalizeXhhPath：去空段、首尾补斜杠、去 query', () {
      expect(
        normalizeXhhPath('/bbs/app/profile/user/profile'),
        '/bbs/app/profile/user/profile/',
      );
      expect(normalizeXhhPath('/a//b/'), '/a/b/');
      expect(normalizeXhhPath('/p?x=1'), '/p/');
      expect(normalizeXhhPath('/'), '//');
    });
  });
}
