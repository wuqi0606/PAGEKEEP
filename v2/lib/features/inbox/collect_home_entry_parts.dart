part of 'collect_home_page.dart';

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.platformKey,
    this.platform,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final String? platformKey;
  final String? platform;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final bool dark = FluentTheme.of(context).brightness == Brightness.dark;
    final Color fg = selected ? (dark ? p.bg : Colors.white) : p.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              color: selected ? p.text : p.surface,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: selected ? p.text : p.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (platformKey != null && platform != null) ...<Widget>[
                  V2PlatformBadge(
                    platformKey: platformKey!,
                    platform: platform!,
                    size: 14,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  '$label $count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OutlinePill extends StatelessWidget {
  const _OutlinePill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: p.textSecondary),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HashTag extends StatelessWidget {
  const _HashTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: p.primarySoft,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        '#$label',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: p.primary,
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: p.divider),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11, color: p.muted),
      ),
    );
  }
}

class _CoverThumb extends StatelessWidget {
  const _CoverThumb({
    required this.url,
    required this.title,
    required this.width,
    required this.height,
  });

  final String url;
  final String title;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final V2Palette p = V2Palette.of(context);
    final Widget fallback = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.divider),
      ),
      alignment: Alignment.center,
      child: Icon(V2Icons.photo, size: 22, color: p.muted),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
            fallback,
      ),
    );
  }
}
