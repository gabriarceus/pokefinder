import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// The Dart executable that runs the release script.
///
/// Under `flutter test` the host process is `flutter_tester`, which cannot run
/// a script, so it is resolved to the Dart SDK that ships with the same Flutter
/// installation. Other test hosts already run on Dart.
String _dartExecutable() {
  final resolved = Platform.resolvedExecutable;
  if (p.basenameWithoutExtension(resolved) != 'flutter_tester') {
    return resolved;
  }
  final cacheDir = p.normalize(p.join(p.dirname(resolved), '..', '..', '..'));
  final dart = p.join(
    cacheDir,
    'dart-sdk',
    'bin',
    Platform.isWindows ? 'dart.exe' : 'dart',
  );
  if (!File(dart).existsSync()) {
    throw StateError('Dart SDK not found at $dart');
  }
  return dart;
}

void main() {
  group('post_build.dart release script', () {
    late Directory tempDir;
    late String scriptPath;
    late String packageConfig;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('post_build_test_');
      scriptPath = p.normalize(
        p.join(Directory.current.path, 'scripts', 'post_build.dart'),
      );
      packageConfig = p.normalize(
        p.join(Directory.current.path, '.dart_tool', 'package_config.json'),
      );
    });

    tearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    Future<ProcessResult> runScript(Directory dir) {
      return Process.run(
        _dartExecutable(),
        ['--packages=$packageConfig', scriptPath],
        workingDirectory: dir.path,
        runInShell: true,
      );
    }

    Future<void> git(List<String> args) async {
      final result = await Process.run(
        'git',
        args,
        workingDirectory: tempDir.path,
      );
      if (result.exitCode != 0) {
        fail('git ${args.join(' ')} failed: ${result.stderr}');
      }
    }

    Future<void> initGitRepo() async {
      await git(['init']);
      await git(['config', 'user.name', 'Test User']);
      await git(['config', 'user.email', 'test@example.com']);
    }

    Future<void> commitAll(String message) async {
      await git(['add', '.']);
      await git(['commit', '-m', message]);
    }

    Future<void> writePubspec(String content) {
      return File(p.join(tempDir.path, 'pubspec.yaml')).writeAsString(content);
    }

    test('aborts with exit code 1 when worktree is dirty', () async {
      await initGitRepo();

      // Create an untracked/dirty file
      File(p.join(tempDir.path, 'dirty.txt')).writeAsStringSync('dirty');

      final result = await runScript(tempDir);

      expect(result.exitCode, equals(1));
      expect(result.stderr.toString(), contains('worktree is dirty'));
    });

    test('aborts with exit code 1 when pubspec.yaml is missing', () async {
      await initGitRepo();

      File(p.join(tempDir.path, 'init.txt')).writeAsStringSync('init');
      await commitAll('initial');

      final result = await runScript(tempDir);

      expect(result.exitCode, equals(1));
      expect(
        result.stderr.toString(),
        contains('post-build release tagging failed'),
      );
    });

    test(
      'aborts with exit code 1 when version is missing or empty in pubspec.yaml',
      () async {
        await initGitRepo();

        await writePubspec('name: test_app\n');
        await commitAll('add pubspec without version');

        final result = await runScript(tempDir);

        expect(result.exitCode, equals(1));
        expect(
          result.stderr.toString(),
          contains('invalid or missing version in pubspec.yaml'),
        );
      },
    );

    test(
      'aborts with exit code 1 when version is blank whitespace in pubspec.yaml',
      () async {
        await initGitRepo();

        await writePubspec('name: test_app\nversion: "   "\n');
        await commitAll('add pubspec with blank version');

        final result = await runScript(tempDir);

        expect(result.exitCode, equals(1));
        expect(
          result.stderr.toString(),
          contains('version in pubspec.yaml cannot be empty'),
        );
      },
    );

    test('aborts when the exact tag is already present', () async {
      await initGitRepo();
      await writePubspec('name: test_app\nversion: 1.0.0\n');
      await commitAll('release candidate');
      await git(['tag', '-a', '1.0.0', '-m', '1.0.0']);

      final result = await runScript(tempDir);

      expect(result.exitCode, equals(1));
      expect(result.stderr.toString(), contains('tag 1.0.0 already exists'));
    });

    test('pushes the version tag when only a similar tag exists', () async {
      await initGitRepo();
      await writePubspec('name: test_app\nversion: 1.0.0\n');
      await commitAll('release candidate');
      await git(['tag', '-a', '1.0.0-rc1', '-m', '1.0.0-rc1']);

      final remote = Directory.systemTemp.createTempSync('post_build_remote_');
      addTearDown(() {
        try {
          remote.deleteSync(recursive: true);
        } catch (_) {}
      });
      await git(['init', '--bare', remote.path]);
      await git(['remote', 'add', 'origin', remote.path]);

      final result = await runScript(tempDir);

      expect(result.exitCode, equals(0), reason: result.stderr.toString());
      expect(result.stdout.toString(), contains('Pushed tag 1.0.0'));

      final localTags = await Process.run('git', [
        'tag',
        '--list',
      ], workingDirectory: tempDir.path);
      expect(
        (localTags.stdout as String).trim().split('\n'),
        containsAll(['1.0.0', '1.0.0-rc1']),
      );

      final remoteTags = await Process.run('git', [
        'tag',
        '--list',
      ], workingDirectory: remote.path);
      expect(
        (remoteTags.stdout as String).trim().split('\n'),
        equals(['1.0.0']),
      );
    });

    test('removes the local tag when the push fails', () async {
      await initGitRepo();
      await writePubspec('name: test_app\nversion: 1.0.0\n');
      await commitAll('release candidate');
      await git(['remote', 'add', 'origin', p.join(tempDir.path, 'missing')]);

      final result = await runScript(tempDir);

      expect(result.exitCode, equals(1));
      expect(result.stderr.toString(), contains('failed to push tag 1.0.0'));
      expect(result.stderr.toString(), contains('local tag 1.0.0 was removed'));

      final localTags = await Process.run('git', [
        'tag',
        '--list',
      ], workingDirectory: tempDir.path);
      expect(localTags.stdout.toString().trim(), isEmpty);
    });
  });
}
