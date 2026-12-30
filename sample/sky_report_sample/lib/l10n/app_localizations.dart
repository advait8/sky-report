import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// Application name, shown in the app bar
  ///
  /// In en, this message translates to:
  /// **'Sky Report'**
  String get appTitle;

  /// Placeholder in the city search field
  ///
  /// In en, this message translates to:
  /// **'Enter a city'**
  String get searchHint;

  /// Accessibility label for the search field
  ///
  /// In en, this message translates to:
  /// **'City name'**
  String get searchLabel;

  /// No description provided for @searchButton.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchButton;

  /// No description provided for @clearButton.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearButton;

  /// No description provided for @refreshButton.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refreshButton;

  /// No description provided for @emptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Search for a city'**
  String get emptyTitle;

  /// No description provided for @emptyBody.
  ///
  /// In en, this message translates to:
  /// **'Sun and moon times work anywhere on Earth. Weather comes from the US National Weather Service, so it covers the United States and its territories.'**
  String get emptyBody;

  /// No description provided for @searchingLabel.
  ///
  /// In en, this message translates to:
  /// **'Searching for places'**
  String get searchingLabel;

  /// No description provided for @loadingLabel.
  ///
  /// In en, this message translates to:
  /// **'Loading report'**
  String get loadingLabel;

  /// No description provided for @noResultsTitle.
  ///
  /// In en, this message translates to:
  /// **'No place called “{query}”'**
  String noResultsTitle(String query);

  /// No description provided for @noResultsBody.
  ///
  /// In en, this message translates to:
  /// **'Check the spelling, or try adding a state, like “Fairbanks, Alaska”.'**
  String get noResultsBody;

  /// No description provided for @pickPlaceTitle.
  ///
  /// In en, this message translates to:
  /// **'Which one?'**
  String get pickPlaceTitle;

  /// No description provided for @pickPlaceBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 place matches} other{{count} places match}}'**
  String pickPlaceBody(int count);

  /// No description provided for @offlineTitle.
  ///
  /// In en, this message translates to:
  /// **'No connection'**
  String get offlineTitle;

  /// No description provided for @offlineBody.
  ///
  /// In en, this message translates to:
  /// **'Check your network and try again.'**
  String get offlineBody;

  /// No description provided for @errorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorTitle;

  /// No description provided for @retryButton.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retryButton;

  /// No description provided for @sunSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get sunSectionTitle;

  /// No description provided for @sunriseLabel.
  ///
  /// In en, this message translates to:
  /// **'Sunrise'**
  String get sunriseLabel;

  /// No description provided for @sunsetLabel.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get sunsetLabel;

  /// No description provided for @dayLengthLabel.
  ///
  /// In en, this message translates to:
  /// **'Daylight'**
  String get dayLengthLabel;

  /// No description provided for @solarNoonLabel.
  ///
  /// In en, this message translates to:
  /// **'Solar noon'**
  String get solarNoonLabel;

  /// No description provided for @civilTwilightLabel.
  ///
  /// In en, this message translates to:
  /// **'Civil twilight'**
  String get civilTwilightLabel;

  /// No description provided for @dayLengthChangeLonger.
  ///
  /// In en, this message translates to:
  /// **'{duration} longer than yesterday'**
  String dayLengthChangeLonger(String duration);

  /// No description provided for @dayLengthChangeShorter.
  ///
  /// In en, this message translates to:
  /// **'{duration} shorter than yesterday'**
  String dayLengthChangeShorter(String duration);

  /// No description provided for @dayLengthChangeSame.
  ///
  /// In en, this message translates to:
  /// **'Same length as yesterday'**
  String get dayLengthChangeSame;

  /// No description provided for @polarNightTitle.
  ///
  /// In en, this message translates to:
  /// **'Polar night'**
  String get polarNightTitle;

  /// No description provided for @polarNightBody.
  ///
  /// In en, this message translates to:
  /// **'The sun does not rise today.'**
  String get polarNightBody;

  /// No description provided for @midnightSunTitle.
  ///
  /// In en, this message translates to:
  /// **'Midnight sun'**
  String get midnightSunTitle;

  /// No description provided for @midnightSunBody.
  ///
  /// In en, this message translates to:
  /// **'The sun does not set today.'**
  String get midnightSunBody;

  /// No description provided for @riseOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Sun rises, does not set'**
  String get riseOnlyTitle;

  /// No description provided for @setOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Sun sets, does not rise'**
  String get setOnlyTitle;

  /// No description provided for @sunReturns.
  ///
  /// In en, this message translates to:
  /// **'Sun returns {date} at {time}'**
  String sunReturns(String date, String time);

  /// No description provided for @firstSunset.
  ///
  /// In en, this message translates to:
  /// **'First sunset {date} at {time}'**
  String firstSunset(String date, String time);

  /// Label above where the sun or moon is in the sky
  ///
  /// In en, this message translates to:
  /// **'Position now'**
  String get positionNowLabel;

  /// No description provided for @positionAbove.
  ///
  /// In en, this message translates to:
  /// **'{degrees}° above horizon, {direction}'**
  String positionAbove(int degrees, String direction);

  /// No description provided for @positionBelow.
  ///
  /// In en, this message translates to:
  /// **'{degrees}° below horizon'**
  String positionBelow(int degrees);

  /// No description provided for @moonSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Moon'**
  String get moonSectionTitle;

  /// No description provided for @moonriseLabel.
  ///
  /// In en, this message translates to:
  /// **'Moonrise'**
  String get moonriseLabel;

  /// No description provided for @moonsetLabel.
  ///
  /// In en, this message translates to:
  /// **'Moonset'**
  String get moonsetLabel;

  /// No description provided for @moonPhaseNew.
  ///
  /// In en, this message translates to:
  /// **'New moon'**
  String get moonPhaseNew;

  /// No description provided for @moonPhaseWaxingCrescent.
  ///
  /// In en, this message translates to:
  /// **'Waxing crescent'**
  String get moonPhaseWaxingCrescent;

  /// No description provided for @moonPhaseFirstQuarter.
  ///
  /// In en, this message translates to:
  /// **'First quarter'**
  String get moonPhaseFirstQuarter;

  /// No description provided for @moonPhaseWaxingGibbous.
  ///
  /// In en, this message translates to:
  /// **'Waxing gibbous'**
  String get moonPhaseWaxingGibbous;

  /// No description provided for @moonPhaseFull.
  ///
  /// In en, this message translates to:
  /// **'Full moon'**
  String get moonPhaseFull;

  /// No description provided for @moonPhaseWaningGibbous.
  ///
  /// In en, this message translates to:
  /// **'Waning gibbous'**
  String get moonPhaseWaningGibbous;

  /// No description provided for @moonPhaseLastQuarter.
  ///
  /// In en, this message translates to:
  /// **'Last quarter'**
  String get moonPhaseLastQuarter;

  /// No description provided for @moonPhaseWaningCrescent.
  ///
  /// In en, this message translates to:
  /// **'Waning crescent'**
  String get moonPhaseWaningCrescent;

  /// No description provided for @moonLitWaxing.
  ///
  /// In en, this message translates to:
  /// **'{percent}% lit, waxing'**
  String moonLitWaxing(int percent);

  /// No description provided for @moonLitWaning.
  ///
  /// In en, this message translates to:
  /// **'{percent}% lit, waning'**
  String moonLitWaning(int percent);

  /// When today's new, quarter or full moon happens
  ///
  /// In en, this message translates to:
  /// **'Exact at {time}'**
  String moonPhaseExact(String time);

  /// No description provided for @moonNeverRises.
  ///
  /// In en, this message translates to:
  /// **'Below the horizon all day'**
  String get moonNeverRises;

  /// No description provided for @moonNeverSets.
  ///
  /// In en, this message translates to:
  /// **'Above the horizon all day'**
  String get moonNeverSets;

  /// No description provided for @moonNoRise.
  ///
  /// In en, this message translates to:
  /// **'No moonrise today'**
  String get moonNoRise;

  /// No description provided for @moonNoSet.
  ///
  /// In en, this message translates to:
  /// **'No moonset today'**
  String get moonNoSet;

  /// No description provided for @nextMoonrise.
  ///
  /// In en, this message translates to:
  /// **'Next moonrise {date} at {time}'**
  String nextMoonrise(String date, String time);

  /// No description provided for @nextMoonset.
  ///
  /// In en, this message translates to:
  /// **'Next moonset {date} at {time}'**
  String nextMoonset(String date, String time);

  /// No description provided for @nowSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get nowSectionTitle;

  /// No description provided for @feelsLike.
  ///
  /// In en, this message translates to:
  /// **'Feels like {temperature}'**
  String feelsLike(String temperature);

  /// No description provided for @windLabel.
  ///
  /// In en, this message translates to:
  /// **'Wind'**
  String get windLabel;

  /// No description provided for @humidityLabel.
  ///
  /// In en, this message translates to:
  /// **'Humidity'**
  String get humidityLabel;

  /// No description provided for @windCalm.
  ///
  /// In en, this message translates to:
  /// **'Calm'**
  String get windCalm;

  /// No description provided for @observedAt.
  ///
  /// In en, this message translates to:
  /// **'{station} · {time}'**
  String observedAt(String station, String time);

  /// No description provided for @hourlySectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Next 24 hours'**
  String get hourlySectionTitle;

  /// No description provided for @dailySectionTitle.
  ///
  /// In en, this message translates to:
  /// **'7-day forecast'**
  String get dailySectionTitle;

  /// No description provided for @alertsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get alertsSectionTitle;

  /// No description provided for @noAlerts.
  ///
  /// In en, this message translates to:
  /// **'No active alerts'**
  String get noAlerts;

  /// No description provided for @alertCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 active alert} other{{count} active alerts}}'**
  String alertCount(int count);

  /// No description provided for @severityExtreme.
  ///
  /// In en, this message translates to:
  /// **'Extreme'**
  String get severityExtreme;

  /// No description provided for @severitySevere.
  ///
  /// In en, this message translates to:
  /// **'Severe'**
  String get severitySevere;

  /// No description provided for @severityModerate.
  ///
  /// In en, this message translates to:
  /// **'Moderate'**
  String get severityModerate;

  /// No description provided for @severityMinor.
  ///
  /// In en, this message translates to:
  /// **'Minor'**
  String get severityMinor;

  /// No description provided for @severityUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown severity'**
  String get severityUnknown;

  /// The action NWS recommends for an alert, e.g. Evacuate
  ///
  /// In en, this message translates to:
  /// **'Recommended action: {action}'**
  String alertRecommendedAction(String action);

  /// No description provided for @responseShelter.
  ///
  /// In en, this message translates to:
  /// **'Shelter in place'**
  String get responseShelter;

  /// No description provided for @responseEvacuate.
  ///
  /// In en, this message translates to:
  /// **'Evacuate'**
  String get responseEvacuate;

  /// No description provided for @responsePrepare.
  ///
  /// In en, this message translates to:
  /// **'Prepare'**
  String get responsePrepare;

  /// No description provided for @responseExecute.
  ///
  /// In en, this message translates to:
  /// **'Follow your plan'**
  String get responseExecute;

  /// No description provided for @responseAvoid.
  ///
  /// In en, this message translates to:
  /// **'Avoid the area'**
  String get responseAvoid;

  /// No description provided for @responseMonitor.
  ///
  /// In en, this message translates to:
  /// **'Stay informed'**
  String get responseMonitor;

  /// No description provided for @responseAssess.
  ///
  /// In en, this message translates to:
  /// **'Assess the situation'**
  String get responseAssess;

  /// No description provided for @responseAllClear.
  ///
  /// In en, this message translates to:
  /// **'All clear'**
  String get responseAllClear;

  /// Label above the selectable link to the alert as NWS published it
  ///
  /// In en, this message translates to:
  /// **'Original alert on api.weather.gov'**
  String get alertOriginalLabel;

  /// No description provided for @alertIssued.
  ///
  /// In en, this message translates to:
  /// **'Issued {time}'**
  String alertIssued(String time);

  /// No description provided for @weatherStaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Showing cached weather'**
  String get weatherStaleTitle;

  /// No description provided for @weatherStaleBody.
  ///
  /// In en, this message translates to:
  /// **'Last updated {time}.'**
  String weatherStaleBody(String time);

  /// No description provided for @weatherUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Weather unavailable'**
  String get weatherUnavailableTitle;

  /// No description provided for @weatherOutOfCoverage.
  ///
  /// In en, this message translates to:
  /// **'The National Weather Service only covers the United States and its territories. Sun and moon times are still accurate.'**
  String get weatherOutOfCoverage;

  /// No description provided for @weatherPartial.
  ///
  /// In en, this message translates to:
  /// **'Some weather data could not be loaded.'**
  String get weatherPartial;

  /// No description provided for @timeZoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Times shown in {zone}'**
  String timeZoneLabel(String zone);

  /// No description provided for @attribution.
  ///
  /// In en, this message translates to:
  /// **'Weather data from the US National Weather Service. Places from OpenStreetMap.'**
  String get attribution;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
