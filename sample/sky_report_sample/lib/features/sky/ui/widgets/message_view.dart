/// Full-screen informational states: empty, no results, error, offline.
library;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme.dart';

/// A centred icon, title, body and optional action.
///
/// Used for every non-content state so they are visually consistent and
/// each one is explicitly designed rather than defaulting to a spinner.
class MessageView extends StatelessWidget {
  /// Creates a [MessageView].
  const MessageView({
    required this.icon,
    required this.title,
    this.body,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  /// Decorative icon.
  final IconData icon;

  /// Short headline.
  final String title;

  /// Optional explanatory text.
  final String? body;

  /// Optional button label.
  final String? actionLabel;

  /// Optional button callback.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Insets.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ExcludeSemantics(
              child: Icon(icon, size: 48,
                  color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: Insets.l),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (body != null) ...<Widget>[
              const SizedBox(height: Insets.s),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: Insets.l),
              FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A centred spinner with a label announced to screen readers.
class LoadingView extends StatelessWidget {
  /// Creates a [LoadingView].
  const LoadingView({required this.label, super.key});

  /// What is being loaded.
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: label,
      liveRegion: true,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const CircularProgressIndicator(),
            const SizedBox(height: Insets.l),
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
