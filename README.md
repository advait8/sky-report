# sky-report

Sun and moon calculations and US National Weather Service data for a location,
combined into one result — plus a one-screen Flutter app that
demonstrates it.

| | |
|---|---|
| **[`packages/sky_report`](packages/sky_report)** | Pure-Dart library. No Flutter imports; runs under `dart test`. |
| **[`sample/sky_report_sample`](sample/sky_report_sample)** | Flutter app: type a city, see everything the library returns. |

```dart
final sky = Sky(
  userAgent: 'myapp/1.0 (you@example.com)',
  cache: SkyCache.memory(),
);

final report = await sky.report(
  SkyLocation(lat: 64.84, lon: -147.72, name: 'Fairbanks'),
);

report.sun.dayLength;                  // 4:25:00
report.weather.current?.temperatureF;  // -2.0
report.moon?.phase;                    // MoonPhase.waningCrescent
report.toLocal(report.sun.sunrise!);   // 10:28 local to Fairbanks
```

<p align="center">
  <img src="sample/sky_report_sample/screenshots/ios-light.png" width="240" alt="iOS light">
  <img src="sample/sky_report_sample/screenshots/android-dark.png" width="240" alt="Android dark">
  <img src="sample/sky_report_sample/screenshots/android-polar-night.png" width="240" alt="Polar night">
</p>

## The two halves fail independently

Sun and moon data are computed on-device and work anywhere on Earth. Weather comes
from `api.weather.gov`, which covers the United States and its
territories only. Outside that, the weather half reports
`WeatherStatus.unavailable` with a typed reason and the sun and moon
are unaffected — nothing throws.

Every `DateTime` returned is UTC. `report.toLocal()` renders in the
*location's* zone, because the device's zone is the wrong one whenever
someone is looking at a town they are not standing in.

## Things it gets right that are easy to get wrong

**NWS reports the wrong time zone for two US points.** Adak comes back as
`America/Anchorage` when it keeps Hawaii–Aleutian time, and San Juan as
`America/New_York` when Puerto Rico is AST with no DST — correct in
summer, an hour off all winter. Both are corrected geographically before
the NWS value is trusted.

**`/points` returns HTTP 200 with a null grid for American Samoa**, not
the documented 404. A 200 is not on its own proof of coverage.

**Day length pairs an arc, not a calendar day.** Fairbanks on the June
solstice sets at 00:47 and rises again at 02:57 *on the same calendar
day*; that sunset closes the previous day's arc. Pairing by calendar
containment reports the longest day of the year as zero. It gives
21 h 50 m, against the almanac's 21 h 49 m.

**Polar days are a named kind, not a null.** `SunDayKind` distinguishes
`polarNight`, `midnightSun`, `riseOnly` and `setOnly`, and the app shows
"the sun does not rise today" with the date it returns rather than an em
dash where a time should be.

## Accuracy

Checked against published almanac values, not just self-consistency:

| Location | Date | This library | Almanac |
|---|---|---|---|
| Fairbanks | 2026-12-21 | 3 h 41 m, rise 10:58 | 3 h 41 m, rise 10:58 |
| Fairbanks | 2026-06-21 | 21 h 50 m | 21 h 49 m |
| Utqiaġvik | sun returns | 2027-01-23 | 22–23 Jan |

## Running it

```sh
# Library
cd packages/sky_report
dart pub get && dart analyze && dart test

# App
cd sample/sky_report_sample
flutter pub get && flutter analyze && flutter test   # 45 tests
flutter run --dart-define=CITY="Fairbanks, Alaska"
```

Both NWS and Nominatim require a `User-Agent` with a **real** contact
address and reject placeholders — Nominatim returns a flat 403 for
`example.com`. Set yours with `--dart-define=CONTACT=you@example.com`.

No test touches the network. The library's tests run against real NWS
payloads recorded across 13 locations spanning every US time zone,
committed under `packages/sky_report/test/fixtures/`.

## Attribution

Weather data from the **National Weather Service**, NOAA, US Department
of Commerce — a public domain US Government work, no API key required.
Place search by **OpenStreetMap / Nominatim**. Neither is guaranteed
available; do not present this data as authoritative for life-safety
decisions.
