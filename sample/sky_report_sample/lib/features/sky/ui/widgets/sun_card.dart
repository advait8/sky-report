/// The sun section of the report.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sky_report/sky_report.dart';

import '../../../../core/formatting.dart';
import '../../../../core/theme.dart';
import '../../../../l10n/app_localizations.dart';
import 'section_card.dart';

/// Shows sunrise, sunset, day length and the polar-day cases.
class SunCard extends StatelessWidget {
  /// Creates a [SunCard].
  const SunCard({required this.format, super.key});

  /// Formatter bound to the report's zone.
  final SkyFormat format;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sun = format.report.sun;

    return SectionCard(
      title: l10n.sunSectionTitle,
      icon: Icons.wb_twilight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _headline(context, l10n, sun),
          const SizedBox(height: Insets.l),
          _details(context, l10n, sun),
        ],
      ),
    );
  }

  /// The part that changes shape with [SunDayKind].
  ///
  /// Each kind gets its own presentation rather than rendering an em dash
  /// where the sunrise would be: "no sunrise today" is information, and a
  /// blank is not.
  Widget _headline(
    BuildContext context,
    AppLocalizations l10n,
    SunDay sun,
  ) {
    final theme = Theme.of(context);
    final colors = context.skyColors;

    switch (sun.kind) {
      case SunDayKind.polarNight:
        return _continuous(
          context,
          icon: Icons.nights_stay,
          color: colors.night,
          title: l10n.polarNightTitle,
          body: l10n.polarNightBody,
          detail: sun.nextSunrise == null
              ? null
              : l10n.sunReturns(
                  format.monthDay(sun.nextSunrise!),
                  format.time(sun.nextSunrise),
                ),
        );

      case SunDayKind.midnightSun:
        return _continuous(
          context,
          icon: Icons.wb_sunny,
          color: colors.daylight,
          title: l10n.midnightSunTitle,
          body: l10n.midnightSunBody,
          detail: sun.nextSunset == null
              ? null
              : l10n.firstSunset(
                  format.monthDay(sun.nextSunset!),
                  format.time(sun.nextSunset),
                ),
        );

      case SunDayKind.riseOnly:
        return _partial(context, l10n.riseOnlyTitle,
            l10n.sunriseLabel, format.time(sun.sunrise));

      case SunDayKind.setOnly:
        return _partial(context, l10n.setOnlyTitle,
            l10n.sunsetLabel, format.time(sun.sunset));

      case SunDayKind.normal:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: LabelledValue(
                label: l10n.sunriseLabel,
                value: format.time(sun.sunrise),
              ),
            ),
            ExcludeSemantics(
              child: Icon(Icons.arrow_forward,
                  size: 16, color: theme.colorScheme.onSurfaceVariant),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: Insets.m),
                child: LabelledValue(
                  label: l10n.sunsetLabel,
                  value: format.time(sun.sunset),
                ),
              ),
            ),
          ],
        );
    }
  }

  Widget _continuous(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String body,
    String? detail,
  }) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Paired with the text below, never the only signal.
        ExcludeSemantics(child: Icon(icon, color: color)),
        const SizedBox(width: Insets.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: theme.textTheme.titleMedium
                  ?.copyWith(color: color)),
              const SizedBox(height: Insets.xs),
              Text(body, style: theme.textTheme.bodyMedium),
              if (detail != null) ...<Widget>[
                const SizedBox(height: Insets.s),
                Text(detail, style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                )),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _partial(
    BuildContext context,
    String title,
    String label,
    String value,
  ) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: theme.textTheme.titleSmall),
        const SizedBox(height: Insets.s),
        LabelledValue(label: label, value: value),
      ],
    );
  }

  SkyPosition _positionNow() => SolarPosition(
        latitude: format.report.location.lat,
        longitude: format.report.location.lon,
      ).positionAt(format.report.generatedAt);

  Widget _details(
    BuildContext context,
    AppLocalizations l10n,
    SunDay sun,
  ) {
    final theme = Theme.of(context);
    final change = sun.dayLengthChange;
    final changeText = change.inSeconds == 0
        ? l10n.dayLengthChangeSame
        : change.isNegative
            ? l10n.dayLengthChangeShorter(SkyFormat.durationPrecise(change))
            : l10n.dayLengthChangeLonger(SkyFormat.durationPrecise(change));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Wrap rather than Row so the three figures reflow instead of
        // overflowing at large font scales.
        Wrap(
          spacing: Insets.xl,
          runSpacing: Insets.m,
          children: <Widget>[
            LabelledValue(
              label: l10n.dayLengthLabel,
              value: SkyFormat.duration(sun.dayLength),
              valueColor: context.skyColors.daylight,
            ),
            LabelledValue(
              label: l10n.solarNoonLabel,
              value: format.time(sun.solarNoon),
            ),
            if (sun.civilDawn != null || sun.civilDusk != null)
              LabelledValue(
                label: l10n.civilTwilightLabel,
                value: '${format.time(sun.civilDawn)} – '
                    '${format.time(sun.civilDusk)}',
              ),
            LabelledValue(
              label: l10n.positionNowLabel,
              value: SkyFormat.position(l10n, _positionNow()),
            ),
          ],
        ),
        const SizedBox(height: Insets.m),
        Row(
          children: <Widget>[
            ExcludeSemantics(
              child: Icon(
                change.isNegative
                    ? Icons.trending_down
                    : change.inSeconds == 0
                        ? Icons.trending_flat
                        : Icons.trending_up,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: Insets.s),
            Expanded(
              child: Text(
                changeText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
