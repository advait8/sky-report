/// Unit conversions for NWS payloads.
///
/// NWS serves SI units (`wmoUnit:degC`, `wmoUnit:km_h-1`). The app shows
/// US customary units, so we convert but always keep the raw SI value too.
library;

/// Celsius to Fahrenheit. Returns null for a null input.
double? celsiusToFahrenheit(double? c) => c == null ? null : c * 9 / 5 + 32;

/// Kilometres per hour to miles per hour. Returns null for a null input.
double? kmhToMph(double? kmh) => kmh == null ? null : kmh * 0.621371192;

/// Metres to feet. Returns null for a null input.
double? metresToFeet(double? m) => m == null ? null : m * 3.280839895;

/// Pascals to inches of mercury. Returns null for a null input.
double? pascalsToInHg(double? pa) => pa == null ? null : pa * 0.0002952998751;

/// Converts a value tagged with an NWS `unitCode` into Fahrenheit.
///
/// NWS observation temperatures are `wmoUnit:degC`, but the field is
/// documented as unit-tagged, so we honour the tag rather than assuming.
double? temperatureToFahrenheit(double? value, String? unitCode) {
  if (value == null) return null;
  final code = unitCode?.toLowerCase() ?? '';
  if (code.contains('degf')) return value;
  return celsiusToFahrenheit(value);
}

/// Converts a value tagged with an NWS `unitCode` into miles per hour.
double? speedToMph(double? value, String? unitCode) {
  if (value == null) return null;
  final code = unitCode?.toLowerCase() ?? '';
  if (code.contains('mi_h') || code.contains('mph')) return value;
  if (code.contains('m_s') || code.contains('m/s')) {
    return value * 2.236936292;
  }
  return kmhToMph(value);
}

/// Compass point (16-wind) for a direction in degrees, or null.
String? degreesToCompass(double? degrees) {
  if (degrees == null) return null;
  const points = <String>[
    'N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', //
    'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW',
  ];
  var d = degrees % 360;
  if (d < 0) d += 360;
  return points[(((d / 22.5) + 0.5).floor()) % 16];
}
