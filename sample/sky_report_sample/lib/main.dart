/// Entry point.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sky_report/sky_report.dart';

import 'app.dart';
import 'features/sky/data/geocoding_repository.dart';
import 'features/sky/data/sky_repository.dart';

/// Contact address sent to both APIs. Override with
/// `--dart-define=CONTACT=you@example.com`.
///
/// This must be a real, monitored address. Nominatim actively rejects
/// placeholder contacts — `contact@example.gov` gets a flat 403 — and
/// NWS reserves the right to block clients it cannot reach.
const String kContact = String.fromEnvironment(
  'CONTACT',
  defaultValue: 'you@example.com',
);

/// Identifies this app to both APIs.
///
/// NWS returns 403 to callers that do not identify themselves, and
/// Nominatim's usage policy requires the same.
const String kUserAgent = 'sky_report_sample/0.1 ($kContact)';

/// Optional city to search on launch: `--dart-define=CITY=Fairbanks`.
const String kInitialCity = String.fromEnvironment('CITY');

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    SkyReportApp(
      geocoding: NominatimGeocodingRepository(userAgent: kUserAgent),
      sky: PackageSkyRepository(
        Sky(userAgent: kUserAgent, cache: SkyCache.memory()),
      ),
      initialQuery: kInitialCity.isEmpty ? null : kInitialCity,
    ),
  );
}
