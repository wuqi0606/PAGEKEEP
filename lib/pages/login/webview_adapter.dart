/// WebView 登录适配层（P-04「WebView 内拦截」）。
///
/// 依据 #35 P-04 与 #53 3.2：真实内嵌浏览器与拦截探针和页面解耦，
/// 页面只依赖 [LoginWebviewAdapter] 接口与 [LoginWebviewCallbacks]；
/// - 安卓/iOS：`flutter_inappwebview 6.0.0` 提供真实 WebView，加载完成时
///   读 Cookie 名交给 [LoginProbe] 判定登录态/验证码（不点击、不绕过）；
/// - PC（Windows/Linux/macOS 桌面）：按 docs D2 默认假设「仅安卓端可接入」，
///   能力判定为不支持，页面展示禁用角标与原因，不假装可用
///   （Windows 实测：6.1.5 会让 Windows 构建因插件符号链接要求失败，
///   故钉 6.0.0；Windows 端 WebView 接入未实测，仍按 D2 禁用，见 README）。
library;

import 'dart:io' as io;

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'models.dart';
import 'probe.dart';

/// 适配层回调（页面订阅这些事件驱动六态）。
class LoginWebviewCallbacks {
  /// 创建回调集合。
  const LoginWebviewCallbacks({
    required this.onLoading,
    required this.onProgress,
    required this.onProbe,
    required this.onLoadFailed,
  });

  /// 页面开始加载。
  final void Function() onLoading;

  /// 加载进度（0-1）。
  final void Function(double progress) onProgress;

  /// 页内探针结论。
  final void Function(LoginProbeVerdict verdict) onProbe;

  /// 页面加载失败（含拦截未命中降级）。
  final void Function(String reason) onLoadFailed;
}

/// WebView 适配接口：[buildView] 只在能力支持时被页面调用。
abstract class LoginWebviewAdapter {
  /// 构建内嵌浏览器视图。
  Widget buildView({
    required BuildContext context,
    required Platform platform,
    required Uri url,
    required LoginWebviewCallbacks callbacks,
  });
}

/// 真实 WebView 适配（flutter_inappwebview）。
///
/// 加载完成后只读 Cookie 名做判定：命中登录态 Cookie → 登录成功；
/// URL/标题命中验证码标记 → 验证码态；其余交给页面计时判断拦截失败。
class InAppWebViewLoginAdapter implements LoginWebviewAdapter {
  /// 创建适配器。
  const InAppWebViewLoginAdapter();

  @override
  Widget buildView({
    required BuildContext context,
    required Platform platform,
    required Uri url,
    required LoginWebviewCallbacks callbacks,
  }) {
    return InAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(url.toString())),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        mediaPlaybackRequiresUserGesture: true,
      ),
      onLoadStart: (InAppWebViewController controller, WebUri? uri) {
        callbacks.onLoading();
      },
      onProgressChanged: (InAppWebViewController controller, int progress) {
        callbacks.onProgress(progress / 100.0);
      },
      onLoadStop: (InAppWebViewController controller, WebUri? uri) async {
        final String resolved = uri?.toString() ?? url.toString();
        List<Cookie> cookies = <Cookie>[];
        try {
          cookies = await CookieManager.instance().getCookies(
            url: WebUri(resolved),
          );
        } on Object {
          // 读不到 Cookie 时按未知处理，由页面计时判拦截失败，不打断登录。
          cookies = <Cookie>[];
        }
        callbacks.onProbe(
          LoginProbe.inspect(
            platform: platform,
            cookieNames: cookies.map((Cookie cookie) => cookie.name),
            url: resolved,
          ),
        );
      },
      onReceivedError:
          (
            InAppWebViewController controller,
            WebResourceRequest request,
            WebResourceError error,
          ) {
            callbacks.onLoadFailed(error.description);
          },
    );
  }
}

/// 能力判定：按运行端决定 WebView 是否可用（PC 按 D2 禁用）。
LoginWebviewCapability resolveLoginWebviewCapability({
  required bool isAndroid,
  required bool isIOS,
}) {
  if (isAndroid || isIOS) {
    return const LoginWebviewCapability.supported();
  }
  return const LoginWebviewCapability.unsupported(
    badgeKey: 'status.android_only_pc',
    reasonKey: 'status.android_only_reason',
    pendingNoteKey: 'guide.pc_pending_note',
  );
}

/// 按宿主运行端自动判定能力（页面接线时用）。
LoginWebviewCapability defaultLoginWebviewCapability() {
  if (io.Platform.isAndroid || io.Platform.isIOS) {
    return const LoginWebviewCapability.supported();
  }
  return const LoginWebviewCapability.unsupported(
    badgeKey: 'status.android_only_pc',
    reasonKey: 'status.android_only_reason',
    pendingNoteKey: 'guide.pc_pending_note',
  );
}
