import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/data/platform/adapters.dart';
import 'package:bookmarkhub_android/domain/platform/xiaohongshu_web.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit.dart';
import 'package:bookmarkhub_android/domain/sync/sync_unit_service.dart';

/// 生产默认适配器工厂表；组合根/测试传入同一个 transport 即可复用。
///
/// 小红书依赖应用内无头 WebView 网关，由组合根注入 [xiaohongshuGateway]；
/// 未注入网关时（例如纯 HTTP 单测）不注册小红书适配器。
Map<String, AdapterFactory> defaultAdapterFactories(
  HttpTransport transport, {
  XiaohongshuWebGateway? xiaohongshuGateway,
}) => <String, AdapterFactory>{
  platformBilibili: (String cookie) =>
      BilibiliAdapter(transport: transport, cookie: cookie),
  platformZhihu: (String cookie) =>
      ZhihuAdapter(transport: transport, cookie: cookie),
  platformXiaoheihe: (String cookie) =>
      XiaoheiheAdapter(transport: transport, cookie: cookie),
  if (xiaohongshuGateway != null)
    platformXiaohongshu: (String cookie) =>
        XiaohongshuAdapter(cookie: cookie, gateway: xiaohongshuGateway),
};

/// 测试替身兼容入口：按 SyncPlatform 取默认适配器。
PlatformAdapter? defaultAdapterProviderForTest(
  SyncPlatform platform,
  String cookie,
  HttpTransport transport, {
  XiaohongshuWebGateway? xiaohongshuGateway,
}) {
  return adapterProviderFromFactories(
    defaultAdapterFactories(
      transport,
      xiaohongshuGateway: xiaohongshuGateway,
    ),
  )(platform, cookie);
}
