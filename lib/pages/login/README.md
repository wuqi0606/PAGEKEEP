# 登录接入页面（P-03 / P-04 / P-24）v0.1

本目录是登录接入域的 Flutter 页面实现，依据 #53《登录接入交互规格 v0.1》与
#35 的 P-03 / P-04 / P-24 实现规格。范围：扫码登录页、WebView 内登录页、
全局状态横幅/同步角标/toast 宿主。路由接入不属本卡（#52 应用外壳负责）。

## 文件与职责

| 文件 | 职责 |
| --- | --- |
| copy.dart | 文案注入层：按 key 从 copy/ui-strings.json 取字，缺 key 立即抛错 |
| models.dart | 页面状态枚举、WebView 能力、探针结论、登录状态事件模型 |
| qr_login_controller.dart | P-03 状态机：180 秒倒计时、剩余不足 30 秒切换、成功/取消/网络错误停表 |
| probe.dart | 页内探针：只读 Cookie 名与 URL/标题，判定登录态/验证码/未知 |
| webview_adapter.dart | WebView 适配接口与 flutter_inappwebview 实现、PC 能力判定 |
| login_session.dart | 登录状态总线：已接入/已过期、关闭后的待续会话（不存凭证原文） |
| p03_qr_login_page.dart | P-03 页面 |
| p04_webview_login_page.dart | P-04 页面 |
| p24_feedback.dart | P-24 横幅堆栈、同步角标、toast 宿主、过期横幅桥 |
| platform_map.dart | 数据层平台枚举 → 展示层平台枚举 |

## 页面状态

- P-03：等待扫码（180 秒倒数）→ 剩余不足 30 秒提示 → 已扫待确认 → 登录成功
  / 已过期 / 已取消 / 网络错误；离线单独一态。过期后「重新生成」重新计时
  180 秒；成功、取消、网络错误立即停表；取消回调外壳立即返回。
- P-04：加载中 → 页面就绪 → 验证码手动完成 → 登录成功自动关闭 → 拦截失败
  （可重新打开，或改用手机端登录一次）；另含离线与「能力不支持」两态。
  页面内未命中登录态且超过 `interceptTimeout`（默认 8 秒）按拦截失败处理。
- PC（Windows/Linux/macOS 桌面）按 docs D2 默认假设判定「仅安卓端可接入」：
  P-04 展示「仅安卓端可接入」角标、原因与「PC 接入待拍板」注记，不渲染
  WebView、不假装可用。

## 全局横幅规则

- 三类主横幅：登录过期（error，动作「重新登录」）、限流等待（warn，含建议
  等待时间与「稍后重试」）、写操作待确认（warn，动作「重新检查」）。
- 汇总横幅：同步中（info，进度占位符来自同步引擎、可取消）、部分结果
  （warn，动作「查看失败明细」）、离线（warn）。
- 排序 error > warn > info；同平台同类型合并为一条；最多同显 3 条。
- 登录过期由 `LoginStatusBannerBridge` 监听 `LoginSessionBus` 自动显示；重登
  成功后（`markConnected`）自动收起。多平台同时过期合并为一条，显示个数。

## WebView 依赖与实测记录

- 依赖钉在 `flutter_inappwebview 6.0.0`。
  - 实测 6.1.5 在 Windows 构建时要求插件符号链接、本机未开启 Windows
    「开发者模式」，`flutter build windows --release` 失败；改钉 6.0.0（无
    Windows 实现）后 Windows 构建通过。
  - 6.0.0 在安卓上可用；真实页内拦截只能在安卓构建/设备上验，本机无模拟器，
    未做设备实测——不宣称「已打通拦截」，只保证状态机与降级路径。
- 页内探针只读 Cookie 名（SESSDATA、z_c0、BDUSS、web_session、mkey 等）与
  URL/标题中的验证码标记，不读取、不落盘 Cookie 值。

## 集成方式（外壳 #52 接线）

```dart
final LoginSessionBus sessionBus = LoginSessionBus();
final FeedbackBannerController banners = FeedbackBannerController();
final LoginStatusBannerBridge bridge = LoginStatusBannerBridge(
  bus: sessionBus,
  banners: banners,
  onRelogin: () => openLoginPage(platform),
);
bridge.start();
// 全局壳层：
P24GlobalFeedbackLayer(copy: copy, controller: banners, onRelogin: ...)
P24ToastHost(controller: toastController)
// 登录页：
P03QrLoginPage(copy: copy, platform: platform, onCancel: close, onLoggedIn: close)
P04WebviewLoginPage(
  copy: copy,
  platform: platform,
  url: loginUrl,
  capability: defaultLoginWebviewCapability(),
  adapter: const InAppWebViewLoginAdapter(),
  sessionBus: sessionBus,
  onClose: close,
)
```

凭证写入数据库与同步引擎接线由外壳负责；本目录只提供页面与状态，不直连
SQLite、不发网络请求。

## 验证

```powershell
cd app
flutter analyze lib\pages\login test\pages\login
flutter test test\pages\login
flutter build windows --release
flutter build apk --debug
```

测试覆盖：文案 key 全量存在、七态切换与计时、取消/关闭回调、拦截失败降级、
能力降级、横幅排序/合并/多平台过期、toast 自动消失、探针判定。（2026-12-09
本机实测 38 项全绿；Windows 构建通过，APK 构建见任务回帖。）
