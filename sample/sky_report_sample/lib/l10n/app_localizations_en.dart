// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Sky Report';

  @override
  String get searchHint => 'Enter a city';

  @override
  String get searchLabel => 'City name';

  @override
  String get searchButton => 'Search';

  @override
  String get clearButton => 'Clear search';

  @override
  String get refreshButton => 'Refresh';

  @override
  String get emptyTitle => 'Search for a city';

  @override
  String get emptyBody =>
      'Sun and moon times work anywhere on Earth. Weather comes from the US National Weather Service, so it covers the United States and its territories.';

  @override
  String get searchingLabel => 'Searching for places';

  @override
  String get loadingLabel => 'Loading report';

  @override
  String noResultsTitle(String query) {
    return 'No place called “$query”';
  }

  @override
  String get noResultsBody =>
      'Check the spelling, or try adding a state, like “Fairbanks, Alaska”.';

  @override
  String get pickPlaceTitle => 'Which one?';

  @override
  String pickPlaceBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places match',
      one: '1 place matches',
    );
    return '$_temp0';
  }

  @override
  String get offlineTitle => 'No connection';

  @override
  String get offlineBody => 'Check your network and try again.';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get retryButton => 'Try again';

  @override
  String get sunSectionTitle => 'Sun';

  @override
  String get sunriseLabel => 'Sunrise';

  @override
  String get sunsetLabel => 'Sunset';

  @override
  String get dayLengthLabel => 'Daylight';

  @override
  String get solarNoonLabel => 'Solar noon';

  @override
  String get civilTwilightLabel => 'Civil twilight';

  @override
  String dayLengthChangeLonger(String duration) {
    return '$duration longer than yesterday';
  }

  @override
  String dayLengthChangeShorter(String duration) {
    return '$duration shorter than yesterday';
  }

  @override
  String get dayLengthChangeSame => 'Same length as yesterday';

  @override
  String get polarNightTitle => 'Polar night';

  @override
  String get polarNightBody => 'The sun does not rise today.';

  @override
  String get midnightSunTitle => 'Midnight sun';

  @override
  String get midnightSunBody => 'The sun does not set today.';

  @override
  String get riseOnlyTitle => 'Sun rises, does not set';

  @override
  String get setOnlyTitle => 'Sun sets, does not rise';

  @override
  String sunReturns(String date, String time) {
    return 'Sun returns $date at $time';
  }

  @override
  String firstSunset(String date, String time) {
    return 'First sunset $date at $time';
  }

  @override
  String get positionNowLabel => 'Position now';

  @override
  String positionAbove(int degrees, String direction) {
    return '$degrees° above horizon, $direction';
  }

  @override
  String positionBelow(int degrees) {
    return '$degrees° below horizon';
  }

  @override
  String get moonSectionTitle => 'Moon';

  @override
  String get moonriseLabel => 'Moonrise';

  @override
  String get moonsetLabel => 'Moonset';

  @override
  String get moonPhaseNew => 'New moon';

  @override
  String get moonPhaseWaxingCrescent => 'Waxing crescent';

  @override
  String get moonPhaseFirstQuarter => 'First quarter';

  @override
  String get moonPhaseWaxingGibbous => 'Waxing gibbous';

  @override
  String get moonPhaseFull => 'Full moon';

  @override
  String get moonPhaseWaningGibbous => 'Waning gibbous';

  @override
  String get moonPhaseLastQuarter => 'Last quarter';

  @override
  String get moonPhaseWaningCrescent => 'Waning crescent';

  @override
  String moonLitWaxing(int percent) {
    return '$percent% lit, waxing';
  }

  @override
  String moonLitWaning(int percent) {
    return '$percent% lit, waning';
  }

  @override
  String moonPhaseExact(String time) {
    return 'Exact at $time';
  }

  @override
  String get moonNeverRises => 'Below the horizon all day';

  @override
  String get moonNeverSets => 'Above the horizon all day';

  @override
  String get moonNoRise => 'No moonrise today';

  @override
  String get moonNoSet => 'No moonset today';

  @override
  String nextMoonrise(String date, String time) {
    return 'Next moonrise $date at $time';
  }

  @override
  String nextMoonset(String date, String time) {
    return 'Next moonset $date at $time';
  }

  @override
  String get nowSectionTitle => 'Now';

  @override
  String feelsLike(String temperature) {
    return 'Feels like $temperature';
  }

  @override
  String get windLabel => 'Wind';

  @override
  String get humidityLabel => 'Humidity';

  @override
  String get windCalm => 'Calm';

  @override
  String observedAt(String station, String time) {
    return '$station · $time';
  }

  @override
  String get hourlySectionTitle => 'Next 24 hours';

  @override
  String get dailySectionTitle => '7-day forecast';

  @override
  String get alertsSectionTitle => 'Alerts';

  @override
  String get noAlerts => 'No active alerts';

  @override
  String alertCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active alerts',
      one: '1 active alert',
    );
    return '$_temp0';
  }

  @override
  String get severityExtreme => 'Extreme';

  @override
  String get severitySevere => 'Severe';

  @override
  String get severityModerate => 'Moderate';

  @override
  String get severityMinor => 'Minor';

  @override
  String get severityUnknown => 'Unknown severity';

  @override
  String alertRecommendedAction(String action) {
    return 'Recommended action: $action';
  }

  @override
  String get responseShelter => 'Shelter in place';

  @override
  String get responseEvacuate => 'Evacuate';

  @override
  String get responsePrepare => 'Prepare';

  @override
  String get responseExecute => 'Follow your plan';

  @override
  String get responseAvoid => 'Avoid the area';

  @override
  String get responseMonitor => 'Stay informed';

  @override
  String get responseAssess => 'Assess the situation';

  @override
  String get responseAllClear => 'All clear';

  @override
  String get alertOriginalLabel => 'Original alert on api.weather.gov';

  @override
  String alertIssued(String time) {
    return 'Issued $time';
  }

  @override
  String get weatherStaleTitle => 'Showing cached weather';

  @override
  String weatherStaleBody(String time) {
    return 'Last updated $time.';
  }

  @override
  String get weatherUnavailableTitle => 'Weather unavailable';

  @override
  String get weatherOutOfCoverage =>
      'The National Weather Service only covers the United States and its territories. Sun and moon times are still accurate.';

  @override
  String get weatherPartial => 'Some weather data could not be loaded.';

  @override
  String timeZoneLabel(String zone) {
    return 'Times shown in $zone';
  }

  @override
  String get attribution =>
      'Weather data from the US National Weather Service. Places from OpenStreetMap.';
}
