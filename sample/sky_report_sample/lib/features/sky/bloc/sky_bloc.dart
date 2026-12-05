/// The one BLoC behind the one screen.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sky_report/sky_report.dart';

import '../data/geocoding_repository.dart';
import '../data/models/place.dart';
import '../data/sky_repository.dart';

part 'sky_event.dart';
part 'sky_state.dart';

/// Drives the search → disambiguate → report flow.
///
/// Neither repository is called from the UI; the BLoC owns both, and the
/// UI only emits events.
class SkyBloc extends Bloc<SkyEvent, SkyState> {
  /// Creates a [SkyBloc].
  SkyBloc({
    required GeocodingRepository geocoding,
    required SkyRepository sky,
  })  : _geocoding = geocoding,
        _sky = sky,
        super(const SkyInitial()) {
    on<SearchSubmitted>(_onSearchSubmitted);
    on<PlaceSelected>(_onPlaceSelected);
    on<ReportRefreshed>(_onRefreshed);
    on<SearchCleared>((SearchCleared event, Emitter<SkyState> emit) {
      emit(const SkyInitial());
    });
  }

  final GeocodingRepository _geocoding;
  final SkyRepository _sky;

  Future<void> _onSearchSubmitted(
    SearchSubmitted event,
    Emitter<SkyState> emit,
  ) async {
    final query = event.query.trim();
    if (query.isEmpty) {
      emit(const SkyInitial());
      return;
    }

    emit(SkySearching(query));

    final List<Place> places;
    try {
      places = await _geocoding.search(query);
    } on GeocodingException catch (error) {
      emit(SkyFailure(
        error.isOffline ? SkyFailureKind.offline : SkyFailureKind.unexpected,
        error.message,
      ));
      return;
    }

    if (places.isEmpty) {
      emit(SkyNoResults(query));
      return;
    }

    // One unambiguous match goes straight through; making the user
    // confirm a single option is friction with no decision in it.
    if (places.length == 1) {
      await _load(places.single, emit);
      return;
    }

    emit(SkyPlaceOptions(query, places));
  }

  Future<void> _onPlaceSelected(
    PlaceSelected event,
    Emitter<SkyState> emit,
  ) =>
      _load(event.place, emit);

  Future<void> _onRefreshed(
    ReportRefreshed event,
    Emitter<SkyState> emit,
  ) async {
    final current = state;
    final place = switch (current) {
      SkyLoaded(:final Place place) => place,
      SkyFailure(:final Place? place) => place,
      _ => null,
    };
    if (place == null) return;

    // Keep the old data visible while refreshing rather than flashing a
    // spinner over content the user is reading.
    if (current is SkyLoaded) {
      emit(current.copyWith(isRefreshing: true));
      try {
        emit(SkyLoaded(place, await _sky.report(place)));
      } on Object catch (error) {
        // The stale report is still better than an error screen, so keep
        // showing it and drop the refreshing flag.
        emit(current.copyWith(isRefreshing: false));
        addError(error);
      }
      return;
    }

    await _load(place, emit);
  }

  Future<void> _load(Place place, Emitter<SkyState> emit) async {
    emit(SkyLoadingReport(place));
    try {
      emit(SkyLoaded(place, await _sky.report(place)));
    } on Object catch (error) {
      // `Sky.report` degrades rather than throwing for ordinary network
      // and coverage problems, so reaching here means something genuinely
      // unexpected happened.
      emit(SkyFailure(
        SkyFailureKind.unexpected,
        error.toString(),
        place: place,
      ));
    }
  }
}
