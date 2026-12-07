import 'dart:io';

import 'package:dio/dio.dart';
import 'package:en_logger/en_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pokefinder/src/2_application/helpers/log_sanitizer.dart';
import 'package:pokefinder/src/4_repository/interceptors/logging_interceptor.dart';
import 'package:yaml/yaml.dart';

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
          matches(RegExp(r'sanitizeQueryForLog\s*\(')),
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
      expect(
        RegExp(r'android:usesCleartextTraffic\s*=').hasMatch(content),
        isFalse,
      );
      expect(
        RegExp(
          r'<uses-permission\s+android:name="android\.permission\.WAKE_LOCK"\s*/>',
        ).hasMatch(content),
        isFalse,
      );
      expect(
        RegExp(
          r'<uses-permission\s+android:name="android\.permission\.INTERNET"\s*/>',
        ).hasMatch(content),
        isTrue,
      );
      expect(
        RegExp(r'android:label="@string/app_name"').hasMatch(content),
        isTrue,
      );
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
      expect(
        RegExp(r'<key>NSMicrophoneUsageDescription</key>').hasMatch(content),
        isFalse,
      );
      expect(
        RegExp(r'<key>NSLocalNetworkUsageDescription</key>').hasMatch(content),
        isFalse,
      );
      expect(
        RegExp(r'<key>NSAllowsArbitraryLoads</key>').hasMatch(content),
        isFalse,
      );
      expect(RegExp(r'<string>audio</string>').hasMatch(content), isFalse);
    });

    test('iOS flavors set display names and declare Italian localization', () {
      final info = File('ios/Runner/Info.plist').readAsStringSync();
      expect(info, contains(r'<string>$(APP_DISPLAY_NAME)</string>'));
      expect(info, contains('<key>CFBundleLocalizations</key>'));
      expect(info, contains('<string>en</string>'));
      expect(info, contains('<string>it</string>'));
    });

    test('iOS build configurations map each flavor to its name and xcconfig', () {
      final project = File(
        'ios/Runner.xcodeproj/project.pbxproj',
      ).readAsStringSync();

      final fileReferences = <String, String>{};
      for (final match in RegExp(
        r'([0-9A-F]{24}) /\* [^*]+ \*/ = \{isa = PBXFileReference;[^}]*?path = "?([^";]+)"?;',
        dotAll: true,
      ).allMatches(project)) {
        fileReferences[match.group(1)!] = match.group(2)!;
      }

      final configurations = <String, String>{};
      for (final match in RegExp(
        r'\t\t[0-9A-F]{24} /\* [^*]+ \*/ = \{\n\t\t\tisa = XCBuildConfiguration;\n(.*?)\n\t\t\};\n',
        dotAll: true,
      ).allMatches(project)) {
        final body = match.group(1)!;
        // Skip RunnerTests, which uses generated plists.
        if (!body.contains('INFOPLIST_FILE = Runner/Info.plist;')) continue;
        final name = RegExp(
          r'name = "?([^";]+)"?;',
        ).firstMatch(body)!.group(1)!;
        configurations[name] = body;
      }

      const expected = {
        'Debug-dev': ('Flutter/Debug-dev.xcconfig', '"Pokefinder Dev"'),
        'Debug-prod': ('Flutter/Debug-prod.xcconfig', 'Pokefinder'),
        'Release-dev': ('Flutter/Release-dev.xcconfig', '"Pokefinder Dev"'),
        'Release-prod': ('Flutter/Release-prod.xcconfig', 'Pokefinder'),
        'Profile-dev': ('Flutter/Profile-dev.xcconfig', '"Pokefinder Dev"'),
        'Profile-prod': ('Flutter/Profile-prod.xcconfig', 'Pokefinder'),
        'Debug': ('Flutter/Debug.xcconfig', 'Pokefinder'),
        'Release': ('Flutter/Release.xcconfig', 'Pokefinder'),
        'Profile': ('Flutter/Release.xcconfig', 'Pokefinder'),
      };

      for (final entry in expected.entries) {
        final body = configurations[entry.key];
        expect(body, isNotNull, reason: entry.key);
        final reference = RegExp(
          r'baseConfigurationReference = ([0-9A-F]{24})',
        ).firstMatch(body!)!.group(1)!;
        expect(
          fileReferences[reference],
          equals(entry.value.$1),
          reason: entry.key,
        );
        expect(
          body,
          contains('APP_DISPLAY_NAME = ${entry.value.$2};'),
          reason: entry.key,
        );
      }
    });

    test('iOS flavor configurations include their own Pods xcconfig', () {
      const configurations = {
        'Debug-dev': 'debug-dev',
        'Debug-prod': 'debug-prod',
        'Release-dev': 'release-dev',
        'Release-prod': 'release-prod',
        'Profile-dev': 'profile-dev',
        'Profile-prod': 'profile-prod',
      };
      for (final entry in configurations.entries) {
        final xcconfig = File('ios/Flutter/${entry.key}.xcconfig');
        expect(xcconfig.existsSync(), isTrue, reason: entry.key);
        expect(
          xcconfig.readAsStringSync(),
          contains('Pods-Runner.${entry.value}.xcconfig'),
          reason: entry.key,
        );
      }
    });

    test('iOS schemes prepare the Flutter framework before building', () {
      for (final scheme in ['Runner', 'dev', 'prod']) {
        final content = File(
          'ios/Runner.xcodeproj/xcshareddata/xcschemes/$scheme.xcscheme',
        ).readAsStringSync();
        expect(content, contains('xcode_backend.sh'), reason: scheme);
        expect(content, contains('<PreActions>'), reason: scheme);
      }
    });

    test('Android release signing fails fast without a complete keystore', () {
      final content = File('android/app/build.gradle').readAsStringSync();
      expect(
        RegExp(
          r'if\s*\(\s*prodReleaseRequested\s*&&\s*!hasReleaseSigning\s*\)',
        ).hasMatch(content),
        isTrue,
      );
      expect(
        RegExp(r'file\(\s*releaseStoreFile\s*\)\.exists\(\)').hasMatch(content),
        isTrue,
      );
      expect(RegExp(r'GradleException').hasMatch(content), isTrue);
      expect(
        RegExp(
          r'signingConfig\s+hasReleaseSigning\s*\?\s*signingConfigs\.release\s*'
          r':\s*signingConfigs\.debug',
        ).hasMatch(content),
        isTrue,
      );
    });

    test('Android allows https queries for url_launcher', () {
      final content = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(
        RegExp(
          r'<intent>\s*<action\s+android:name="android\.intent\.action\.VIEW"\s*/>'
          r'\s*<data\s+android:scheme="https"\s*/>\s*</intent>',
        ).hasMatch(content),
        isTrue,
      );
    });

    test('Android declares the pokefinder deep-link scheme', () {
      final content = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      final filters = RegExp(
        r'<intent-filter>([\s\S]*?)</intent-filter>',
      ).allMatches(content);
      final hasDeepLinkFilter = filters.any((match) {
        final body = match.group(1)!;
        return body.contains('android.intent.action.VIEW') &&
            body.contains('android.intent.category.BROWSABLE') &&
            RegExp(r'<data\s+android:scheme="pokefinder"\s*/>').hasMatch(body);
      });
      expect(hasDeepLinkFilter, isTrue);
    });

    test('iOS declares the pokefinder deep-link scheme', () {
      final content = File('ios/Runner/Info.plist').readAsStringSync();
      expect(
        RegExp(
          r'<key>CFBundleURLSchemes</key>\s*<array>\s*'
          r'<string>pokefinder</string>',
          dotAll: true,
        ).hasMatch(content),
        isTrue,
      );
    });

    test('Android no longer enables Jetifier', () {
      final content = File('android/gradle.properties').readAsStringSync();
      expect(content, isNot(contains('android.enableJetifier')));
    });

    test('CI builds iOS on macOS for native and dependency changes', () {
      final content = File('.github/workflows/ci.yml').readAsStringSync();
      expect(content, contains('runs-on: macos-latest'));
      expect(
        content,
        contains('flutter build ios --flavor dev --release --no-codesign'),
      );
      expect(content, contains("needs.verify.outputs.ios == 'true'"));
    });

    test('coverage gate is locale independent and skips generated files', () {
      final content = File('scripts/coverage.sh').readAsStringSync();
      expect(content, contains('export LC_ALL=C'));
      expect(content, contains(r'\.g\.dart$'));
      expect(content, contains('app_localizations'));
      expect(content, contains(r'bootstrap\.config\.dart$'));
      expect(content, contains(r'canonical_species_data\.dart$'));
      expect(content, contains('threshold must be a number'));
    });

    test('verify.sh formats the whole repository like CI', () {
      final content = File('scripts/verify.sh').readAsStringSync();
      expect(
        content,
        contains('dart format --output=none --set-exit-if-changed .'),
      );
    });

    test('.gitignore uses LF line endings', () {
      final bytes = File('.gitignore').readAsBytesSync();
      expect(bytes, isNot(contains(13)));
    });
  });

  group('Static analysis hardening', () {
    test(
      'analysis_options enables the strict modes and bug-catching lints',
      () {
        final doc =
            loadYaml(File('analysis_options.yaml').readAsStringSync())
                as YamlMap;
        final analyzer = doc['analyzer'] as YamlMap;
        final language = analyzer['language'] as YamlMap;
        for (final key in [
          'strict-casts',
          'strict-inference',
          'strict-raw-types',
        ]) {
          expect(language[key], isTrue, reason: key);
        }
        final linter = doc['linter'] as YamlMap;
        final rules = linter['rules'] as YamlMap;
        for (final key in [
          'unawaited_futures',
          'cancel_subscriptions',
          'close_sinks',
          'avoid_dynamic_calls',
        ]) {
          expect(rules[key], isTrue, reason: key);
        }
        // The noisy lint is intentionally omitted.
        expect(rules.keys, isNot(contains('discarded_futures')));
      },
    );

    test('hand-written lib and test code carries no analyzer suppressions', () {
      final offenders = <String>[];
      for (final root in ['lib', 'test']) {
        for (final entity in Directory(root).listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          // Normalize separators so generated-file detection works on Windows.
          final path = entity.path.replaceAll(r'\', '/');
          if (_isGenerated(path)) continue;
          final hasSuppression = entity.readAsLinesSync().any(
            (line) => RegExp(r'//\s*ignore(?:_for_file)?\s*:').hasMatch(line),
          );
          if (hasSuppression) {
            offenders.add(path);
          }
        }
      }
      expect(offenders, isEmpty);
    });
  });
}

/// Whether [path] is a generated file, where `// ignore` headers are expected.
bool _isGenerated(String path) {
  return path.endsWith('.g.dart') ||
      path.contains('/l10n/app_localizations') ||
      path.endsWith('/bootstrap.config.dart') ||
      path.endsWith('/canonical_species_data.dart');
}
