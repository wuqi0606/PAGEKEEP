/// 小黑盒 Web 端 hkey 请求签名（纯函数，Dart 翻译自 POC 已验证实现）。
///
/// 算法依据与 POC 保持一致：`poc/lib/xhh-sign.mjs`（POC 用公开用户资料接口实测
/// 签名可用，固定输入自检 S30IS57；依据记录见 poc/records/05-xiaoheihe.md 第二节）。
///
/// POC 实测确认的行为细节（写测试前先用 Node 探针钉死）：
/// - 路径归一化：忽略 query、去空段、首尾补 `/`（带 query 与带尾斜杠输出同值）；
/// - `av(str, n)` 的 n 为负数时取字符集前 |n|-1 位（Dart 端改为显式长度，见 [_av]）；
/// - 时间戳 +1 对同一输入输出不变（20 字符截断效应）。
///
/// 自检向量（与 POC 同值）：path=/bbs/app/profile/user/profile、ts=1770287253、
/// nonce=2B81EA33B45BA438DB1E4DFC5375B5D6 → S30IS57。
library;

import 'xiaoheihe_md5.dart';

/// 签名字符集（官方 Web 包固定字符集）。
const String kXhhCharset = 'AB45STUVWZEFGJ6CH01D237IXYPQRKLMN89';

/// 请求公共参数里固定的客户端标识（与 POC signedUrl 一致）。
const Map<String, String> kXhhCommonParams = <String, String>{
  'os_type': 'web',
  'app': 'heybox',
  'client_type': 'web',
  'version': '999.0.4',
  'web_version': '2.5',
  'x_client_type': 'web',
  'x_app': 'heybox_website',
  'x_os_type': 'Windows',
  'device_info': 'Chrome',
  'device_id': '2c2fef8385ccef915e3b3caf94e3aa06',
};

int _vm(int e) => (e & 128) != 0 ? 255 & ((e << 1) ^ 27) : e << 1;
int _qm(int e) => _vm(e) ^ e;
int _dollarM(int e) => _qm(_vm(e));
int _ym(int e) => _dollarM(_qm(_vm(e)));
int _gm(int e) => _ym(e) ^ _dollarM(e) ^ _qm(e);

/// POC 的 Km 变换（前 4 字节做 GF(2^8) 混合替换，**其余字节原样保留**）。
///
/// POC 实测行为：`[e[0], e[1], e[2], e[3]] = t` 是解构赋值，只替换前 4 个元素，
/// 数组其余元素不动再整体返回；hkey 对 md5 后 6 位（6 字节）调用它，
/// 求和是全部 6 字节（本卡开发时曾只返回 4 个变换值算出 98，POC 实测 57）。
List<int> _km(List<int> arr) {
  final List<int> e = arr.toList();
  if (e.length < 4) {
    throw ArgumentError('Km 输入至少 4 字节，实际 ${e.length}');
  }
  final List<int> t = List<int>.filled(4, 0);
  t[0] = _gm(e[0]) ^ _ym(e[1]) ^ _dollarM(e[2]) ^ _qm(e[3]);
  t[1] = _qm(e[0]) ^ _gm(e[1]) ^ _ym(e[2]) ^ _dollarM(e[3]);
  t[2] = _dollarM(e[0]) ^ _qm(e[1]) ^ _gm(e[2]) ^ _ym(e[3]);
  t[3] = _ym(e[0]) ^ _dollarM(e[1]) ^ _qm(e[2]) ^ _gm(e[3]);
  for (int i = 0; i < 4; i++) {
    e[i] = t[i] & 0xff;
  }
  return e;
}

/// 按字符集前 [charsetLen] 位映射 [input] 的每个字符（取码元对长度的余数）。
String _av(String input, int charsetLen) {
  final String cs = kXhhCharset.substring(0, charsetLen);
  return input
      .split('')
      .map((String c) => cs[c.codeUnitAt(0) % cs.length])
      .join();
}

/// 整串按完整字符集映射（POC 的 sv：对 CHARSET.length 取模）。
String _sv(String input) {
  return input
      .split('')
      .map((String c) => kXhhCharset[c.codeUnitAt(0) % kXhhCharset.length])
      .join();
}

/// 路径归一化：忽略 query、去空段、首尾补 `/`。
String normalizeXhhPath(String pathname) {
  final String path = pathname.split('?').first;
  return '/${path.split('/').where((String seg) => seg.isNotEmpty).join('/')}/';
}

/// 计算 hkey（7 字符：5 字符前缀 + 2 位校验数）。
///
/// 纯函数：同一组输入永远得到同一输出（POC 自检口径）。
String xiaoheiheHkey(String pathname, int ts, String nonce) {
  final String norm = normalizeXhhPath(pathname);
  // POC 的 av(ts, -2) 实测语义是字符集前 33 位；av(md5前5位, -4) 是前 31 位。
  final List<String> comps = <String>[
    _av(ts.toString(), 33),
    _sv(norm),
    _sv(nonce),
  ];
  final int maxLen = comps
      .map((String c) => c.length)
      .reduce((int a, int b) => a > b ? a : b);
  final StringBuffer interleaved = StringBuffer();
  for (int k = 0; k < maxLen; k++) {
    for (final String c in comps) {
      if (k < c.length) {
        interleaved.write(c[k]);
      }
    }
  }
  final String md5 = md5Hex(interleaved.toString().substring(0, 20).codeUnits);
  final String prefix = _av(md5.substring(0, 5), 31);
  final int checksum =
      _km(
        md5
            .substring(md5.length - 6)
            .split('')
            .map((String c) => c.codeUnitAt(0))
            .toList(),
      ).fold<int>(0, (int a, int b) => a + b) %
      100;
  return '$prefix${checksum.toString().padLeft(2, '0')}';
}
