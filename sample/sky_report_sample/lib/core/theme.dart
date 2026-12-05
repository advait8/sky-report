/// Light and dark themes, plus the semantic colours this app needs that
/// a [ColorScheme] does not provide.
library;

import 'package:material_ui/material_ui.dart';

/// Severity and sun colours, kept out of widget code so no `Color(0xFF…)`
/// literal ever appears at a call site.
@immutable
class SkyColors extends ThemeExtension<SkyColors> {
  /// Creates a [SkyColors].
  const SkyColors({
    required this.extreme,
    required this.severe,
    required this.moderate,
    required this.minor,
    required this.unknown,
    required this.onSeverity,
    required this.daylight,
    required this.night,
    required this.stale,
  });

  /// Background for an extreme-severity alert.
  final Color extreme;

  /// Background for a severe alert.
  final Color severe;

  /// Background for a moderate alert.
  final Color moderate;

  /// Background for a minor alert.
  final Color minor;

  /// Background for an alert of unknown severity.
  final Color unknown;

  /// Foreground used on top of any severity colour.
  final Color onSeverity;

  /// Accent for daylight figures.
  final Color daylight;

  /// Accent for night and polar-night figures.
  final Color night;

  /// Accent for the "cached data" banner.
  final Color stale;

  /// The colour for a given alert severity name.
  Color forSeverity(String severity) => switch (severity) {
        'extreme' => extreme,
        'severe' => severe,
        'moderate' => moderate,
        'minor' => minor,
        _ => unknown,
      };

  @override
  SkyColors copyWith({
    Color? extreme,
    Color? severe,
    Color? moderate,
    Color? minor,
    Color? unknown,
    Color? onSeverity,
    Color? daylight,
    Color? night,
    Color? stale,
  }) =>
      SkyColors(
        extreme: extreme ?? this.extreme,
        severe: severe ?? this.severe,
        moderate: moderate ?? this.moderate,
        minor: minor ?? this.minor,
        unknown: unknown ?? this.unknown,
        onSeverity: onSeverity ?? this.onSeverity,
        daylight: daylight ?? this.daylight,
        night: night ?? this.night,
        stale: stale ?? this.stale,
      );

  @override
  SkyColors lerp(ThemeExtension<SkyColors>? other, double t) {
    if (other is! SkyColors) return this;
    return SkyColors(
      extreme: Color.lerp(extreme, other.extreme, t)!,
      severe: Color.lerp(severe, other.severe, t)!,
      moderate: Color.lerp(moderate, other.moderate, t)!,
      minor: Color.lerp(minor, other.minor, t)!,
      unknown: Color.lerp(unknown, other.unknown, t)!,
      onSeverity: Color.lerp(onSeverity, other.onSeverity, t)!,
      daylight: Color.lerp(daylight, other.daylight, t)!,
      night: Color.lerp(night, other.night, t)!,
      stale: Color.lerp(stale, other.stale, t)!,
    );
  }

  static const SkyColors _light = SkyColors(
    extreme: Color(0xFF7F1D1D),
    severe: Color(0xFFB45309),
    moderate: Color(0xFF9A6700),
    minor: Color(0xFF3F6212),
    unknown: Color(0xFF44403C),
    onSeverity: Color(0xFFFFFFFF),
    daylight: Color(0xFFB45309),
    night: Color(0xFF3730A3),
    stale: Color(0xFF9A6700),
  );

  static const SkyColors _dark = SkyColors(
    extreme: Color(0xFFFCA5A5),
    severe: Color(0xFFFCD34D),
    moderate: Color(0xFFFDE68A),
    minor: Color(0xFFBEF264),
    unknown: Color(0xFFD6D3D1),
    onSeverity: Color(0xFF1C1917),
    daylight: Color(0xFFFCD34D),
    night: Color(0xFFA5B4FC),
    stale: Color(0xFFFCD34D),
  );
}

/// Spacing scale, so padding values are not scattered magic numbers.
abstract final class Insets {
  /// 4 logical pixels.
  static const double xs = 4;

  /// 8 logical pixels.
  static const double s = 8;

  /// 12 logical pixels.
  static const double m = 12;

  /// 16 logical pixels.
  static const double l = 16;

  /// 24 logical pixels.
  static const double xl = 24;

  /// The minimum touch target both platforms require.
  static const double minTouchTarget = 48;
}

/// Builds the app themes from one seed colour.
abstract final class SkyTheme {
  static const Color _seed = Color(0xFF1D4ED8);

  /// Light theme.
  static ThemeData light() => _build(Brightness.light, SkyColors._light);

  /// Dark theme.
  static ThemeData dark() => _build(Brightness.dark, SkyColors._dark);

  static ThemeData _build(Brightness brightness, SkyColors colors) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: <ThemeExtension<dynamic>>[colors],
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Insets.l),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Insets.m),
          borderSide: BorderSide.none,
        ),
      ),
      listTileTheme: const ListTileThemeData(
        minVerticalPadding: Insets.m,
      ),
    );
  }
}

/// Convenience access to [SkyColors] from a [BuildContext].
extension SkyColorsContext on BuildContext {
  /// This app's semantic colours for the active theme.
  SkyColors get skyColors => Theme.of(this).extension<SkyColors>()!;
}
