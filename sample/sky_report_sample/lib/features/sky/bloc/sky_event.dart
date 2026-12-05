part of 'sky_bloc.dart';

/// Something the user did.
sealed class SkyEvent {
  const SkyEvent();
}

/// The user submitted a city name.
class SearchSubmitted extends SkyEvent {
  /// Creates a [SearchSubmitted].
  const SearchSubmitted(this.query);

  /// Raw text the user typed.
  final String query;
}

/// The user picked one of several matching places.
class PlaceSelected extends SkyEvent {
  /// Creates a [PlaceSelected].
  const PlaceSelected(this.place);

  /// The chosen place.
  final Place place;
}

/// The user asked for fresh data for the place already on screen.
class ReportRefreshed extends SkyEvent {
  /// Creates a [ReportRefreshed].
  const ReportRefreshed();
}

/// The user cleared the search field.
class SearchCleared extends SkyEvent {
  /// Creates a [SearchCleared].
  const SearchCleared();
}
