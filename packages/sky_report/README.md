# sky_report

Sun calculations and US National Weather Service data for a location,
combined into one result.

Pure Dart — no Flutter imports, runs under `dart test`.

```dart
final sky = Sky(
  userAgent: 'myapp-mobile/1.0 (contact@example.gov)',
  cache: SkyCache.memory(),
);

final report = await sky.report(
  SkyLocation(lat: 64.84, lon: -147.72, name: 'Fairbanks'),
);

report.sun.dayLength;                  // 3:41:00
report.sun.kind;                       // SunDayKind.normal
report.weather.current?.temperatureF;  // 9.0
report.weather.alerts;                 // sorted by severity, then onset
report.toLocal(report.sun.sunrise!);   // 10:26 local to Fairbanks
```

The two halves fail independently. Sun data is computed on-device and is
always present; weather may be fresh, stale or unavailable, and says
which.

```dart
final sun = sky.sunFor(location, date);       // synchronous, offline
final weather = await sky.weatherFor(location); // weather only
```

## Coverage

| Half | Coverage |
|---|---|
| Sun | Anywhere on Earth. Pure astronomy, no network. |
| Weather | **United States and its territories only** — `api.weather.gov`. |

Outside NWS coverage the weather half comes back as
`WeatherStatus.unavailable` with an `OutOfCoverageError`, and the sun half
is unaffected. Nothing throws.

Two distinct NWS responses mean "not covered", and both are handled:

- `404` from `/points` — the documented case, e.g. offshore or non-US.
- `200` from `/points` with a null `gridId` and null forecast URLs —
  which is what American Samoa actually returns. A 200 is not on its own
  proof of coverage.

## Time zones

**Every `DateTime` this package returns is UTC.** Use
`report.toLocal(utc)` to render in the location's own zone. Device local
time is the wrong answer whenever someone is looking at a town they are
not standing in — Alaska alone spans two zones.

The zone comes from NWS `/points`, but is **not trusted unconditionally**.
NWS reports the zone of the responsible forecast office rather than the
point, and gets it wrong in at least two places:

| Point | NWS says | Actually | Consequence of trusting NWS |
|---|---|---|---|
| Adak, AK (51.88, −176.65) | `America/Anchorage` | `America/Adak` | One hour off, year round |
| San Juan, PR (18.47, −66.11) | `America/New_York` | `America/Puerto_Rico` | Correct in summer, one hour off all winter |

Both are corrected geographically before the NWS value is consulted. A
value NWS supplies for anywhere else is used as-is; if it is missing or
unrecognised, a longitude rule fills in.

The sun "day" is the location's **local** calendar day, not the device's
and not UTC's.

## How polar days are represented

`SunDay.kind` is a `SunDayKind`:

| Kind | Meaning | `sunrise` / `sunset` | `dayLength` |
|---|---|---|---|
| `normal` | Rose and set | both set | sunset − sunrise |
| `polarNight` | Never rose | both null | `Duration.zero` |
| `midnightSun` | Never set | both null | 24 h |
| `riseOnly` | Rose, did not set | sunrise only | sunrise → end of local day |
| `setOnly` | Set, did not rise | sunset only | start of local day → sunset |

During `polarNight`, `nextSunrise` holds the sun's return; during
`midnightSun`, `nextSunset` holds its departure. Both search forward up to
120 days and are null otherwise.

`solarNoon` and civil twilight are populated even inside the polar night —
the sun still crosses the meridian, and civil dawn and dusk still happen.
That is usually the only usable "time of day" signal a polar-night UI has.

`dayLength` is reported as a flat 24 h for `midnightSun` even on the DST
transition days where the local day is really 23 or 25 hours long.

### Day length pairs an arc, not a calendar day

At high latitude near the June solstice the sun sets shortly after local
midnight and rises again the same morning. Fairbanks on 2026-06-21 has a
sunset at 00:48 and a sunrise at 02:56 **on the same calendar day**.

The 00:48 sunset closes the *previous* day's arc. So `dayLength` pairs
each sunrise with the sunset that *follows* it, which may land after
local midnight — giving 21 h 51 m, matching the published almanac. Pairing
by calendar containment instead would report a negative span and render
the longest day of the year as zero.

