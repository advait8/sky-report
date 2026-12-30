/// Active NWS alerts.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sky_report/sky_report.dart';

import '../../../../core/formatting.dart';
import '../../../../core/theme.dart';
import '../../../../l10n/app_localizations.dart';
import 'section_card.dart';

/// Active alerts, already sorted by severity then onset by the package.
class AlertsList extends StatelessWidget {
  /// Creates an [AlertsList].
  const AlertsList({
    required this.format,
    required this.alerts,
    super.key,
  });

  /// Formatter bound to the report's zone.
  final SkyFormat format;

  /// The alerts to show.
  final List<WeatherAlert> alerts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    if (alerts.isEmpty) {
      return SectionCard(
        title: l10n.alertsSectionTitle,
        icon: Icons.notifications_none,
        child: Row(
          children: <Widget>[
            ExcludeSemantics(
              child: Icon(Icons.check_circle_outline,
                  size: 18, color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(width: Insets.s),
            Text(l10n.noAlerts, style: theme.textTheme.bodyMedium),
          ],
        ),
      );
    }

    return SectionCard(
      title: l10n.alertsSectionTitle,
      icon: Icons.warning_amber,
      trailing: Text(
        l10n.alertCount(alerts.length),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      child: Column(
        children: <Widget>[
          for (final alert in alerts)
            Padding(
              padding: const EdgeInsets.only(bottom: Insets.s),
              child: _AlertTile(format: format, alert: alert),
            ),
        ],
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.format, required this.alert});

  final SkyFormat format;
  final WeatherAlert alert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.skyColors;
    final l10n = AppLocalizations.of(context);
    final severityColor = colors.forSeverity(alert.severity.name);
    final severityLabel = _severityLabel(l10n, alert.severity);
    final responseLabel = _responseLabel(l10n, alert.response);
    final sent = alert.sent;
    final url = alert.url;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(Insets.m),
        // A coloured edge, but never the only indicator: the severity is
        // also spelled out in the badge below.
        border: Border(left: BorderSide(color: severityColor, width: 4)),
      ),
      // The decoration above would otherwise sit between this tile and
      // its nearest Material ancestor, painting the tap ripple where it
      // cannot be seen. A transparent Material here gives the ink
      // somewhere to land on top of the background colour.
      child: Material(
        type: MaterialType.transparency,
        child: Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(
              horizontal: Insets.m,
              vertical: Insets.xs,
            ),
            childrenPadding:
                const EdgeInsets.fromLTRB(Insets.m, 0, Insets.m, Insets.m),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _SeverityBadge(
                  label: severityLabel,
                  color: severityColor,
                  onColor: colors.onSeverity,
                ),
                const SizedBox(height: Insets.xs),
                Text(alert.event, style: theme.textTheme.titleSmall),
              ],
            ),
            subtitle: alert.onset == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: Insets.xs),
                    child: Text(
                      _window(),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
            children: <Widget>[
              if (alert.headline != null)
                _paragraph(theme, alert.headline!, emphasised: true),
              if (alert.description != null)
                _paragraph(theme, alert.description!),
              if (alert.instruction != null)
                _paragraph(theme, alert.instruction!),
              if (responseLabel != null)
                _paragraph(
                  theme,
                  l10n.alertRecommendedAction(responseLabel),
                  emphasised: true,
                ),
              if (alert.senderName != null)
                _paragraph(theme, alert.senderName!, muted: true),
              if (sent != null)
                _paragraph(theme, l10n.alertIssued(_dateTime(sent)),
                    muted: true),
              if (url != null) ..._original(theme, l10n, url),
            ],
          ),
        ),
      ),
    );
  }

  String _dateTime(DateTime utc) => format.isToday(utc)
      ? format.time(utc)
      : '${format.monthDay(utc)} ${format.time(utc)}';

  /// The address of the alert as NWS published it.
  ///
  /// Selectable rather than tappable so the sample needs no extra
  /// dependency; a real app would open it with url_launcher.
  List<Widget> _original(ThemeData theme, AppLocalizations l10n, Uri url) =>
      <Widget>[
        Text(
          l10n.alertOriginalLabel,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: Insets.xs),
        SelectableText(
          url.toString(),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ];

  String _window() {
    final onset = alert.onset;
    final end = alert.effectiveEnd;
    if (onset == null) return '';
    final start = format.isToday(onset)
        ? format.time(onset)
        : '${format.monthDay(onset)} ${format.time(onset)}';
    if (end == null) return start;
    final finish = format.isToday(end)
        ? format.time(end)
        : '${format.monthDay(end)} ${format.time(end)}';
    return '$start – $finish';
  }

  Widget _paragraph(
    ThemeData theme,
    String text, {
    bool emphasised = false,
    bool muted = false,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: Insets.s),
        child: Text(
          text,
          style: (emphasised
                  ? theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600)
                  : theme.textTheme.bodySmall)
              ?.copyWith(
            color: muted ? theme.colorScheme.onSurfaceVariant : null,
          ),
        ),
      );

  /// Null for `none` and `unknown`, which recommend nothing worth a line.
  static String? _responseLabel(
    AppLocalizations l10n,
    AlertResponse response,
  ) =>
      switch (response) {
        AlertResponse.shelter => l10n.responseShelter,
        AlertResponse.evacuate => l10n.responseEvacuate,
        AlertResponse.prepare => l10n.responsePrepare,
        AlertResponse.execute => l10n.responseExecute,
        AlertResponse.avoid => l10n.responseAvoid,
        AlertResponse.monitor => l10n.responseMonitor,
        AlertResponse.assess => l10n.responseAssess,
        AlertResponse.allClear => l10n.responseAllClear,
        AlertResponse.none || AlertResponse.unknown => null,
      };

  static String _severityLabel(
    AppLocalizations l10n,
    AlertSeverity severity,
  ) =>
      switch (severity) {
        AlertSeverity.extreme => l10n.severityExtreme,
        AlertSeverity.severe => l10n.severitySevere,
        AlertSeverity.moderate => l10n.severityModerate,
        AlertSeverity.minor => l10n.severityMinor,
        AlertSeverity.unknown => l10n.severityUnknown,
      };
}

class _SeverityBadge extends StatelessWidget {
  const _SeverityBadge({
    required this.label,
    required this.color,
    required this.onColor,
  });

  final String label;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: Insets.s, vertical: Insets.xs / 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(Insets.xs),
      ),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: onColor,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
      ),
    );
  }
}
