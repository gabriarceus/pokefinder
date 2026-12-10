/// An abstract interface for performing HTTP GET requests.
///
/// Designed to be injected into repository classes, decoupling them from
/// concrete HTTP implementations (e.g. Dio). Implementations must return
/// the decoded JSON body as [T].
abstract class ApiClient {
  /// Performs a GET request to the given [endpoint] and returns the
  /// response body as a decoded JSON payload.
  ///
  /// Throws an [ApiException] if the request fails, carrying the HTTP status
  /// code when one is available.
  Future<T> get<T>(String endpoint);

  /// Releases the resources held by this client.
  Future<void> dispose();
}

/// Raised when an API client returns an empty or null body.
class EmptyResponseException implements Exception {
  EmptyResponseException(this.endpoint);
  final String endpoint;

  @override
  String toString() => 'EmptyResponseException: no body returned for $endpoint';
}

/// A transport-agnostic error raised when an [ApiClient] request fails.
///
/// Preserves transport diagnostics including [statusCode], [isTimeout] and
/// [isConnectionError].
class ApiException implements Exception {
  ApiException({
    this.statusCode,
    required this.message,
    this.isTimeout = false,
    this.isConnectionError = false,
  });

  /// HTTP status code returned by the server, or null for transport errors.
  final int? statusCode;

  /// Diagnostic failure description.
  final String message;

  /// True if the request exceeded a connection, send or receive timeout.
  final bool isTimeout;

  /// True if there was a low-level network/socket connectivity failure.
  final bool isConnectionError;

  @override
  String toString() =>
      'ApiException(statusCode: $statusCode, isTimeout: $isTimeout, '
      'isConnectionError: $isConnectionError): $message';
}
