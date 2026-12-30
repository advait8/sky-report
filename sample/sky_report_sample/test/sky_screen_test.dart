/// Widget tests for the one screen.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sky_report/sky_report.dart';
import 'package:sky_report_sample/core/theme.dart';
import 'package:sky_report_sample/features/sky/bloc/sky_bloc.dart';
import 'package:sky_report_sample/features/sky/data/geocoding_repository.dart';
import 'package:sky_report_sample/features/sky/data/models/place.dart';
import 'package:sky_report_sample/features/sky/ui/sky_screen.dart';
import 'package:sky_report_sample/l10n/app_localizations.dart';

import 'support/fakes.dart';

void main() {
  late FakeGeocodingRepository geocoding;
  late FakeSkyRepository sky;

  setUp(() {
    geocoding = FakeGeocodingRepository();
    sky = FakeSkyRepository();
  });

  Widget wrap({
    ThemeData? theme,
    TextScaler textScaler = TextScaler.noScaling,
  }) =>
      BlocProvider<SkyBloc>(
        create: (_) => SkyBloc(geocoding: geocoding, sky: sky),
        child: MaterialApp(
          theme: theme ?? SkyTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: MediaQueryData(textScaler: textScaler),
            child: const SkyScreen(),
          ),
        ),
      );

  group('states', () {
    testWidgets('starts with guidance, not a blank screen', (tester) async {
      await tester.pumpWidget(wrap());
      expect(find.text('Search for a city'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('searching a single match shows the report', (tester) async {
      geocoding.results = <Place>[fairbanks];
      await tester.pumpWidget(wrap());

      await tester.enterText(find.byType(TextField), 'Fairbanks');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('Fairbanks, Alaska'), findsOneWidget);
      expect(find.text('Sun'), findsOneWidget);
      expect(find.text('Now'), findsOneWidget);
      expect(find.text('7°F'), findsOneWidget);
    });

    testWidgets('several matches show the picker', (tester) async {
      geocoding.results = <Place>[fairbanks, fairbanksWisconsin];
      await tester.pumpWidget(wrap());

      await tester.enterText(find.byType(TextField), 'Fairbanks');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('Which one?'), findsOneWidget);
      expect(find.text('Fairbanks, Alaska'), findsOneWidget);
      expect(find.text('Town of Fairbanks, Wisconsin'), findsOneWidget);

      await tester.tap(find.text('Town of Fairbanks, Wisconsin'));
      await tester.pumpAndSettle();
      expect(sky.requested.single, fairbanksWisconsin);
    });

    testWidgets('no match explains what to try next', (tester) async {
      await tester.pumpWidget(wrap());

      await tester.enterText(find.byType(TextField), 'Nowhereville');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      // The query is still in the search field, so match the message
      // itself rather than the bare query string.
      expect(find.textContaining('No place called'), findsOneWidget);
      expect(find.textContaining('adding a state'), findsOneWidget);
    });

    testWidgets('offline shows a retry affordance', (tester) async {
      geocoding.error =
          const GeocodingException('no network', isOffline: true);
      await tester.pumpWidget(wrap());

      await tester.enterText(find.byType(TextField), 'Fairbanks');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('No connection'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  group('sun presentation', () {
    Future<void> showKind(WidgetTester tester, SunDayKind kind) async {
      geocoding.results = <Place>[fairbanks];
      sky.result = buildReport(kind: kind);
      await tester.pumpWidget(wrap());
      await tester.enterText(find.byType(TextField), 'Fairbanks');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
    }

    testWidgets('polar night says so and names the sun\'s return',
        (tester) async {
      await showKind(tester, SunDayKind.polarNight);

      // An em dash where the sunrise should be would be ambiguous; the
      // absence of a sunrise is itself the information.
      expect(find.text('Polar night'), findsOneWidget);
      expect(find.text('The sun does not rise today.'), findsOneWidget);
      expect(find.textContaining('Sun returns'), findsOneWidget);
    });

    testWidgets('midnight sun names the first sunset', (tester) async {
      await showKind(tester, SunDayKind.midnightSun);

      expect(find.text('Midnight sun'), findsOneWidget);
      expect(find.textContaining('First sunset'), findsOneWidget);
    });

    testWidgets('a normal day shows sunrise and sunset', (tester) async {
      await showKind(tester, SunDayKind.normal);

      expect(find.text('Sunrise'), findsOneWidget);
      expect(find.text('Sunset'), findsOneWidget);
      expect(find.text('Daylight'), findsOneWidget);
    });

    testWidgets('rise-only is not rendered as a normal day', (tester) async {
      await showKind(tester, SunDayKind.riseOnly);

      expect(find.text('Sun rises, does not set'), findsOneWidget);
      expect(find.text('Sunset'), findsNothing);
    });
  });

  group('weather presentation', () {
    Future<void> show(WidgetTester tester, SkyReport report) async {
      geocoding.results = <Place>[fairbanks];
      sky.result = report;
      await tester.pumpWidget(wrap());
      await tester.enterText(find.byType(TextField), 'Fairbanks');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
    }

    /// Scrolls [finder] into view.
    ///
    /// The report is a lazily-built ListView, so the alerts card at the
    /// bottom has not been created until it is scrolled near.
    Future<void> scrollTo(WidgetTester tester, Finder finder) async {
      await tester.scrollUntilVisible(
        finder,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a fresh complete report shows no status banner',
        (tester) async {
      await show(tester, buildReport());
      // "Everything is fine" is noise.
      expect(find.text('Showing cached weather'), findsNothing);
      expect(find.text('Weather unavailable'), findsNothing);
    });

    testWidgets('stale weather is labelled with when it was fetched',
        (tester) async {
      await show(tester, buildReport(status: WeatherStatus.stale));
      expect(find.text('Showing cached weather'), findsOneWidget);
      expect(find.textContaining('Last updated'), findsOneWidget);
    });

    testWidgets('out of coverage still shows the sun section',
        (tester) async {
      await show(tester, buildReport(status: WeatherStatus.unavailable));

      expect(find.text('Weather unavailable'), findsOneWidget);
      expect(find.textContaining('only covers the United States'),
          findsOneWidget);
      // The half that does not need the network is still there.
      expect(find.text('Sun'), findsOneWidget);
      expect(find.text('Daylight'), findsOneWidget);
      expect(find.text('Now'), findsNothing);
    });

    testWidgets('no alerts is stated rather than left blank',
        (tester) async {
      await show(tester, buildReport());
      await scrollTo(tester, find.text('No active alerts'));
      expect(find.text('No active alerts'), findsOneWidget);
    });

    testWidgets('an alert shows its severity as text, not only colour',
        (tester) async {
      await show(tester, buildReport(alerts: <WeatherAlert>[buildAlert()]));
      await scrollTo(tester, find.text('Winter Storm Warning'));

      expect(find.text('Winter Storm Warning'), findsOneWidget);
      // Colour is never the sole signal.
      expect(find.text('SEVERE'), findsOneWidget);
      expect(find.text('1 active alert'), findsOneWidget);
    });

    testWidgets('tapping an alert reveals its instruction', (tester) async {
      await show(tester, buildReport(alerts: <WeatherAlert>[buildAlert()]));
      await scrollTo(tester, find.text('Winter Storm Warning'));

      expect(find.textContaining('Travel could be'), findsNothing);
      await tester.tap(find.text('Winter Storm Warning'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Travel could be'), findsOneWidget);
    });
  });

  group('alert details', () {
    final original = Uri.parse(
        'https://api.weather.gov/alerts/urn:oid:2.49.0.1.840.0.example.001.1');

    WeatherAlert detailed({AlertResponse response = AlertResponse.prepare}) =>
        buildAlert(
          response: response,
          // 13:00 AKST on the report's own day.
          sent: DateTime.utc(2026, 12, 4, 22),
          url: original,
        );

    Future<void> expand(WidgetTester tester, WeatherAlert alert) async {
      geocoding.results = <Place>[fairbanks];
      sky.result = buildReport(alerts: <WeatherAlert>[alert]);
      await tester.pumpWidget(wrap());
      await tester.enterText(find.byType(TextField), 'Fairbanks');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Winter Storm Warning'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Winter Storm Warning'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the recommended action, issued time and original link',
        (tester) async {
      await expand(tester, detailed());

      expect(find.text('Recommended action: Prepare'), findsOneWidget);
      // Local to Fairbanks (13:00 AKST), not UTC (22:00). Matched as a
      // prefix because intl puts a narrow no-break space before PM.
      expect(find.textContaining('Issued 1:00'), findsOneWidget);
      expect(find.text('Original alert on api.weather.gov'), findsOneWidget);
      expect(find.widgetWithText(SelectableText, original.toString()),
          findsOneWidget);
    });

    testWidgets('a response of None recommends nothing', (tester) async {
      await expand(tester, detailed(response: AlertResponse.none));
      expect(find.textContaining('Recommended action'), findsNothing);
    });

    testWidgets('an alert without the new fields shows no empty rows',
        (tester) async {
      await expand(tester, buildAlert());
      expect(find.textContaining('Recommended action'), findsNothing);
      expect(find.textContaining('Issued'), findsNothing);
      expect(find.byType(SelectableText), findsNothing);
    });
  });

  group('accessibility', () {
    testWidgets('renders in dark theme', (tester) async {
      geocoding.results = <Place>[fairbanks];
      await tester.pumpWidget(wrap(theme: SkyTheme.dark()));
      await tester.enterText(find.byType(TextField), 'Fairbanks');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('Sun'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('survives a 200% text scale without overflowing',
        (tester) async {
      geocoding.results = <Place>[fairbanks];
      sky.result = buildReport(alerts: <WeatherAlert>[buildAlert()]);
      await tester.pumpWidget(wrap(textScaler: const TextScaler.linear(2)));
      await tester.enterText(find.byType(TextField), 'Fairbanks');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      // A RenderFlex overflow throws in tests, so reaching here with no
      // exception means the layout reflowed rather than clipped.
      expect(tester.takeException(), isNull);
      expect(find.text('Sun'), findsOneWidget);
    });

    testWidgets('interactive targets meet the 48dp minimum', (tester) async {
      geocoding.results = <Place>[fairbanks, fairbanksWisconsin];
      await tester.pumpWidget(wrap());
      await tester.enterText(find.byType(TextField), 'Fairbanks');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('meets text contrast guidelines', (tester) async {
      geocoding.results = <Place>[fairbanks];
      await tester.pumpWidget(wrap());
      await tester.enterText(find.byType(TextField), 'Fairbanks');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('report content is labelled for screen readers',
        (tester) async {
      geocoding.results = <Place>[fairbanks];
      await tester.pumpWidget(wrap());
      await tester.enterText(find.byType(TextField), 'Fairbanks');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  });
}
