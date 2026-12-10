/// GBK 解码器：按 WHATWG Encoding 规范的 GBK 表把字节流解码为字符串。
///
/// 行为与浏览器解码 GBK 网页一致（表来源与核对口径见 tieba_gbk_table.dart 头注释）：
/// - 0x00–0x7F：恒等映射；
/// - 0x80：U+20AC（€）——WHATWG 单字节特殊处理（Python 严格 gbk 对此报错，属已知实现差异）；
/// - 0x81–0xFE：lead 字节，与下一字节组成双字节查 [kTiebaGbkTable]；
/// - 0xFF、孤立 lead、trail 越界：U+FFFD（替换字符），与浏览器一致。
///
/// 规范算法（WHATWG「gbk/gb18030 decoder」双字节分支）：
///   lead 0x81–0xFE 且 trail 在 0x40–0xFE（排除 0x7F）时，
///   pointer = (lead-0x81)*190 + (trail<0x7F ? trail-0x40 : trail-0x41)，
///   查 gb18030 索引；不在范围或索引未命中 → error → U+FFFD。
library;

import 'tieba_gbk_table.dart';

/// GBK 解码器（无状态，可全局复用）。
const TiebaGbkDecoder kTiebaGbkDecoder = TiebaGbkDecoder();

/// GBK 解码器。
class TiebaGbkDecoder {
  /// 创建解码器。
  const TiebaGbkDecoder();

  /// 把 [bytes] 按 GBK 解码为字符串。
  String decode(List<int> bytes) {
    final StringBuffer out = StringBuffer();
    final int n = bytes.length;
    int i = 0;
    while (i < n) {
      final int b = bytes[i];
      if (b <= 0x7f) {
        out.writeCharCode(b);
        i++;
        continue;
      }
      if (b == 0x80) {
        out.writeCharCode(0x20ac);
        i++;
        continue;
      }
      if (b >= 0x81 && b <= 0xfe) {
        final int trail = i + 1 < n ? bytes[i + 1] : -1;
        if (trail < 0x40 || trail > 0xfe || trail == 0x7f) {
          // 非法/缺失 trail：lead 出 U+FFFD，trail 回流重新进入主循环
          // （与 WHATWG 及 Node TextDecoder('gbk') 实测一致：
          //   a1 7f → U+FFFD,U+007F；a1 35 41 → U+FFFD,'5','A'；孤立 lead → U+FFFD）。
          out.writeCharCode(0xfffd);
          i++;
          continue;
        }
        out.writeCharCode(_decodePair(b, trail));
        i += 2;
        continue;
      }
      // 0xFF：替换字符
      out.writeCharCode(0xfffd);
      i++;
    }
    return out.toString();
  }

  /// 双字节解码：合法范围查表；范围外返回 U+FFFD。
  int _decodePair(int lead, int trail) {
    if (trail < 0x40 || trail > 0xfe || trail == 0x7f) {
      return 0xfffd;
    }
    final int slot =
        (lead - 0x81) * 190 + (trail < 0x7f ? trail - 0x40 : trail - 0x41);
    final int cp = kTiebaGbkTable.codeUnitAt(slot);
    return cp == 0 ? 0xfffd : cp;
  }
}
