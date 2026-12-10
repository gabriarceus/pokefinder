// ignore_for_file: avoid_print script messages

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart' as yaml;

/// post build hook.
///
/// - compose and push a git tag with the app version
///
/// Exits with a non-zero code as soon as a step fails.
Future<void> main(List<String> args) async {
  try {
    await _ensureCleanWorktree();
    final version = await _version();
    if (version.trim().isEmpty) {
      _abort('version in pubspec.yaml cannot be empty');
    }
    await _createAndPushGitTag(version, version);
  } on _GitFailure catch (error) {
    _abort(error.message);
  } catch (error) {
    _abort('post-build release tagging failed: $error');
  }
}

/// A git command that failed, carrying the message reported to the user.
class _GitFailure implements Exception {
  _GitFailure(this.message);

  final String message;
}

/// Verifies that the Git worktree is clean before tagging a release.
Future<void> _ensureCleanWorktree() async {
  final result = await Process.run('git', ['status', '--porcelain']);
  if (result.exitCode != 0) {
    _abort('unable to verify git status: ${result.stderr}');
  }

  final output = (result.stdout as String).trim();
  if (output.isNotEmpty) {
    _abort(
      'worktree is dirty. Commit or stash changes before tagging a release.',
    );
  }
}

/// return the `pubspec.yaml`
Future<yaml.YamlMap> _readPubspec() async {
  final yamlStr = await File(
    p.joinAll([Directory.current.path, 'pubspec.yaml']),
  ).readAsString();

  return yaml.loadYaml(yamlStr) as yaml.YamlMap;
}

Future<String> _version() async {
  final pubspec = await _readPubspec();
  final version = pubspec['version'];
  if (version == null || version is! String) {
    _abort('invalid or missing version in pubspec.yaml');
  }
  return version;
}

/// Creates the annotated tag [tagName] and pushes it to `origin`.
Future<void> _createAndPushGitTag(String tagName, String commitMessage) async {
  if (await _tagExists(tagName)) {
    _abort('tag $tagName already exists, bump the version in pubspec.yaml');
  }

  await _git([
    'tag',
    '-a',
    tagName,
    '-m',
    commitMessage,
  ], 'create tag $tagName');

  try {
    await _git(['push', 'origin', tagName], 'push tag $tagName');
  } on _GitFailure catch (error) {
    await _deleteLocalTag(tagName);
    _abort(
      '${error.message}\n'
      'The local tag $tagName was removed. Give this branch permission to push '
      'to "origin", then retry. If the tag reached the remote, remove it there '
      'first with: git push origin :refs/tags/$tagName',
    );
  }

  print('Pushed tag $tagName');
}

/// Deletes the local tag [tagName] after a failed push.
Future<void> _deleteLocalTag(String tagName) async {
  final result = await Process.run('git', ['tag', '--delete', tagName]);
  if (result.exitCode != 0) {
    throw _GitFailure(
      'failed to remove local tag $tagName after a failed push: '
      '${result.stderr}',
    );
  }
}

/// Whether a local tag named [tagName] is already present.
///
/// The check is exact: `git show-ref --verify` never matches a tag whose name
/// only shares a prefix with [tagName]. `--quiet` makes a missing ref exit with
/// code 1; any other failure is reported as an error.
Future<bool> _tagExists(String tagName) async {
  final result = await Process.run('git', [
    'show-ref',
    '--tags',
    '--verify',
    '--quiet',
    'refs/tags/$tagName',
  ]);
  if (result.exitCode == 0) {
    return true;
  }
  if (result.exitCode == 1) {
    return false;
  }
  throw _GitFailure('unable to verify tag $tagName: ${result.stderr}');
}

/// Runs a git command, throwing [_GitFailure] when it exits non-zero.
///
/// [description] names the attempted action in the error message.
Future<void> _git(List<String> args, String description) async {
  final result = await Process.run('git', args);
  if (result.exitCode != 0) {
    throw _GitFailure('failed to $description: ${result.stderr}');
  }
}

/// Reports [message] on stderr and terminates with a non-zero exit code.
Never _abort(String message) {
  stderr.writeln('post_build: $message');
  exit(1);
}
