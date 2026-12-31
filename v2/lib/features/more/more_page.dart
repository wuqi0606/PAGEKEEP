import 'package:fluent_ui/fluent_ui.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/theme/v2_theme.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_common.dart';
import 'package:bookmarkhub_android/ui/strings.dart';
import 'package:bookmarkhub_android/ui/v2_strings.dart';
import 'package:bookmarkhub_android/ui/widgets/v2_icons.dart';

Widget _subPage(BuildContext context, String title, Widget body) {
  final V2Palette p = V2Palette.of(context);
  return ensureFluentTheme(
    context,
    V2Scaffold(
      backgroundColor: p.bg,
      appBar: V2AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(title),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: body,
          ),
        ),
      ),
    ),
  );
}

// ── 网络与诊断 ────────────────────────────────────────────────────
class NetworkDiagnosticPage extends StatelessWidget {
  const NetworkDiagnosticPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _subPage(
      context,
      navNetworkDiag,
      const V2EmptyState(
        icon: V2Icons.wifi,
        title: navNetworkDiag,
        description: diagPanelPlaceholder,
      ),
    );
  }
}

// ── 更多 ──────────────────────────────────────────────────────────
class _InfoPage extends StatelessWidget {
  const _InfoPage({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return _subPage(
      context,
      title,
      ListView(
        children: <Widget>[
          V2Card(
            padding: const EdgeInsets.all(22),
            child: Text(
              body,
              style: TextStyle(
                fontSize: AppTextSize.body,
                height: 1.8,
                color: p.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MorePage extends StatelessWidget {
  const MorePage({super.key, this.onOpenAccounts});

  final VoidCallback? onOpenAccounts;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return ensureFluentTheme(
      context,
      V2Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  8,
                  20,
                  MediaQuery.of(context).size.width < 900 ? 88 : 24,
                ),
                children: <Widget>[
                  const V2PageHeader(title: navMore),
                  if (onOpenAccounts != null) ...<Widget>[
                    V2SectionCard(
                      title: v2AccountPanelTitle,
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: V2SettingRow(
                        icon: V2Icons.contact,
                        title: v2AccountPanelTitle,
                        onTap: onOpenAccounts,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  V2SectionCard(
                    title: navGuide,
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
                    child: Column(
                      children: <Widget>[
                        V2SettingRow(
                          icon: V2Icons.readingMode,
                          title: navGuide,
                          onTap: () => Navigator.of(context).push(
                            FluentPageRoute<void>(
                              builder: (_) => const _InfoPage(
                                title: navGuide,
                                body: guideBody,
                              ),
                            ),
                          ),
                        ),
                        const V2Divider(height: 1),
                        V2SettingRow(
                          icon: V2Icons.help,
                          title: navFaq,
                          color: p.info,
                          onTap: () => Navigator.of(context).push(
                            FluentPageRoute<void>(
                              builder: (_) =>
                                  const _InfoPage(title: navFaq, body: faqBody),
                            ),
                          ),
                        ),
                        const V2Divider(height: 1),
                        V2SettingRow(
                          icon: V2Icons.download,
                          title: btnCheckUpdate,
                          color: p.success,
                          onTap: () => showV2Toast(context, updateLatestToast),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return _subPage(
      context,
      navAbout,
      Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const V2Logo(size: 60),
            const SizedBox(height: AppSpacing.s3),
            Text(
              appName,
              style: TextStyle(
                fontSize: AppTextSize.title,
                fontWeight: FontWeight.w700,
                color: p.text,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              appNameEn,
              style: TextStyle(
                fontSize: AppTextSize.sm,
                fontWeight: FontWeight.w600,
                letterSpacing: 2.2,
                color: p.muted,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              aboutVersionLine,
              style: TextStyle(fontSize: AppTextSize.bodySm),
            ),
          ],
        ),
      ),
    );
  }
}
