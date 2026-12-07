import 'dart:io';

import 'package:dio/dio.dart';
import 'package:en_logger/en_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pokefinder/src/2_application/helpers/log_sanitizer.dart';
import 'package:pokefinder/src/4_repository/interceptors/logging_interceptor.dart';

class _MockEnLogger extends Mock implements EnLogger {}

class _MockRequestInterceptorHandler extends Mock
    implements RequestInterceptorHandler {}

class _MockErrorInterceptorHandler extends Mock
    implements ErrorInterceptorHandler {}

void main() {
  group('Logging privacy', () {
    test('sanitizeQueryForLog redacts user input in release mode', () {
      expect(sanitizeQueryForLog('pikachu', isRelease: true), '[REDACTED]');
      expect(sanitizeQueryForLog('pikachu', isRelease: false), 'pikachu');
    });

    test('user-authored log strings go through the query sanitizer', () {
      // Runtime tests cannot switch kReleaseMode, so this guard keeps the
      // call-site wiring that the sanitizer unit test alone cannot enforce.
      for (final path in [
        'lib/src/2_application/bloc/teams_cubit/teams_cubit.dart',
        'lib/src/2_application/bloc/pokedex_bloc/pokedex_bloc.dart',
      ]) {
        expect(
          File(path).readAsStringSync(),
          contains('sanitizeQueryForLog('),
          reason: path,
        );
      }
    });

    test('LoggingInterceptor truncates verbose request headers', () {
      final logger = _MockEnLogger();
      final interceptor = LoggingInterceptor(logger: logger, verbose: true);
      final options = RequestOptions(
        path: '/pokemon/1',
        headers: {'X-Long': 'H' * (LoggingInterceptor.maxPayloadLength + 200)},
      );

      interceptor.onRequest(options, _MockRequestInterceptorHandler());

      final logged =
          verify(
                () => logger.debug(captureAny(), prefix: 'HTTP'),
              ).captured.single
              as String;
      expect(logged, startsWith('  Headers: '));
      expect(logged, contains('... [truncated '));
      expect(logged.length, lessThan(options.headers.toString().length));
    });

    test('LoggingInterceptor logs the error type when the message is null', () {
      final logger = _MockEnLogger();
      final interceptor = LoggingInterceptor(logger: logger, verbose: false);
      final options = RequestOptions(path: '/pokemon/1', method: 'GET');
      final error = DioException(
        requestOptions: options,
        type: DioExceptionType.connectionTimeout,
      );

      interceptor.onError(error, _MockErrorInterceptorHandler());

      verify(
        () => logger.error(
          any(that: contains('connectionTimeout')),
          prefix: 'HTTP',
        ),
      ).called(1);
    });
  });

  group('Release platform configuration', () {
    test('AndroidManifest.xml satisfies release compliance', () {
      final manifestFile = File('android/app/src/main/AndroidManifest.xml');
      expect(manifestFile.existsSync(), isTrue);

      final content = manifestFile.readAsStringSync();
      expect(content.contains('android:usesCleartextTraffic'), isFalse);
      expect(content.contains('android.permission.WAKE_LOCK'), isFalse);
      expect(content.contains('android.permission.INTERNET'), isTrue);
      expect(content.contains('android:label="@string/app_name"'), isTrue);
    });

    test('Android adaptive icons reference separate foreground drawable', () {
      final foregroundFile = File(
        'android/app/src/main/res/drawable/ic_launcher_foreground.xml',
      );
      expect(foregroundFile.existsSync(), isTrue);

      for (final path in [
        'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml',
        'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml',
      ]) {
        final iconFile = File(path);
        expect(iconFile.existsSync(), isTrue);
        final content = iconFile.readAsStringSync();
        expect(
          content.contains(
            'android:drawable="@drawable/ic_launcher_foreground"',
          ),
          isTrue,
        );
        expect(content.contains('@mipmap/ic_launcher'), isFalse);
      }
    });

    test('iOS Info.plist satisfies App Store review compliance', () {
      final plistFile = File('ios/Runner/Info.plist');
      expect(plistFile.existsSync(), isTrue);

      final content = plistFile.readAsStringSync();
      expect(content.contains('NSMicrophoneUsageDescription'), isFalse);
      expect(content.contains('NSLocalNetworkUsageDescription'), isFalse);
      expect(content.contains('NSAllowsArbitraryLoads'), isFalse);
      expect(content.contains('<string>audio</string>'), isFalse);
    });
  });
}
