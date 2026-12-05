/// Banner describing the weather half's freshness.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sky_report/sky_report.dart';

import '../../../../core/formatting.dart';
import '../../../../core/theme.dart';
import '../../../../l10n/app_localizations.dart';

/// Explains a stale or unavailable weather result.
///
/// Renders nothing when the weather is fresh and complete — a banner
/// saying "everything is fine" is noise.
class WeatherStatusBanner extends StatelessWidget {
  /// Creates a [WeatherStatusBanner].
  const WeatherStatusBanner({required this.format, super.key});

  /// Formatter bound to the report's zone.
  final SkyFormat format;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.skyColors;
    final l10n = AppLocalizations.of(context);
    final weather = format.report.weather;

    final (IconData icon, Color color, String title, String? body) = switch (
        weather.status) {
      WeatherStatus.stale => (
          Icons.history,
          colors.stale,
          l10n.weatherStaleTitle,
          l10n.weatherStaleBody(format.time(weather.fetchedAt)),
        ),
      WeatherStatus.unavailable => (
          Icons.cloud_off,
          theme.colorScheme.error,
          l10n.weatherUnavailableTitle,
          weather.error is OutOfCoverageError
              ? l10n.weatherOutOfCoverage
              : weather.error?.message,
        ),
      // Fresh but with a partial failure is still worth saying, quietly.
      WeatherStatus.fresh when weather.error != null => (
          Icons.info_outline,
          theme.colorScheme.onSurfaceVariant,
          l10n.weatherPartial,
          null,
        ),
      WeatherStatus.fresh => (Icons.check, Colors.transparent, '', null),
    };

    if (weather.status == WeatherStatus.fresh && weather.error == null) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(Insets.m),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(Insets.m),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Icon plus text, so colour is never the only signal.
          ExcludeSemantics(child: Icon(icon, size: 18, color: color)),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: theme.textTheme.titleSmall),
                if (body != null) ...<Widget>[
                  const SizedBox(height: Insets.xs),
                  Text(body, style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  )),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
