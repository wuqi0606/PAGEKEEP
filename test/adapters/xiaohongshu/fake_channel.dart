/// 测试用的假 WebView 通道：回放固定脚本返回值，不开真实页面。
library;

import 'package:bookmark_hub/adapters/xiaohongshu/xiaohongshu_webview_channel.dart';

/// 按「第 N 次 evaluateJavascript」回放返回值的假通道。
class FakeXhsWebViewChannel implements XhsWebViewChannel {
  /// [scriptReturns] 依次作为每次 evaluateJavascript 的返回；超出手数时回放最后一条。
  FakeXhsWebViewChannel(this.scriptReturns, {this.throwOnOpen = false});

  /// 每次执行脚本要返回的字符串。
  final List<String> scriptReturns;

  /// true 时 open 抛异常（模拟页面打不开）。
  final bool throwOnOpen;

  /// 记录收到的 open 调用。
  final List<(Uri, String?)> opens = <(Uri, String?)>[];

  /// 记录收到的脚本执行请求。
  final List<String> scripts = <String>[];

  /// close 被调用的次数。
  int closeCount = 0;

  int _index = 0;

  @override
  Future<void> open(Uri uri, {String? cookie}) async {
    if (throwOnOpen) {
      throw StateError('假通道：页面打开失败');
    }
    opens.add((uri, cookie));
  }

  @override
  Future<String> evaluateJavascript(String script) async {
    scripts.add(script);
    if (scriptReturns.isEmpty) {
      return 'null';
    }
    if (_index >= scriptReturns.length) {
      _index = scriptReturns.length - 1;
    }
    return scriptReturns[_index++];
  }

  @override
  Future<void> close() async {
    closeCount++;
  }
}
