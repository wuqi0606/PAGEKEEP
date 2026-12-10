/// 小红书 WebView 通道：宿主能力的最小接口，与 UI 解耦。
///
/// 小红书不能走纯 HTTP（接口要 x-s/x-t 签名，缺失一律 406，见
/// poc/records/04-xiaohongshu.md 第一节），读数据必须在页面内截获。
/// 本接口把「打开页面、注入脚本、执行 JS、取回报文」抽象出来：
/// - 生产实现由平台层（flutter_inappwebview / Android WebView）后续接入，
///   注入 [kXhsInterceptorScript] 并把桥消息回传；
/// - 测试注入假通道回放固定 JSON，不发真实页面。
///
/// 通道实现约定：所有方法失败时抛异常即可，适配器统一映射为
/// `AdapterErrorKind.network`（通道错误）；实现自身不要吞掉异常。
library;

/// 可注入的 WebView 通道。
abstract class XhsWebViewChannel {
  /// 打开 [uri] 并注入拦截脚本；[cookie] 为整段 cookie 原文（只在内存传递，
  /// 实现不得落盘或打日志）。
  ///
  /// 实现应在页面脚本执行前注入（onLoadStop 之前 / 文档开始处），
  /// 保证 hook 早于页面自己的请求。
  Future<void> open(Uri uri, {String? cookie});

  /// 在页面里同步执行 [script] 并返回字符串结果。
  Future<String> evaluateJavascript(String script);

  /// 关闭页面并释放资源；重复调用应安全。
  Future<void> close();
}
