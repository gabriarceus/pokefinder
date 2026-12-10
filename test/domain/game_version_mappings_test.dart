import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/src/3_domain/helpers/game_version_mappings.dart';

void main() {
  group('GameVersionMappings', () {
    test('maps version to corresponding version group', () {
      expect(GameVersionMappings.versionGroupFor('red'), 'red-blue');
      expect(GameVersionMappings.versionGroupFor('blue'), 'red-blue');
      expect(GameVersionMappings.versionGroupFor('sword'), 'sword-shield');
      expect(GameVersionMappings.versionGroupFor('scarlet'), 'scarlet-violet');
      expect(
        GameVersionMappings.versionGroupFor('unknown-version'),
        'unknown-version',
      );
    });

    test('returns versions for a given version group', () {
      expect(GameVersionMappings.versionsForGroup('red-blue'), ['red', 'blue']);
      expect(GameVersionMappings.versionsForGroup('sword-shield'), [
        'sword',
        'shield',
      ]);
      expect(GameVersionMappings.versionsForGroup('the-isle-of-armor'), [
        'the-isle-of-armor-sword',
        'the-isle-of-armor-shield',
      ]);
      expect(GameVersionMappings.versionsForGroup('unknown-group'), [
        'unknown-group',
      ]);
    });

    test('keeps canonical versions immutable and in release order', () {
      expect(
        () => GameVersionMappings.canonicalVersions.add('unknown'),
        throwsUnsupportedError,
      );
      final versions = GameVersionMappings.canonicalVersions;
      expect(versions, contains('red'));
      expect(versions, contains('scarlet'));
      expect(versions.indexOf('red'), lessThan(versions.indexOf('scarlet')));
    });

    test('sorts known versions chronologically and unknown ones last', () {
      final versions = ['unknown-b', 'scarlet', 'red', 'unknown-a'];

      GameVersionMappings.sortVersions(versions);

      expect(versions, ['red', 'scarlet', 'unknown-a', 'unknown-b']);
    });

    test('returns the most recent known version group', () {
      expect(
        GameVersionMappings.latestVersionGroup([
          'red-blue',
          'the-indigo-disk',
          'sword-shield',
        ]),
        'the-indigo-disk',
      );
      expect(
        GameVersionMappings.latestVersionGroup(['unknown', 'other']),
        isNull,
      );
    });
  });
}
