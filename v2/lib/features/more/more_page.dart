import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';
import 'package:bookmarkhub_android/ui/strings.dart';

// ── 网络与诊断 ────────────────────────────────────────────────────
class NetworkDiagnosticPage extends StatelessWidget {
  const NetworkDiagnosticPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(navNetworkDiag)),
      body: CmpPageBody(
        child: ListView(
          children: const <Widget>[
            CmpEmptyState(
              icon: Icons.network_check_rounded,
              title: navNetworkDiag,
              description: diagPanelPlaceholder,
            ),
          ],
        ),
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
    final CmpPalette p = cmpPaletteOf(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: CmpPageBody(
        child: ListView(
          children: <Widget>[
            CmpSurface(
              padding: const EdgeInsets.all(AppSpacing.s5),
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
      ),
    );
  }
}

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CmpPageBody(
          child: ListView(
            children: <Widget>[
              const CmpPageHeader(title: navMore),
              CmpSectionCard(
                title: navGuide,
                children: <Widget>[
                  CmpSettingRow(
                    icon: Icons.menu_book_outlined,
                    title: navGuide,
                    tone: CmpTone.primary,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const _InfoPage(title: navGuide, body: guideBody),
                      ),
                    ),
                  ),
                  CmpSettingRow(
                    icon: Icons.help_outline_rounded,
                    title: navFaq,
                    tone: CmpTone.info,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const _InfoPage(title: navFaq, body: faqBody),
                      ),
                    ),
                  ),
                  CmpSettingRow(
                    icon: Icons.system_update_alt_rounded,
                    title: btnCheckUpdate,
                    tone: CmpTone.success,
                    showChevron: false,
                    onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text(updateLatestToast)),
                    ),
                  ),
                ],
              ),
            ],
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
    final CmpPalette p = cmpPaletteOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text(navAbout)),
      body: CmpPageBody(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const CmpLogoMark(size: 56),
              const SizedBox(height: AppSpacing.s3),
              Text(
                appName,
                style: TextStyle(
                  fontSize: AppTextSize.title,
                  fontWeight: FontWeight.w700,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 4),
              const Text(aboutVersionLine,
                  style: TextStyle(fontSize: AppTextSize.bodySm)),
            ],
          ),
        ),
      ),
    );
  }
}