## Accuracy

Event times come from a NOAA solar-position model with bisected horizon
crossings, cross-checked against `package:daylight` and published almanac
values:

| Location | Date | This package | Almanac |
|---|---|---|---|
| Fairbanks | 2026-12-21 | 3 h 42 m, rise 10:57 | 3 h 41 m, rise 10:58 |
| Fairbanks | 2026-06-21 | 21 h 51 m | 21 h 49 m |
| Utqiaġvik | sun returns | 2027-01-23 | 22–23 Jan |

`package:daylight` agrees to within ~30 s wherever it is reliable, and is
used directly for the `DayType` enum that distinguishes the midnight sun
from the polar night. It is not used for event *times* because it solves
sunrise and sunset independently, which at the edge of the polar night
can yield a sunset with no sunrise, and because it pins events to the UTC
calendar date of the input, which misplaces them by a day at positive-UTC
longitudes such as Guam.

## Caching

Supply any `SkyCache`; `SkyCache.memory()` and `SkyCache.none()` ship with
the package, and the app supplies a Hive-backed one. Entries are plain
JSON, so any key-value store works.

| Data | Fresh for |
|---|---|
| `/points` and the station list | 7 days |
| Forecast and hourly forecast | 30 minutes |
| Station observations | 10 minutes |
| Active alerts | 5 minutes |

A `Cache-Control: max-age` or `Expires` header **shorter** than these is
honoured; a longer one never extends them.

When the network fails, a cached payload up to **12 hours** old is served
with `WeatherStatus.stale`, and `fetchedAt` reports when the data was
really retrieved — not when the cache was read. Past 12 hours the result
degrades to `WeatherStatus.unavailable`.

A cache that throws is treated as a cache miss. A broken cache never fails
a report.

## Network behaviour

- `User-Agent` and `Accept: application/geo+json` on every request. NWS
  returns 403 to callers that do not identify themselves, so `userAgent`
  is required and an empty one throws `ArgumentError`.
- **Coordinates are rounded to 2 decimals (~1 km) before any request or
  cache key.** `SkyLocation` rounds on construction, so a precise fix
  cannot leave the process even by accident.
- 10 s timeout per request. One retry with backoff on 5xx or a transport
  error. **4xx is never retried.**
- After `/points` resolves, the forecast, hourly forecast, observations
  and alerts calls run concurrently.
- One failing call never fails the whole report. Whatever succeeded comes
  back, with `status` and `error` set.
- Observations walk down the station list: an observation older than 2
  hours or with a null temperature is skipped, up to 3 stations.
- Fields are often `null` in NWS payloads. A missing field gives a null
  model field, never a throw.

## Attribution and terms

Weather data comes from the **National Weather Service**, NOAA, US
Department of Commerce, via `https://api.weather.gov`. It is a public
domain US Government work and requires no API key.

NWS asks that you identify your application in the `User-Agent` header
with a contact address, and reserves the right to block clients that do
not. Treat `userAgent` as required, not decorative.

The API is provided without warranty and is not guaranteed to be
available. **Do not present this data as an authoritative source for
life-safety decisions** — link users to weather.gov for official warnings.

See the [NWS API documentation](https://www.weather.gov/documentation/services-web-api).

Sun calculations are derived from NOAA's General Solar Position
Calculations and `package:daylight`, and are astronomical estimates: they
do not account for local terrain, which matters in a valley or a fjord.

## Testing

```sh
dart pub get
dart analyze
dart test
```

Tests run against real NWS payloads recorded on 2026-12-04/05 and
committed under `test/fixtures/` — 13 locations spanning every US time
zone, including the three that do not observe DST (Phoenix, Honolulu,
San Juan) and both sides of the antimeridian (Guam, American Samoa).
**No test touches the network.**

To re-record the fixtures, see `tool/`.

## Not in scope

UI widgets, geocoding, device location permissions, aurora (SWPC) data and
air quality. `SkyReport` is built so those can be added as new optional
named parameters without breaking callers.
