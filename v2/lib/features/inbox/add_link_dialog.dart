import 'package:material_ui/material_ui.dart';
import 'package:bookmarkhub_android/domain/entries/entry.dart';
import 'package:bookmarkhub_android/ui/theme/app_theme.dart';
import 'package:bookmarkhub_android/ui/theme/tokens.dart';
import 'package:bookmarkhub_android/ui/widgets/cmp.dart';
import 'package:bookmarkhub_android/features/inbox/link_add_strings.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_url_utils.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_models.dart';
import 'package:bookmarkhub_android/domain/link_add/link_add_service.dart';

// ── 添加链接对话框 ────────────────────────────────────────────────

/// 收藏箱的「添加链接」对话框。
class AddLinkDialog extends StatefulWidget {
  const AddLinkDialog({
    super.key,
    required this.service,
    this.onOpenExisting,
  });

  final LinkAddService service;

  /// 去重命中时点「去看看」：跳到那条已有条目（打开它的详情页）。
  final void Function(FavEntry? existing)? onOpenExisting;

  @override
  State<AddLinkDialog> createState() => _AddLinkDialogState();
}

class _AddLinkDialogState extends State<AddLinkDialog> {
  final TextEditingController _controller = TextEditingController();
  LinkAddDraft? _draft;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _recognize() {
    final String pasted = _controller.text.trim();
    if (pasted.isEmpty) {
      setState(() {
        _draft = null;
        _error = linkAddNoUrl;
      });
      return;
    }
    final String? url = extractFirstUrl(pasted);
    if (url == null) {
      setState(() {
        _draft = null;
        _error = linkAddNoUrl;
      });
      return;
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      setState(() {
        _draft = null;
        _error = linkAddNotHttp;
      });
      return;
    }
    final LinkAddDraft? draft = widget.service.parse(pasted);
    if (draft == null) {
      setState(() {
        _draft = null;
        _error = linkAddNotHttp;
      });
      return;
    }
    setState(() {
      _draft = draft;
      _error = null;
    });
  }

  void _changePlatform(String platform) {
    final LinkAddDraft? draft = _draft;
    if (draft == null) return;
    // 换平台 → 按**那个平台**的 id 规则重算 id（id 是主键的一部分）。
    // 不能留着旧平台的 id 配新平台（#228 §2 / #199 §3.1）。
    final LinkAddDraft changed = LinkAddDraft(
      rawUrl: draft.rawUrl,
      url: draft.url,
      platform: platform,
      nativeId: nativeIdForPlatform(draft.url, platform),
      title: draft.title,
      titleIsGuess: draft.titleIsGuess,
    );
    setState(() => _draft = changed);
  }

  Future<void> _confirm() async {
    final LinkAddDraft? draft = _draft;
    if (draft == null || _busy) return;
    setState(() => _busy = true);
    final LinkAddOutcome outcome = await widget.service.add(draft);
    if (!mounted) return;
    setState(() => _busy = false);
    if (outcome.duplicate) {
      // 去重命中：给提示 + **一条可点的出路**（跳到那条已存在的条目）。
      // 只告知不给路，用户会以为系统卡住（#199 §5.2 / #228 §3）。
      final FavEntry? existing = outcome.existing;
      await showDialog<void>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text(linkAddDuplicate),
          content: Text(existing?.title ?? ''),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                // 跳到那条已有条目的详情页。
                widget.onOpenExisting?.call(existing);
              },
              child: const Text(linkAddGoExisting),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(btnCancel),
            ),
          ],
        ),
      );
      return;
    }
    if (outcome.error != null) {
      setState(() => _error = outcome.error);
      return;
    }
    Navigator.of(context).pop(outcome.entry);
  }

  @override
  Widget build(BuildContext context) {
    final LinkAddDraft? draft = _draft;
    final bool hasUrl = draft != null;
    final CmpPalette p = cmpPaletteOf(context);
    return AlertDialog(
      title: Row(
        children: <Widget>[
          Icon(Icons.link_rounded, size: 22, color: p.primary),
          const SizedBox(width: AppSpacing.s2),
          const Expanded(child: Text(linkAddTitle)),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _controller,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: linkAddPlaceholder,
                ),
                onChanged: (_) => _recognize(),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s2),
                  child: CmpBanner(message: _error!, tone: CmpTone.danger),
                ),
              if (hasUrl)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s3),
                  child: CmpSurface(
                    padding: const EdgeInsets.all(AppSpacing.s3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        CmpStatusChip(
                          label: draft.recognized
                              ? linkAddRecognized.replaceAll(
                                  '{平台}', platformLabel(draft.platform))
                              : linkAddUnrecognized,
                          tone: draft.recognized
                              ? CmpTone.success
                              : CmpTone.neutral,
                        ),
                        const SizedBox(height: AppSpacing.s2),
                        DropdownButton<String>(
                          value: draft.platform,
                          isExpanded: true,
                          items: linkAddPlatforms
                              .map((String platform) =>
                                  DropdownMenuItem<String>(
                                    value: platform,
                                    child: Text(platformLabel(platform)),
                                  ))
                              .toList(),
                          onChanged: (String? value) {
                            if (value != null) _changePlatform(value);
                          },
                        ),
                        const SizedBox(height: AppSpacing.s2),
                        Text(
                          draft.title == null || draft.title!.isEmpty
                              ? itemPlaceholderTitle
                              : draft.title!,
                          style: TextStyle(
                            fontSize: AppTextSize.bodySm,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(btnCancel),
        ),
        FilledButton(
          key: const ValueKey<String>('add-link-confirm'),
          onPressed: hasUrl && !_busy ? _confirm : null,
          child: const Text(linkAddTitle),
        ),
      ],
    );
  }
}
