/// Shared section scaffolding for the report cards.
library;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme.dart';

/// A titled card, used for every section of the report.
class SectionCard extends StatelessWidget {
  /// Creates a [SectionCard].
  const SectionCard({
    required this.title,
    required this.child,
    this.icon,
    this.trailing,
    super.key,
  });

  /// Section heading.
  final String title;

  /// Section body.
  final Widget child;

  /// Optional leading icon. Decorative only — the title carries the
  /// meaning, so it is excluded from the semantics tree.
  final IconData? icon;

  /// Optional trailing widget, aligned with the title.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Insets.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  ExcludeSemantics(
                    child: Icon(icon, size: 18,
                        color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(width: Insets.s),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: Insets.m),
            child,
          ],
        ),
      ),
    );
  }
}

/// A label above a value, used across the sun and weather cards.
class LabelledValue extends StatelessWidget {
  /// Creates a [LabelledValue].
  const LabelledValue({
    required this.label,
    required this.value,
    this.valueColor,
    super.key,
  });

  /// The caption.
  final String label;

  /// The value shown beneath it.
  final String value;

  /// Optional colour for the value.
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // One semantics node reading "Sunrise, 10:26 AM" rather than two
    // disconnected labels.
    return Semantics(
      label: label,
      value: value,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(label, style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          )),
          const SizedBox(height: Insets.xs),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(color: valueColor),
          ),
        ],
      ),
    );
  }
}
