# Changelog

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
