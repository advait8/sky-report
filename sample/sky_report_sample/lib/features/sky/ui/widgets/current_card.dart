/// Current conditions from the latest station observation.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sky_report/sky_report.dart';

import '../../../../core/formatting.dart';
import '../../../../core/theme.dart';
import '../../../../l10n/app_localizations.dart';
import 'nws_icon.dart';
import 'section_card.dart';

/// Temperature, conditions, wind and the station it came from.
class CurrentCard extends StatelessWidget {
  /// Creates a [CurrentCard].
  const CurrentCard({
    required this.format,
    required this.conditions,
    super.key,
  });

  /// Formatter bound to the report's zone.
  final SkyFormat format;

  /// The observation to show.
  final CurrentConditions conditions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final wind = SkyFormat.wind(conditions, l10n.windCalm);
    final humidity = SkyFormat.percent(conditions.relativeHumidity);

    return SectionCard(
      title: l10n.nowSectionTitle,
      icon: Icons.thermostat,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              NwsIcon(url: conditions.iconUrl, size: 56),
              const SizedBox(width: Insets.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      SkyFormat.temperature(conditions.temperatureF),
                      style: theme.textTheme.displaySmall,
                    ),
                    if (conditions.feelsLikeF != null)
                      Text(
                        l10n.feelsLike(
                            SkyFormat.temperature(conditions.feelsLikeF)),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    if (conditions.shortDescription != null)
                      Text(
                        conditions.shortDescription!,
                        style: theme.textTheme.titleSmall,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Insets.l),
          Wrap(
            spacing: Insets.xl,
            runSpacing: Insets.m,
            children: <Widget>[
              if (wind != null)
                LabelledValue(label: l10n.windLabel, value: wind),
              if (humidity != null)
                LabelledValue(label: l10n.humidityLabel, value: humidity),
            ],
          ),
          const SizedBox(height: Insets.m),
          Text(
            l10n.observedAt(
              conditions.stationName ?? conditions.stationId,
              format.time(conditions.observedAt),
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
