# sky_report

Sun and moon calculations and US National Weather Service data for a location,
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
report.toLocal(report.sun.sunrise!);   // 10:58 local to Fairbanks
report.moon?.phase;                    // MoonPhase.waxingGibbous
report.moon?.illuminatedFraction;      // 0.93
```

The two halves fail independently. Sun and moon data are computed on-device
and are always present; weather may be fresh, stale or unavailable, and says
which.

```dart
final sun = sky.sunFor(location, date);       // synchronous, offline
final moon = sky.moonFor(location, date);     // synchronous, offline
final weather = await sky.weatherFor(location); // weather only
```

## Moon

`report.moon` is a `MoonDay` for the same local day as `report.sun`. All
times are UTC; `report.toLocal` converts them.

| Field | Meaning |
|---|---|
| `phase` | One of eight `MoonPhase` names, for the day. |
| `phaseFraction` | Position in the cycle, 0 to 1: 0 new, 0.25 first quarter, 0.5 full, 0.75 last quarter. |
| `illuminatedFraction` | How much of the disc is lit, 0 to 1. |
| `isWaxing`, `isWaning` | Whether the lit part is growing or shrinking. |
| `instant` | The moment those fractions describe: now for today, local noon for any other date. |
| `principalPhaseAt` | When the new, quarter or full moon happens, on a day that has one. |
| `moonrise`, `moonset` | The first of each inside the local calendar day, or null. |
| `kind` | `normal`, `neverRises`, `neverSets`, `onlyRise`, `onlySet`. |
| `nextMoonrise`, `nextMoonset` | The next one after today, when today has none. |

It is null only in a report you built yourself without one, or decoded from
JSON that 0.2.0 wrote.

Three things differ from the sun:

- **Moonset can come before moonrise.** Both are the events inside the
  calendar day, as almanacs list them. An evening moonrise is followed by a
  moonset on the *next* day. (`SunDay` instead pairs each sunrise with the
  sunset that follows it.)
- **`onlyRise` and `onlySet` are ordinary.** The moon rises about 50 minutes
  later each day, so about once a month, everywhere, a day has no moonrise,
  and another has no moonset.
- **"Full moon" lasts one local day**, the one that contains the exact
  moment, as on a printed calendar. The nights either side are gibbous even
  though the disc still looks full; use `illuminatedFraction` to draw it.

### Placing the sun and moon in a sky

```dart
final moon = sky.moonPositionAt(location);          // now
final sun = sky.sunPositionAt(location, instant);   // or any instant
moon.altitude;   // degrees above the horizon, negative below
moon.azimuth;    // degrees clockwise from true north
```

Altitudes are for the centre of the disc without refraction, so at moonrise
and sunrise they read about −0.8°, not zero. The moon's are corrected for
parallax.

## Alerts

`report.weather.alerts` holds the active alerts for the point. Every event
type is kept, not only winter ones. They are sorted by severity, then onset.

For a whole state or marine area, use `alertsForArea`:

```dart
final ak = await sky.alertsForArea('AK');   // WeatherResult, never throws
for (final alert in ak.alerts) { ... }
```

### What a `WeatherAlert` carries

| Field | From the NWS feature | Notes |
|---|---|---|
| `id` | `properties.id` | The CAP identifier (`urn:oid:…`). Each update gets a new one. |
| `url` | `properties['@id']`, else feature `id` | The message on api.weather.gov. Link to it as the original. |
| `web` | `properties.web` | Currently always `http://www.weather.gov`. |
| `sent` | `sent`, else `effective` | Issued time, UTC. |
| `onset`, `ends`, `expires` | same | UTC. `onset` falls back to `effective`. |
| `headline`, `description`, `instruction` | same | **Verbatim**: NWS's hard line wraps, blank lines and double spaces are kept. |
| `messageType` | `messageType` | `alert`, `update`, `cancel`. |
| `status` | `status` | `actual`, `test`, `exercise`, `system`, `draft`. |
| `references` | `references` | The earlier messages an update or cancel replaces. |
| `category`, `response` | same | `response` is the recommended action, e.g. `evacuate`, `shelter`, `allClear`. |
| `sender`, `senderName` | same | |
| `eventCode` | `eventCode` | e.g. `{'SAME': ['BZW'], 'NationalWeatherService': ['BZW']}`. |
| `parameters` | `parameters` | Every CAP parameter as a list of strings. Shortcuts: `vtec`, `blockChannels`, `weaHandling`. |
| `affectedZones`, `affectedZoneIds` | `affectedZones` | Zone references (`forecast/AKZ795`, `county/CAC053`). |
| `ugcCodes`, `sameCodes` | `geocode.UGC`, `geocode.SAME` | |
| `geometry` | feature `geometry` | A `GeoArea` of polygons in lat/lon (GeoJSON order is lon, lat). **Null for most alerts**, which are defined by zones only. |
| `raw` | `properties` | Every property exactly as sent, for a "what the feed sends" view. |

`toJson`/`fromJson` carry all of it, including `raw` and `geometry`.
JSON written by 0.1.0 still decodes; the newer fields take defaults.

