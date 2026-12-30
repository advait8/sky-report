# Changelog

## 0.3.0

Moon data, computed on-device like the sun, and more accurate sun times.
Every 0.2.0 API still works, but sun *values* change slightly; see below.

### Moon

- `SkyReport.moon` and `Sky.moonFor` return a `MoonDay`: phase name,
  position in the cycle, illuminated fraction, waxing or waning, moonrise and
  moonset for the local day, and the next ones when the day has none.
- New enums `MoonPhase` (eight phases) and `MoonDayKind` (`normal`,
  `neverRises`, `neverSets`, `onlyRise`, `onlySet`).
- `moonrise` and `moonset` are the events inside the local calendar day, so
  the moonset can be the earlier of the two. A new, quarter or full moon is
  named on the local day that contains it.
- `Sky.moonPositionAt` and `Sky.sunPositionAt` give altitude and azimuth at
  any instant, as a `SkyPosition`. `LunarPosition` is the calculator behind
  the moon's, and `SolarPosition` gains `positionAt` and `azimuthAt`.
- `SkyReport.moon` is null when decoding JSON that 0.2.0 wrote.
- No new dependency. The weather half and its failure handling are unchanged.

### Behaviour change: sun times are more accurate

`SolarPosition` now uses Meeus's solar theory instead of NOAA's shorter
approximation. Against Swiss Ephemeris, 0.2.0's sunrise and sunset were
typically 2.4 minutes out in Anchorage and 5.3 in Utqiaġvik, and up to 35
minutes at the edge of the polar night. They are now within a minute.

- Sunrise, sunset, civil twilight, solar noon and day length move by up to a
  few minutes, and more at the edges of polar night and midnight sun.
- Those edges can move by a day. At Utqiaġvik in 2026 the sun now returns on
  22 January rather than 23, and the midnight sun starts on 11 May rather
  than 12.

## 0.2.0

What an emergency-alerts screen needs from the NWS alert feed. Every
0.1.0 API still works; the one behaviour change is called out below.

### Alerts

- `WeatherAlert` gains `sent`, `url` (the message on api.weather.gov),
  `web`, `messageType`, `status`, `references`, `category`, `response`,
  `sender`, `eventCode`, `parameters`, `affectedZones` /
  `affectedZoneIds`, `ugcCodes`, `sameCodes`, `geometry` and `raw` (every
  property exactly as sent). Shortcuts `vtec`, `blockChannels` and
  `weaHandling` read the common parameters.
- New enums `AlertMessageType`, `AlertStatus`, `AlertCategory` and
  `AlertResponse`, and `AlertReference` for the earlier messages an update
  or cancel replaces.
- `headline`, `description` and `instruction` are now kept verbatim. 0.1.0
  trimmed their leading and trailing whitespace. Inner wraps and spacing
  were already kept. No recorded NWS alert has edge whitespace, so in
  practice nothing changes.
- `toJson`/`fromJson` carry every new field, including `raw` and
  `geometry`. 0.1.0 JSON still decodes, and the new fields take defaults.

### Behaviour change: tests and cancellations are filtered

`parseAlerts`, and so `NwsClient.alerts` and the alerts in a `SkyReport`,
now drop messages marked `Test`, `Exercise`, `System` or `Draft`, and
`Cancel` messages. In 0.1.0, NWS's routine "Test Message" came through as
an alert. A missing or unrecognised status is kept. Pass
`includeNonActual: true` and/or `includeCancels: true` to get them back.

### Area alerts, zones and geometry

- `NwsClient.alertsForArea('AK')` and `Sky.alertsForArea('AK')` fetch
  `/alerts/active?area=AK`. Cached under `alerts:area:AK` for
  `kAlertsTtl`. The `Sky` version returns a `WeatherResult` and never
  throws for network failures.
- `NwsClient.zone('AKZ795', type: 'forecast')` fetches
  `/zones/{type}/{id}` into an `NwsZone` with name and outline. Cached for
  the new `kZoneTtl` (7 days). This gives zone-only alerts a shape on a
  map.
- `GeoArea`, `GeoPolygon` and `GeoPoint` model GeoJSON Polygon and
  MultiPolygon in lat/lon order, with no geo dependency.
- `PointsData.forecastZone` and `PointsData.countyZone`, from `/points`,
  so saved places can be matched to alert zones.
- `Sky.client` exposes the underlying `NwsClient`, sharing its cache.

### Dependencies

- `timezone` widened to `>=0.9.4 <0.12.0`, so apps can move to current
  `flutter_local_notifications`. Tested against 0.9.4, 0.10.1 and 0.11.2.

### Docs

- The attribution section now says what an app showing official NWS
  alerts should do: show the agency's text verbatim, attribute it and
  link to the original. It still says this package is not an official
  warning source.

## 0.1.0

First release.

Combines on-device sun calculations with US National Weather Service data
into a single `SkyReport`. The two halves fail independently: sun data is
pure astronomy and is always present, while weather degrades to
`fresh` / `stale` / `unavailable` with a typed reason.

### Sun

- `SunDayKind` names the polar cases — `normal`, `polarNight`,
  `midnightSun`, `riseOnly`, `setOnly` — rather than returning nulls and
  leaving callers to infer which is which.
- `nextSunrise` and `nextSunset` report when the sun returns or departs
  during a continuous day, searching forward up to 120 days.
- `solarNoon` and civil twilight are populated even inside the polar
  night, where they are the only time-of-day signal available.
- Day length pairs each sunrise with the sunset that *follows* it, which
  may fall after local midnight. Pairing by calendar day instead reports
  Fairbanks' June solstice as zero daylight rather than 21 h 51 m.
- Event times come from a NOAA solar-position model with bisected horizon
  crossings. `package:daylight` supplies the `DayType` enum that
  distinguishes the midnight sun from the polar night, but not the times:
  it pins events to the UTC calendar date of its input, which misplaces
  Guam's sunset by a day, and it solves sunrise and sunset independently,
  which yields a sunset with no sunrise at the edge of the polar night.

Checked against published almanac values: Fairbanks on 2026-12-21 gives
3 h 42 m against an almanac 3 h 41 m, and the sun's return to Utqiaġvik
is computed as 2027-01-23 against a published 22–23 January.

### Weather

- Current conditions, hourly forecast, 7-day forecast and **all** alert
  types, not only winter ones.
- Alerts sorted by severity, then onset. An alert with no onset sorts
  last within its severity rather than first.
- SI values from NWS are converted to US customary units, and the raw SI
  values are kept alongside them.
- Observations walk down the station list: a reading older than two hours
  or with a null temperature is skipped, up to three stations.
- Independent calls run concurrently once `/points` resolves, and one
  failure never suppresses the others.

### Time zones

- Every returned `DateTime` is UTC; `SkyReport.toLocal` renders in the
  location's own zone.
- The NWS zone is corrected rather than trusted. NWS reports
  `America/Anchorage` for Adak, which keeps Hawaii–Aleutian time, and
  `America/New_York` for San Juan, which is AST with no DST — correct in
  summer and an hour off all winter.

### Coverage

NWS serves the United States and its territories only. Both the
documented `404` from `/points` and the undocumented `200` with a null
grid — which is what American Samoa returns — map to
`OutOfCoverageError`, with sun data unaffected.

### Caching

Pluggable `SkyCache`, with `memory()` and `none()` provided. Per-endpoint
TTLs, `Cache-Control` honoured when shorter, and payloads up to 12 hours
old replayed as `stale` after a network failure.
