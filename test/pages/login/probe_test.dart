/// 登录域测试：页内探针（登录态 Cookie 判定、验证码识别、拦截失败阈值）。
library;

import 'package:bookmark_hub/core/core.dart';
import 'package:bookmark_hub/pages/login/login.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('页内探针', () {
    test('命中平台登录态 Cookie 判定为已登录（只认名字）', () {
      expect(
        LoginProbe.inspect(
          platform: Platform.bilibili,
          cookieNames: <String>['theme', 'SESSDATA', 'buvid3'],
        ),
        LoginProbeVerdict.loggedIn,
      );
      expect(
        LoginProbe.inspect(
          platform: Platform.zhihu,
          cookieNames: <String>['z_c0'],
        ),
        LoginProbeVerdict.loggedIn,
      );
      expect(
        LoginProbe.inspect(
          platform: Platform.tieba,
          cookieNames: <String>['bduss'],
        ),
        LoginProbeVerdict.loggedIn,
      );
      expect(
        LoginProbe.inspect(
          platform: Platform.xiaohongshu,
          cookieNames: <String>['web_session'],
        ),
        LoginProbeVerdict.loggedIn,
      );
      expect(
        LoginProbe.inspect(
          platform: Platform.xiaoheihe,
          cookieNames: <String>['mkey'],
        ),
        LoginProbeVerdict.loggedIn,
      );
    });

    test('没有登录态 Cookie 判定为未知', () {
      expect(
        LoginProbe.inspect(
          platform: Platform.bilibili,
          cookieNames: <String>['theme', 'buvid3'],
        ),
        LoginProbeVerdict.unknown,
      );
    });

    test('URL 或标题命中验证码标记判定为验证码', () {
      expect(
        LoginProbe.inspect(
          platform: Platform.bilibili,
          cookieNames: const <String>[],
          url: 'https://passport.bilibili.com/captcha?x=1',
        ),
        LoginProbeVerdict.captcha,
      );
      expect(
        LoginProbe.inspect(
          platform: Platform.xiaohongshu,
          cookieNames: const <String>[],
          pageTitle: '安全验证',
        ),
        LoginProbeVerdict.captcha,
      );
    });

    test('拦截失败：页面已加载、无登录态、非验证码且超阈值', () {
      expect(
        LoginProbe.shouldReportInterceptFailure(
          verdict: LoginProbeVerdict.unknown,
          pageLoaded: true,
          waited: const Duration(seconds: 8),
        ),
        isTrue,
      );
      expect(
        LoginProbe.shouldReportInterceptFailure(
          verdict: LoginProbeVerdict.unknown,
          pageLoaded: true,
          waited: const Duration(seconds: 2),
        ),
        isFalse,
      );
      expect(
        LoginProbe.shouldReportInterceptFailure(
          verdict: LoginProbeVerdict.loggedIn,
          pageLoaded: true,
          waited: const Duration(seconds: 30),
        ),
        isFalse,
      );
      expect(
        LoginProbe.shouldReportInterceptFailure(
          verdict: LoginProbeVerdict.captcha,
          pageLoaded: true,
          waited: const Duration(seconds: 30),
        ),
        isFalse,
      );
    });
  });
}
