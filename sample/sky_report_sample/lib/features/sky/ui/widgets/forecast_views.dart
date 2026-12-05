/// Hourly and daily forecast presentation.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sky_report/sky_report.dart';

import '../../../../core/formatting.dart';
import '../../../../core/theme.dart';
import '../../../../l10n/app_localizations.dart';
import 'nws_icon.dart';
import 'section_card.dart';

/// A horizontally scrolling strip of hourly periods.
class HourlyStrip extends StatelessWidget {
  /// Creates a [HourlyStrip].
  const HourlyStrip({
    required this.format,
    required this.periods,
    super.key,
  });

  /// Formatter bound to the report's zone.
  final SkyFormat format;

  /// Hourly periods, in order.
  final List<ForecastPeriod> periods;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final visible = periods.take(24).toList(growable: false);

    // The strip is the one fixed-height element here, so it has to grow
    // with the text scale or the figures clip at large accessibility
    // sizes.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final height = 104.0 * scale;

    return SectionCard(
      title: l10n.hourlySectionTitle,
      icon: Icons.schedule,
      child: SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: visible.length,
          separatorBuilder: (_, __) => const SizedBox(width: Insets.l),
          itemBuilder: (BuildContext context, int index) {
            final period = visible[index];
            final precipitation = period.probabilityOfPrecipitation;
            return Semantics(
              label: '${format.time(period.startTime)}, '
                  '${SkyFormat.temperature(period.temperature)}, '
                  '${period.shortForecast ?? ''}',
              excludeSemantics: true,
              child: SizedBox(
                width: 64,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(format.time(period.startTime),
                        style: theme.textTheme.bodySmall),
                    NwsIcon(url: period.iconUrl, size: 32),
                    Text(SkyFormat.degrees(period.temperature),
                        style: theme.textTheme.titleMedium),
                    if (precipitation != null && precipitation > 0)
                      Text(
                        '${precipitation.round()}%',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The seven-day forecast, as alternating day and night periods.
class DailyList extends StatelessWidget {
  /// Creates a [DailyList].
  const DailyList({
    required this.format,
    required this.periods,
    super.key,
  });

  /// Formatter bound to the report's zone.
  final SkyFormat format;

  /// Daily periods, in order.
  final List<ForecastPeriod> periods;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return SectionCard(
      title: l10n.dailySectionTitle,
      icon: Icons.calendar_today,
      child: Column(
        children: <Widget>[
          for (final period in periods)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  SizedBox(
                    width: 84,
                    child: Text(
                      period.name ?? format.weekday(period.startTime),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: period.isDaytime
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  NwsIcon(url: period.iconUrl, size: 32),
                  const SizedBox(width: Insets.m),
                  Expanded(
                    child: Text(
                      period.shortForecast ?? '',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: Insets.s),
                  Text(
                    SkyFormat.degrees(period.temperature),
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
