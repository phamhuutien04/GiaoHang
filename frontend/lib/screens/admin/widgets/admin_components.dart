part of '../admin_workspace.dart';

class _RecordFields extends StatelessWidget {
  const _RecordFields(this.data);
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final item in data.entries)
          if (_fields.containsKey(item.key) &&
              item.value != null &&
              item.value != '')
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                    '${_fields[item.key]}: ${_format(item.value, item.key)}')),
      ]);
}

Widget _responsiveCards(List<Widget> children,
        {required int maxColumns, required double minimum}) =>
    LayoutBuilder(builder: (context, constraints) {
      const gap = 12.0;
      final columns = ((constraints.maxWidth + gap) / (minimum + gap))
          .floor()
          .clamp(1, maxColumns);
      final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final child in children) SizedBox(width: width, child: child),
      ]);
    });

class _AdminPanel extends StatelessWidget {
  const _AdminPanel({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }
}

class _AdminIcon extends StatelessWidget {
  const _AdminIcon(this.icon, {this.color});
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: 39,
      height: 39,
      decoration: BoxDecoration(
          color: accent.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(10)),
      child: Icon(icon, size: 21, color: accent),
    );
  }
}
