/// The moon section of the report.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sky_report/sky_report.dart';

import '../../../../core/formatting.dart';
import '../../../../core/theme.dart';
import '../../../../l10n/app_localizations.dart';
import 'section_card.dart';

/// Shows the phase, how much is lit, and when the moon rises and sets.
class MoonCard extends StatelessWidget {
  /// Creates a [MoonCard].
  const MoonCard({required this.format, required this.moon, super.key});

  /// Formatter bound to the report's zone.
  final SkyFormat format;

  /// The moon to show.
  final MoonDay moon;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return SectionCard(
      title: l10n.moonSectionTitle,
      icon: Icons.bedtime_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _phase(context, l10n),
          const SizedBox(height: Insets.l),
          ..._events(context, l10n),
          const SizedBox(height: Insets.m),
          LabelledValue(
            label: l10n.positionNowLabel,
            value: SkyFormat.position(l10n, _positionNow()),
          ),
        ],
      ),
    );
  }

  SkyPosition _positionNow() => LunarPosition(
        latitude: format.report.location.lat,
        longitude: format.report.location.lon,
      ).positionAt(format.report.generatedAt);

  Widget _phase(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final percent = (moon.illuminatedFraction * 100).round();

    return Row(
      children: <Widget>[
        // The name beside it says the same thing.
        ExcludeSemantics(
          child: CustomPaint(
            size: const Size.square(48),
            painter: MoonPainter(
              illuminatedFraction: moon.illuminatedFraction,
              // The lit side is mirrored south of the equator.
              litOnRight: moon.isWaxing == (format.report.location.lat >= 0),
              lit: theme.brightness == Brightness.dark
                  ? const Color(0xFFF1EBD8)
                  : const Color(0xFFFFF6D6),
              dark: const Color(0xFF3B4252),
              outline: theme.colorScheme.outline,
            ),
          ),
        ),
        const SizedBox(width: Insets.l),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(_phaseName(l10n), style: theme.textTheme.titleMedium),
              const SizedBox(height: Insets.xs),
              Text(
                moon.isWaxing
                    ? l10n.moonLitWaxing(percent)
                    : l10n.moonLitWaning(percent),
                style: muted,
              ),
              if (moon.principalPhaseAt != null)
                Text(
                  l10n.moonPhaseExact(format.time(moon.principalPhaseAt)),
                  style: muted,
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Today's moonrise and moonset in the order they happen, then whatever
  /// is missing and when it comes next.
  List<Widget> _events(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final rise = moon.moonrise;
    final set = moon.moonset;

    final today = <Widget>[
      if (rise != null)
        LabelledValue(label: l10n.moonriseLabel, value: format.time(rise)),
      if (set != null)
        LabelledValue(label: l10n.moonsetLabel, value: format.time(set)),
    ];
    // The two are separate events in one calendar day, and on many days the
    // moonset comes first.
    final setFirst = rise != null && set != null && set.isBefore(rise);

    final missing = switch (moon.kind) {
      MoonDayKind.normal => null,
      MoonDayKind.neverRises => l10n.moonNeverRises,
      MoonDayKind.neverSets => l10n.moonNeverSets,
      MoonDayKind.onlyRise => l10n.moonNoSet,
      MoonDayKind.onlySet => l10n.moonNoRise,
    };
    // While the moon is up all day the next thing it does is set, and the
    // other way round, so one line is enough.
    final next = switch (moon.kind) {
      MoonDayKind.normal => null,
      MoonDayKind.neverRises || MoonDayKind.onlySet => moon.nextMoonrise,
      MoonDayKind.neverSets || MoonDayKind.onlyRise => moon.nextMoonset,
    };
    final nextIsRise = moon.kind == MoonDayKind.neverRises ||
        moon.kind == MoonDayKind.onlySet;

    return <Widget>[
      if (today.isNotEmpty)
        Wrap(
          spacing: Insets.xl,
          runSpacing: Insets.m,
          children: setFirst ? today.reversed.toList() : today,
        ),
      if (missing != null) ...<Widget>[
        if (today.isNotEmpty) const SizedBox(height: Insets.m),
        Text(missing, style: theme.textTheme.titleSmall),
      ],
      if (next != null) ...<Widget>[
        const SizedBox(height: Insets.xs),
        Text(
          nextIsRise
              ? l10n.nextMoonrise(format.monthDay(next), format.time(next))
              : l10n.nextMoonset(format.monthDay(next), format.time(next)),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ];
  }

  String _phaseName(AppLocalizations l10n) => switch (moon.phase) {
        MoonPhase.newMoon => l10n.moonPhaseNew,
        MoonPhase.waxingCrescent => l10n.moonPhaseWaxingCrescent,
        MoonPhase.firstQuarter => l10n.moonPhaseFirstQuarter,
        MoonPhase.waxingGibbous => l10n.moonPhaseWaxingGibbous,
        MoonPhase.fullMoon => l10n.moonPhaseFull,
        MoonPhase.waningGibbous => l10n.moonPhaseWaningGibbous,
        MoonPhase.lastQuarter => l10n.moonPhaseLastQuarter,
        MoonPhase.waningCrescent => l10n.moonPhaseWaningCrescent,
      };
}

/// Draws the moon's disc with the right share of it lit.
class MoonPainter extends CustomPainter {
  /// Creates a [MoonPainter].
  const MoonPainter({
    required this.illuminatedFraction,
    required this.litOnRight,
    required this.lit,
    required this.dark,
    required this.outline,
  });

  /// Share of the disc that is lit, 0 to 1.
  final double illuminatedFraction;

  /// Which edge the light comes from.
  final bool litOnRight;

  /// Colour of the lit part.
  final Color lit;

  /// Colour of the rest of the disc.
  final Color dark;

  /// Colour of the rim, which keeps the disc visible on any card.
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1;
    final disc = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(center, radius, Paint()..color = dark);

    // The lit part is half the rim closed by the terminator, which is half
    // an ellipse: flat at the quarters and bulging away from the light once
    // more than half is lit.
    final bulge = 2 * illuminatedFraction - 1;
    final terminator = Rect.fromCenter(
      center: center,
      width: 2 * radius * bulge.abs(),
      height: 2 * radius,
    );
    final path = Path()
      ..addArc(disc, -math.pi / 2, math.pi)
      ..arcTo(
        terminator,
        math.pi / 2,
        bulge >= 0 ? math.pi : -math.pi,
        false,
      )
      ..close();

    canvas.save();
    if (!litOnRight) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    canvas
      ..drawPath(path, Paint()..color = lit)
      ..restore()
      ..drawCircle(
        center,
        radius,
        Paint()
          ..color = outline
          ..style = PaintingStyle.stroke,
      );
  }

  @override
  bool shouldRepaint(MoonPainter old) =>
      old.illuminatedFraction != illuminatedFraction ||
      old.litOnRight != litOnRight ||
      old.lit != lit ||
      old.dark != dark ||
      old.outline != outline;
}
