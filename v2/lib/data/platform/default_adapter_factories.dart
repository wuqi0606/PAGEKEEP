import 'package:bookmarkhub_android/core/http_transport.dart';
import 'package:bookmarkhub_android/data/platform/adapters.dart';

/// 生产默认适配器工厂表；组合根/测试传入同一个 transport 即可复用。
Map<String, AdapterFactory> defaultAdapterFactories(HttpTransport transport) =>
    <String, AdapterFactory>{
      platformBilibili: (String cookie) =>
          BilibiliAdapter(transport: transport, cookie: cookie),
      platformZhihu: (String cookie) =>
          ZhihuAdapter(transport: transport, cookie: cookie),
      platformXiaoheihe: (String cookie) =>
          XiaoheiheAdapter(transport: transport, cookie: cookie),
    };
