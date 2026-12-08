import 'dart:io' show SocketException;

import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:pokefinder/src/4_repository/datasources/abstract/api_client.dart';

@LazySingleton(as: ApiClient)
class DioApiClient implements ApiClient {
  DioApiClient({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  @override
  Future<T> get<T>(String path) async {
    try {
      final response = await _dio.get<dynamic>(path);
      if (response.data == null) {
        throw EmptyResponseException(path);
      }
      return response.data as T;
    } on DioException catch (e) {
      // dio wraps non-DioException errors raised by transformers and adapters
      // in DioExceptionType.unknown; unwrap the well-known ones so they map
      // to the same failures as an unwrapped throw.
      final wrapped = e.error;
      if (wrapped is FormatException) {
        throw wrapped;
      }

      final isTimeout =
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout;
      final isConnectionError =
          e.type == DioExceptionType.connectionError ||
          wrapped is SocketException;
      final statusCode = e.response?.statusCode;
      final message = isTimeout
          ? 'Request timed out'
          : isConnectionError
          ? 'Network connection unavailable'
          : statusCode != null
          ? 'HTTP $statusCode'
          : 'Network request failed';

      throw ApiException(
        message: message,
        statusCode: statusCode,
        isTimeout: isTimeout,
        isConnectionError: isConnectionError,
      );
    } catch (e) {
      if (e is ApiException ||
          e is EmptyResponseException ||
          e is TypeError ||
          e is FormatException) {
        rethrow;
      }
      throw ApiException(message: 'Unexpected network error');
    }
  }

  /// Closes the underlying HTTP client.
  @override
  @disposeMethod
  Future<void> dispose() async => _dio.close(force: true);
}
