/// Thin wrapper over the `sky_report` package.
///
/// Keeps the BLoC free of any knowledge about how reports are produced,
/// and gives the tests a seam to fake.
library;

import 'package:sky_report/sky_report.dart';

import 'models/place.dart';

/// Produces a [SkyReport] for a [Place].
abstract class SkyRepository {
  /// Fetches everything known about [place].
  Future<SkyReport> report(Place place);
}

/// A [SkyRepository] backed by the `sky_report` package.
class PackageSkyRepository implements SkyRepository {
  /// Creates a [PackageSkyRepository] around a configured [Sky].
  const PackageSkyRepository(this._sky);

  final Sky _sky;

  @override
  Future<SkyReport> report(Place place) => _sky.report(
        SkyLocation(
          // SkyLocation rounds to two decimals on construction, so the
          // precise geocoder result never reaches the network.
          lat: place.latitude,
          lon: place.longitude,
          name: place.label,
        ),
      );

  /// Releases the underlying HTTP client.
  void close() => _sky.close();
}
