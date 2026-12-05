/// BLoC behaviour: the search → disambiguate → report flow.
library;

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sky_report/sky_report.dart';
import 'package:sky_report_sample/features/sky/bloc/sky_bloc.dart';
import 'package:sky_report_sample/features/sky/data/geocoding_repository.dart';
import 'package:sky_report_sample/features/sky/data/models/place.dart';

import 'support/fakes.dart';

void main() {
  late FakeGeocodingRepository geocoding;
  late FakeSkyRepository sky;

  setUp(() {
    geocoding = FakeGeocodingRepository();
    sky = FakeSkyRepository();
  });

  SkyBloc build() => SkyBloc(geocoding: geocoding, sky: sky);

  group('search', () {
    blocTest<SkyBloc, SkyState>(
      'a single match skips the picker and loads straight through',
      setUp: () => geocoding.results = <Place>[fairbanks],
      build: build,
      act: (SkyBloc bloc) => bloc.add(const SearchSubmitted('Fairbanks')),
      expect: () => <Matcher>[
        isA<SkySearching>(),
        isA<SkyLoadingReport>(),
        isA<SkyLoaded>(),
      ],
      verify: (_) {
        expect(sky.requested.single, fairbanks);
      },
    );

    blocTest<SkyBloc, SkyState>(
      'several matches stop at the picker without fetching a report',
      setUp: () =>
          geocoding.results = <Place>[fairbanks, fairbanksWisconsin],
      build: build,
      act: (SkyBloc bloc) => bloc.add(const SearchSubmitted('Fairbanks')),
      expect: () => <Matcher>[
        isA<SkySearching>(),
        isA<SkyPlaceOptions>().having(
          (SkyPlaceOptions s) => s.places, 'places', hasLength(2)),
      ],
      verify: (_) {
        // Guessing between two Fairbankses would be wrong half the time,
        // so nothing is fetched until the user chooses.
        expect(sky.requested, isEmpty);
      },
    );

    blocTest<SkyBloc, SkyState>(
      'no matches reports the query back',
      build: build,
      act: (SkyBloc bloc) => bloc.add(const SearchSubmitted('Nowhereville')),
      expect: () => <Matcher>[
        isA<SkySearching>(),
        isA<SkyNoResults>()
            .having((SkyNoResults s) => s.query, 'query', 'Nowhereville'),
      ],
    );

    blocTest<SkyBloc, SkyState>(
      'an empty query resets rather than searching',
      build: build,
      act: (SkyBloc bloc) => bloc.add(const SearchSubmitted('   ')),
      expect: () => <Matcher>[isA<SkyInitial>()],
      verify: (_) => expect(geocoding.queries, isEmpty),
    );

    blocTest<SkyBloc, SkyState>(
      'an offline geocoder surfaces as an offline failure',
      setUp: () => geocoding.error =
          const GeocodingException('no network', isOffline: true),
      build: build,
      act: (SkyBloc bloc) => bloc.add(const SearchSubmitted('Fairbanks')),
      expect: () => <Matcher>[
        isA<SkySearching>(),
        isA<SkyFailure>().having(
          (SkyFailure s) => s.kind, 'kind', SkyFailureKind.offline),
      ],
    );

    blocTest<SkyBloc, SkyState>(
      'a non-network geocoder error is not reported as offline',
      setUp: () => geocoding.error = const GeocodingException('bad request'),
      build: build,
      act: (SkyBloc bloc) => bloc.add(const SearchSubmitted('Fairbanks')),
      expect: () => <Matcher>[
        isA<SkySearching>(),
        isA<SkyFailure>().having(
          (SkyFailure s) => s.kind, 'kind', SkyFailureKind.unexpected),
      ],
    );
  });

  group('selection', () {
    blocTest<SkyBloc, SkyState>(
      'picking a place loads its report',
      build: build,
      act: (SkyBloc bloc) => bloc.add(const PlaceSelected(fairbanksWisconsin)),
      expect: () => <Matcher>[
        isA<SkyLoadingReport>(),
        isA<SkyLoaded>(),
      ],
      verify: (_) => expect(sky.requested.single, fairbanksWisconsin),
    );

    blocTest<SkyBloc, SkyState>(
      'unavailable weather is still a loaded state',
      setUp: () => sky.result =
          buildReport(status: WeatherStatus.unavailable),
      build: build,
      act: (SkyBloc bloc) => bloc.add(const PlaceSelected(fairbanks)),
      expect: () => <Matcher>[
        isA<SkyLoadingReport>(),
        // Sun data always succeeds, so there is always something to show;
        // a missing weather half is not a failed screen.
        isA<SkyLoaded>().having(
          (SkyLoaded s) => s.report.weather.status,
          'status',
          WeatherStatus.unavailable,
        ),
      ],
    );

    blocTest<SkyBloc, SkyState>(
      'an unexpected throw becomes a failure that remembers the place',
      setUp: () => sky.error = StateError('boom'),
      build: build,
      act: (SkyBloc bloc) => bloc.add(const PlaceSelected(fairbanks)),
      expect: () => <Matcher>[
        isA<SkyLoadingReport>(),
        isA<SkyFailure>()
            .having((SkyFailure s) => s.place, 'place', fairbanks),
      ],
    );
  });

  group('refresh', () {
    blocTest<SkyBloc, SkyState>(
      'keeps the old report visible while refreshing',
      build: build,
      seed: () => SkyLoaded(fairbanks, buildReport()),
      act: (SkyBloc bloc) => bloc.add(const ReportRefreshed()),
      expect: () => <Matcher>[
        // Showing a spinner over content the user is reading is worse
        // than showing slightly old content.
        isA<SkyLoaded>()
            .having((SkyLoaded s) => s.isRefreshing, 'isRefreshing', true),
        isA<SkyLoaded>()
            .having((SkyLoaded s) => s.isRefreshing, 'isRefreshing', false),
      ],
    );

    blocTest<SkyBloc, SkyState>(
      'a failed refresh keeps the previous report rather than erroring',
      setUp: () => sky.error = StateError('boom'),
      build: build,
      seed: () => SkyLoaded(fairbanks, buildReport()),
      act: (SkyBloc bloc) => bloc.add(const ReportRefreshed()),
      errors: () => <Matcher>[isA<StateError>()],
      expect: () => <Matcher>[
        isA<SkyLoaded>()
            .having((SkyLoaded s) => s.isRefreshing, 'isRefreshing', true),
        isA<SkyLoaded>()
            .having((SkyLoaded s) => s.isRefreshing, 'isRefreshing', false),
      ],
    );

    blocTest<SkyBloc, SkyState>(
      'retrying after a failure reloads the same place',
      build: build,
      seed: () => const SkyFailure(
          SkyFailureKind.unexpected, 'boom', place: fairbanks),
      act: (SkyBloc bloc) => bloc.add(const ReportRefreshed()),
      expect: () => <Matcher>[
        isA<SkyLoadingReport>(),
        isA<SkyLoaded>(),
      ],
    );

    blocTest<SkyBloc, SkyState>(
      'refreshing with nothing loaded does nothing',
      build: build,
      act: (SkyBloc bloc) => bloc.add(const ReportRefreshed()),
      expect: () => <Matcher>[],
    );
  });

  blocTest<SkyBloc, SkyState>(
    'clearing the field returns to the initial state',
    build: build,
    seed: () => SkyLoaded(fairbanks, buildReport()),
    act: (SkyBloc bloc) => bloc.add(const SearchCleared()),
    expect: () => <Matcher>[isA<SkyInitial>()],
  );
}
