import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('coverage.sh', () {
    late Directory tempDir;
    late File lcov;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('coverage_script_test_');
      lcov = File(p.join(tempDir.path, 'lcov.info'));
    });

    tearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    final skipOnWindows = Platform.isWindows
        ? 'bash is not guaranteed on PATH on Windows'
        : false;

    Future<ProcessResult> runCoverage(List<String> args, {String? lcovPath}) {
      final environment = Map<String, String>.from(Platform.environment);
      if (lcovPath != null) {
        environment['LCOV_FILE'] = lcovPath;
      }
      return Process.run(
        'bash',
        ['scripts/coverage.sh', ...args],
        workingDirectory: Directory.current.path,
        environment: environment,
      );
    }

    /// Writes an lcov file with the given `(source, lines, hit lines)` records.
    void writeLcov(List<(String, int, int)> records) {
      final buffer = StringBuffer();
      for (final (source, lines, hit) in records) {
        buffer
          ..writeln('SF:$source')
          ..writeln('LF:$lines')
          ..writeln('LH:$hit')
          ..writeln('end_of_record');
      }
      lcov.writeAsStringSync(buffer.toString());
    }

    test(
      'excludes generated files without dropping hand-written *g.dart files',
      () async {
        writeLcov([
          ('lib/src/example.dart', 10, 10),
          (
            'lib/src/1_presentation/widgets/dialogs/confirmation_dialog.dart',
            10,
            5,
          ),
          ('lib/src/1_presentation/pages/teams/team_name_dialog.dart', 10, 6),
          ('lib/src/example.g.dart', 90, 90),
          ('lib/l10n/app_localizations_en.dart', 50, 50),
          (r'lib\l10n\app_localizations_it.dart', 20, 20),
          ('lib/bootstrap.config.dart', 5, 5),
          ('lib/src/3_domain/helpers/canonical_species_data.dart', 5, 5),
        ]);

        final result = await runCoverage(['71'], lcovPath: lcov.path);

        // Hand-written only: 21/30 = 70%. Dropping the *dialog.dart files yields
        // 100%, and keeping generated files yields 95.5%; either bug passes 71%.
        expect(result.exitCode, equals(1));
        expect(result.stderr.toString(), contains('70.0000'));
      },
      skip: skipOnWindows,
    );

    test('passes when the raw coverage meets the threshold', () async {
      writeLcov([('lib/src/example.dart', 10, 7)]);

      final result = await runCoverage(['70'], lcovPath: lcov.path);

      expect(result.exitCode, equals(0));
      expect(result.stdout.toString(), contains('Total line coverage: 70.0%'));
    }, skip: skipOnWindows);

    test('compares the raw percentage before display rounding', () async {
      writeLcov([('lib/src/example.dart', 10000, 6999)]);

      final result = await runCoverage(['70'], lcovPath: lcov.path);

      // 69.99% rounds to 70.0 for display but must fail the gate, and the
      // failure message must not claim the rounded value met the threshold.
      expect(result.exitCode, equals(1));
      expect(result.stderr.toString(), contains('69.9900'));
    }, skip: skipOnWindows);

    test('rejects a non-numeric threshold before running the tests', () async {
      final result = await runCoverage(['seventy']);

      expect(result.exitCode, equals(2));
      expect(result.stderr.toString(), contains('threshold must be a number'));
    }, skip: skipOnWindows);

    test('rejects a missing LCOV_FILE', () async {
      final result = await runCoverage([
        '70',
      ], lcovPath: p.join(tempDir.path, 'missing.info'));

      expect(result.exitCode, equals(2));
      expect(result.stderr.toString(), contains('LCOV_FILE does not exist'));
    }, skip: skipOnWindows);
  });
}