### Tests, exercises and cancellations

`parseAlerts`, `NwsClient.alerts`, `NwsClient.alertsForArea` and
`Sky.alertsForArea` drop messages marked `Test`, `Exercise`, `System` or
`Draft`, and `Cancel` messages, by default. NWS sends a routine
"Test Message" that would otherwise show up as an alert. A message with a
missing or unrecognised status is **kept**: on a safety feed, wrongly
hiding a real warning is the worse mistake.

Only CAP `Cancel` messages are dropped. When NWS ends part of an event
early, it often sends an `Update` whose VTEC action is `CAN` or `EXP`
(the headline reads like "WIND ADVISORY WILL EXPIRE AT NOON"). That
message is still in the active feed and is kept. Read `vtec` if you need
to tell them apart.

Pass `includeCancels: true` to see cancellations, for example to clear an
alert you already showed (match `references[].identifier` against the
`id` you stored). Pass `includeNonActual: true` to see everything.

### Outlines for zone-only alerts

Most alerts have no polygon. To draw one, fetch its zones:

```dart
for (final ref in alert.affectedZones) {
  final zone = await sky.client.zone(ref.id, type: ref.type);
  zone.value.geometry;   // GeoArea, usually a MultiPolygon on the coast
}
```

Zones are cached for 7 days.

### Matching saved places to alerts

`/points` already says which zones a point is in:

```dart
final points = (await sky.client.points(place)).value;
points.forecastZone;   // NwsZoneRef forecast/AKZ844
points.countyZone;     // NwsZoneRef county/AKC090

final mine = {points.forecastZone?.id, points.countyZone?.id};
final affected = ak.alerts.where(
  (a) => a.affectedZoneIds.any(mine.contains),
);
```

Check both zones. Most alerts list forecast zones, but some, flash
flood warnings among them, list county zones only.

### Wireless Emergency Alerts

A phone may already have sounded an alert through Wireless Emergency
Alerts (WEA, called CMAS in CAP). The feed carries some signs of this.
`blockChannels` lists the channels a message must **not** go out on, so a
message that does not block `CMAS` may have reached phones.
`weaHandling` (e.g. `['Imminent Threat']`) appears on messages flagged
for WEA. On some of them, `parameters['CMAMtext']` holds the text sent
to phones. These are hints, not delivery receipts. This package exposes
them and leaves the decision to you.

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
sunset at 00:47 and a sunrise at 02:57 **on the same calendar day**.

The 00:47 sunset closes the *previous* day's arc. So `dayLength` pairs
each sunrise with the sunset that *follows* it, which may land after
local midnight — giving 21 h 50 m, matching the published almanac. Pairing
by calendar containment instead would report a negative span and render
the longest day of the year as zero.

## Accuracy

Sun and moon positions follow Jean Meeus, *Astronomical Algorithms*, and
rise and set times are where those positions cross the horizon. The tests
compare every event of 2026 in Anchorage, Utqiaġvik, Juneau, Kodiak and Guam
with Swiss Ephemeris: moonrise and moonset agree within 30 seconds, sunrise
and sunset within a minute, and new, quarter and full moons within three
minutes. Against published almanac values:

| Location | Date | This package | Almanac |
|---|---|---|---|
| Fairbanks | 2026-12-21 | 3 h 41 m, rise 10:58 | 3 h 41 m, rise 10:58 |
| Fairbanks | 2026-06-21 | 21 h 50 m | 21 h 49 m |
| Utqiaġvik | sun returns | 2027-01-23 | 22–23 Jan |

Real refraction varies with the weather, so an observed rise or set can be
minutes away from any computed one, most of all where the sun or moon skims
the horizon.

`package:daylight` is used for the `DayType` enum that distinguishes the midnight sun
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
| Active alerts, per point (`alerts:{lat},{lon}`) | 5 minutes |
| Active alerts, per area (`alerts:area:{AREA}`) | 5 minutes |
| Zones (`zone:{type}:{id}`) | 7 days |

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
available, timely or complete. **This package is not an official warning
source.** It relays NWS alerts. It does not issue, check or guarantee
delivery of them, and it can be minutes behind or simply down when it
matters.

If your app shows alerts, show the agency's own words. Use `headline`,
`description` and `instruction` as they come, attribute them to the issuing
office (`senderName`), and link to the original (`url`). Don't let your
app become someone's only route to a warning: point people to Wireless
Emergency Alerts, NOAA Weather Radio, local media and weather.gov.

See the [NWS API documentation](https://www.weather.gov/documentation/services-web-api).

Sun and moon calculations are derived from Jean Meeus, *Astronomical
Algorithms*, and `package:daylight`, and are astronomical estimates: they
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
Statewide Alaska alerts, a zone and a point in it were recorded on
2026-12-30. Astronomy reference values come from Swiss Ephemeris.
**No test touches the network.**

To re-record the fixtures, see `tool/`.

## Not in scope

UI widgets, geocoding, device location permissions, aurora (SWPC) data and
air quality. `SkyReport` is built so those can be added as new optional
named parameters without breaking callers.
