/// Sun and moon calculations and US National Weather Service data for a
/// location, combined into one report.
///
/// The sun and moon run on-device and work anywhere on Earth. The weather
/// half comes from `api.weather.gov`, which covers the United States and
/// its territories only; elsewhere the weather half reports
/// [WeatherStatus.unavailable] and the sun and moon are unaffected.
///
/// ```dart
/// final sky = Sky(
///   userAgent: 'myapp-mobile/1.0 (contact@example.gov)',
///   cache: SkyCache.memory(),
/// );
///
/// final report = await sky.report(
///   SkyLocation(lat: 64.84, lon: -147.72, name: 'Fairbanks'),
/// );
///
/// print(report.sun.dayLength);
/// print(report.moon?.phase);
/// print(report.weather.current?.temperatureF);
/// ```
///
/// Every [DateTime] returned is UTC. Use `SkyReport.toLocal` to render it
/// in the location's own zone rather than the device's.
library sky_report;

export 'src/cache/sky_cache.dart' show CachedEntry, SkyCache, kMaxStaleAge;
export 'src/errors.dart'
    show
        HttpStatusError,
        NetworkError,
        OutOfCoverageError,
        ParseError,
        PartialFailureError,
        SkyError,
        TimeoutError;
export 'src/models/geo.dart' show GeoArea, GeoAreaType, GeoPoint, GeoPolygon;
export 'src/models/moon_day.dart' show MoonDay, MoonDayKind, MoonPhase;
export 'src/models/sky_location.dart' show SkyLocation, kCoordinatePrecision;
export 'src/models/sky_position.dart' show SkyPosition;
export 'src/models/sky_report.dart' show SkyReport;
export 'src/models/sun_day.dart' show SunDay, SunDayKind;
export 'src/models/weather.dart'
    show
        AlertCategory,
        AlertCertainty,
        AlertMessageType,
        AlertReference,
        AlertResponse,
        AlertSeverity,
        AlertStatus,
        AlertUrgency,
        CurrentConditions,
        ForecastPeriod,
        WeatherAlert,
        WeatherResult,
        WeatherStatus;
export 'src/models/zone.dart' show NwsZone, NwsZoneRef;
export 'src/moon/lunar_position.dart' show LunarPosition;
export 'src/nws/nws_client.dart'
    show
        NwsClient,
        NwsPayload,
        Timestamped,
        kAlertsTtl,
        kForecastTtl,
        kMaxObservationAge,
        kMaxStationAttempts,
        kNwsBaseUri,
        kObservationTtl,
        kPointsTtl,
        kNwsZoneTypes,
        kRequestTimeout,
        kZoneTtl;
export 'src/nws/nws_parsers.dart'
    show
        PointsData,
        parseAlerts,
        parseForecastPeriods,
        parseObservation,
        parsePoints,
        parseStationIds,
        parseZone;
export 'src/sky.dart' show Sky;
export 'src/sun/solar_position.dart'
    show SolarPosition, SunCrossing, kCivilAltitude, kOfficialAltitude;
export 'src/sun/sun_calculator.dart'
    show SunCalculator, kContinuousDaySearchHorizonDays;
export 'src/time/time_zones.dart'
    show
        kAlaskaZone,
        kAleutianBoundaryLon,
        kAleutianZone,
        localDateOf,
        resolveTimeZone,
        startOfLocalDayUtc,
        toZone;
export 'src/units.dart'
    show
        celsiusToFahrenheit,
        degreesToCompass,
        kmhToMph,
        speedToMph,
        temperatureToFahrenheit;
