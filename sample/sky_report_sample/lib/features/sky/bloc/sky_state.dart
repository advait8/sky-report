part of 'sky_bloc.dart';

/// Why a request failed, in terms the UI can act on.
enum SkyFailureKind {
  /// The device appears to be offline.
  offline,

  /// Anything else.
  unexpected,
}

/// Every state the one screen can be in.
///
/// Named exhaustively so the UI has a branch for each, rather than
/// inferring "loading" from a pile of nullable fields.
sealed class SkyState {
  const SkyState();
}

/// Nothing searched yet.
class SkyInitial extends SkyState {
  /// Creates a [SkyInitial].
  const SkyInitial();
}

/// A place search is in flight.
class SkySearching extends SkyState {
  /// Creates a [SkySearching].
  const SkySearching(this.query);

  /// The query being searched for.
  final String query;
}

/// The search matched nothing.
class SkyNoResults extends SkyState {
  /// Creates a [SkyNoResults].
  const SkyNoResults(this.query);

  /// The query that matched nothing.
  final String query;
}

/// The search matched several places and the user must choose.
class SkyPlaceOptions extends SkyState {
  /// Creates a [SkyPlaceOptions].
  const SkyPlaceOptions(this.query, this.places);

  /// The query that produced these.
  final String query;

  /// The candidates, best match first.
  final List<Place> places;
}

/// A report is being assembled for [place].
class SkyLoadingReport extends SkyState {
  /// Creates a [SkyLoadingReport].
  const SkyLoadingReport(this.place);

  /// The place being loaded.
  final Place place;
}

/// A report is ready.
///
/// Note that this is the success state even when the weather half is
/// unavailable: sun data always succeeds, so there is always something
/// to show.
class SkyLoaded extends SkyState {
  /// Creates a [SkyLoaded].
  const SkyLoaded(this.place, this.report, {this.isRefreshing = false});

  /// The place the report is for.
  final Place place;

  /// The report itself.
  final SkyReport report;

  /// Whether a refresh is in flight over the top of this data.
  final bool isRefreshing;

  /// Returns a copy with [isRefreshing] set.
  SkyLoaded copyWith({bool? isRefreshing}) => SkyLoaded(
        place,
        report,
        isRefreshing: isRefreshing ?? this.isRefreshing,
      );
}

/// Something failed outright.
class SkyFailure extends SkyState {
  /// Creates a [SkyFailure].
  const SkyFailure(this.kind, this.message, {this.place});

  /// What kind of failure this was.
  final SkyFailureKind kind;

  /// A description safe to show the user.
  final String message;

  /// The place being loaded when it failed, if there was one, so the
  /// retry button knows what to retry.
  final Place? place;
}
