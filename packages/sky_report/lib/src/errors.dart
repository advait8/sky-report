/// Typed errors surfaced through `WeatherResult.error` for diagnostics.
///
/// These are values, not thrown exceptions, in the normal report path: a
/// failing weather call must never take the sun data down with it.
library;

/// Base class for everything this package reports as a weather failure.
sealed class SkyError implements Exception {
  /// Creates a [SkyError] with a human-readable [message].
  const SkyError(this.message);

  /// Human-readable description, safe to log. Never contains coordinates.
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The point is outside the area `api.weather.gov` serves.
///
/// NWS covers the United States and its territories only. Two distinct
/// responses mean this, and both map here:
///
/// * `404` from `/points` (the documented case), and
/// * `200` from `/points` with a null `gridId`/`forecast`, which is what
///   American Samoa actually returns.
class OutOfCoverageError extends SkyError {
  /// Creates an [OutOfCoverageError].
  const OutOfCoverageError([
    super.message = 'api.weather.gov does not cover this point',
  ]);
}

/// A request failed with a non-2xx status after any permitted retry.
class HttpStatusError extends SkyError {
  /// Creates an [HttpStatusError] for [statusCode] against [endpoint].
  const HttpStatusError(this.statusCode, this.endpoint)
      : super('HTTP $statusCode from $endpoint');

  /// The HTTP status code received.
  final int statusCode;

  /// The endpoint path that produced the status, without query parameters.
  final String endpoint;
}

/// The network was unreachable, or the socket failed.
class NetworkError extends SkyError {
  /// Creates a [NetworkError] describing [cause].
  const NetworkError(String cause) : super('network failure: $cause');
}

/// A request exceeded the per-request timeout.
class TimeoutError extends SkyError {
  /// Creates a [TimeoutError] for [endpoint] after [timeout].
  TimeoutError(this.endpoint, Duration timeout)
      : super('timed out after ${timeout.inSeconds}s calling $endpoint');

  /// The endpoint path that timed out.
  final String endpoint;
}

/// The response was not the JSON shape we expected.
///
/// Note that a merely *absent* or null field is not a parse error — those
/// become null model fields. This is for structurally broken payloads.
class ParseError extends SkyError {
  /// Creates a [ParseError] describing [detail].
  const ParseError(String detail) : super('could not parse response: $detail');
}

/// Several sub-requests failed; carries the first failure for context.
class PartialFailureError extends SkyError {
  /// Creates a [PartialFailureError] from the [failures] encountered.
  PartialFailureError(this.failures)
      : super('${failures.length} sub-request(s) failed: '
            '${failures.map((SkyError e) => e.message).join('; ')}');

  /// The individual failures, in the order they were collected.
  final List<SkyError> failures;
}
