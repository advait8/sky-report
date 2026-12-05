/// A geocoded place.
library;

/// One result from a place search.
///
/// Geocoding is deliberately outside the `sky_report` package, so this
/// model lives in the app.
class Place {
  /// Creates a [Place].
  const Place({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.admin,
    this.country,
    this.kind,
  });

  /// Short name, e.g. `Fairbanks`.
  final String name;

  /// State, territory or region, e.g. `Alaska`.
  final String? admin;

  /// Country name, e.g. `United States`.
  final String? country;

  /// What kind of place this is, e.g. `city`, `town`, `village`.
  final String? kind;

  /// Latitude in degrees, north positive.
  final double latitude;

  /// Longitude in degrees, east positive.
  final double longitude;

  /// `Fairbanks, Alaska` — what the user sees in the picker.
  String get label =>
      admin == null || admin == name ? name : '$name, $admin';

  /// Label including the country, for disambiguating across borders.
  String get qualifiedLabel {
    if (country == null || country == 'United States') return label;
    return '$label, $country';
  }

  @override
  bool operator ==(Object other) =>
      other is Place &&
      other.name == name &&
      other.admin == admin &&
      other.country == country &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode =>
      Object.hash(name, admin, country, latitude, longitude);

  @override
  String toString() => 'Place($qualifiedLabel @ $latitude,$longitude)';
}
