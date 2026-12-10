import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:pokefinder/src/4_repository/datasources/implementations/hive_local_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late HiveLocalStorage storage;
  late DateTime simulatedTime;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('hive_local_storage_test_');
    Hive.init(tempDir.path);
    simulatedTime = DateTime(2026, 1, 1, 12, 0, 0);
    storage = HiveLocalStorage.withMaxEntries(
      clock: Clock(() => simulatedTime),
      maxEntries: 3,
    );
  });

  tearDown(() async {
    try {
      await Hive.close();
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('dispose closes the cache box', () async {
    await storage.write('key', {'id': 1});
    expect(Hive.isBoxOpen('data_cache'), isTrue);

    await storage.dispose();

    expect(Hive.isBoxOpen('data_cache'), isFalse);
  });

  test('writes and reads back payload with metadata', () async {
    const key = 'test_key';
    const payload = {'name': 'pikachu', 'id': 25};

    await storage.write(key, payload);

    final entry = await storage.readEntry<Map<String, dynamic>>(key);
    expect(entry, isNotNull);
    expect(entry!.data, payload);
    expect(entry.storedAt, simulatedTime);
  });

  test('respects maxAge expiry', () async {
    const key = 'test_key';
    const payload = {'name': 'pikachu'};

    await storage.write(key, payload);

    // Within maxAge: fresh
    simulatedTime = simulatedTime.add(const Duration(hours: 1));
    final fresh = await storage.readEntry<Map<String, dynamic>>(key);
    expect(
      fresh!.isFresh(const Duration(hours: 2), now: simulatedTime),
      isTrue,
    );

    // Beyond maxAge: readEntry() still returns the entry for the stale fallback
    simulatedTime = simulatedTime.add(const Duration(hours: 3));
    final staleEntry = await storage.readEntry<Map<String, dynamic>>(key);
    expect(staleEntry, isNotNull);
    expect(
      staleEntry!.isFresh(const Duration(hours: 2), now: simulatedTime),
      isFalse,
    );
  });

  test('evicts corrupt JSON string safely', () async {
    final box = await Hive.openLazyBox<String>('data_cache');
    await box.put('corrupt_key', '{not a valid json');

    final entry = await storage.readEntry<Map<String, dynamic>>('corrupt_key');
    expect(entry, isNull);
    expect(box.containsKey('corrupt_key'), isFalse);
  });

  test('evicts non-map JSON string safely', () async {
    final box = await Hive.openLazyBox<String>('data_cache');
    await box.put('array_key', '[1, 2, 3]');

    final entry = await storage.readEntry<Map<String, dynamic>>('array_key');
    expect(entry, isNull);
    expect(box.containsKey('array_key'), isFalse);
  });

  test('evicts envelope with obsolete or invalid schema version', () async {
    final box = await Hive.openLazyBox<String>('data_cache');
    await box.put(
      'obsolete_key',
      jsonEncode({
        'version': 999,
        'data': {'foo': 'bar'},
        'storedAt': simulatedTime.millisecondsSinceEpoch,
      }),
    );

    final entry = await storage.readEntry<Map<String, dynamic>>('obsolete_key');
    expect(entry, isNull);
    expect(box.containsKey('obsolete_key'), isFalse);
  });

  test('evicts envelope with malformed storedAt timestamp', () async {
    final box = await Hive.openLazyBox<String>('data_cache');
    await box.put(
      'bad_timestamp',
      jsonEncode({
        'version': 1,
        'data': {'foo': 'bar'},
        'storedAt': 'not_an_int',
      }),
    );

    final entry = await storage.readEntry<Map<String, dynamic>>(
      'bad_timestamp',
    );
    expect(entry, isNull);
    expect(box.containsKey('bad_timestamp'), isFalse);
  });

  test(
    'evicts a payload whose type does not match the requested generic',
    () async {
      await storage.write('str_key', 'hello');

      // Requesting Map<String, dynamic> when String was stored
      final entry = await storage.readEntry<Map<String, dynamic>>('str_key');
      expect(entry, isNull);

      // A schema-drifted entry is evicted, like every other malformed one, so
      // it is not re-decoded on every read.
      final box = await Hive.openLazyBox<String>('data_cache');
      expect(box.containsKey('str_key'), isFalse);
    },
  );

  test(
    'readEntry does not rewrite payload back to storage on cache hit',
    () async {
      const key = 'payload_key';
      const payload = {'name': 'pikachu'};
      await storage.write(key, payload);

      final box = await Hive.openLazyBox<String>('data_cache');
      final rawBefore = await box.get(key);

      simulatedTime = simulatedTime.add(const Duration(minutes: 5));
      final entry = await storage.readEntry<Map<String, dynamic>>(key);

      expect(entry?.data, payload);
      final rawAfter = await box.get(key);
      expect(rawAfter, equals(rawBefore));
    },
  );

  test('enforces maxEntries bound using LRU eviction', () async {
    // maxEntries is configured to 3
    await storage.write('k1', 'val1');
    simulatedTime = simulatedTime.add(const Duration(seconds: 1));
    await storage.write('k2', 'val2');
    simulatedTime = simulatedTime.add(const Duration(seconds: 1));
    await storage.write('k3', 'val3');

    // Access k1 so k2 becomes least-recently used
    simulatedTime = simulatedTime.add(const Duration(seconds: 1));
    await storage.readEntry<String>('k1');

    // Writing 4th entry should evict k2 (least recently accessed)
    simulatedTime = simulatedTime.add(const Duration(seconds: 1));
    await storage.write('k4', 'val4');

    final box = await Hive.openLazyBox<String>('data_cache');
    expect(box.length, 3);
    expect(box.containsKey('k1'), isTrue);
    expect(box.containsKey('k2'), isFalse); // Evicted!
    expect(box.containsKey('k3'), isTrue);
    expect(box.containsKey('k4'), isTrue);
  });

  test('never evicts a pinned entry, also after a restart', () async {
    await storage.write('index', 'pinned', evictable: false);
    for (final key in ['k1', 'k2', 'k3']) {
      simulatedTime = simulatedTime.add(const Duration(seconds: 1));
      await storage.write(key, key);
    }

    final box = await Hive.openLazyBox<String>('data_cache');
    expect(box.containsKey('index'), isTrue);
    expect(box.containsKey('k1'), isFalse);

    final restarted = HiveLocalStorage.withMaxEntries(
      clock: Clock(() => simulatedTime),
      maxEntries: 3,
    );
    await restarted.write('k4', 'k4');

    expect(box.containsKey('index'), isTrue);
    expect(box.containsKey('k4'), isTrue);
  });

  test('clear and delete remove entries properly', () async {
    await storage.write('k1', 'val1');
    await storage.write('k2', 'val2');

    await storage.delete('k1');
    expect(await storage.readEntry<String>('k1'), isNull);
    expect(await storage.readEntry<String>('k2'), isNotNull);

    await storage.clear();
    expect(await storage.readEntry<String>('k2'), isNull);
  });

  group('corrupt box recovery', () {
    /// Overwrites the box file with a plausible frame length followed by
    /// garbage, the way a damaged or half-written box looks on disk.
    void corruptBoxFile() {
      final file = File('${tempDir.path}/data_cache.hive');
      file.writeAsBytesSync([8, 0, 0, 0, ...List.filled(64, 0xFF)]);
    }

    test(
      'recovers from a corrupt box on disk instead of failing forever',
      () async {
        await storage.write('k1', 'v1');
        await Hive.close();
        corruptBoxFile();

        // A plain open fails on the corrupt file...
        await expectLater(
          Hive.openLazyBox<String>('data_cache'),
          throwsA(isA<HiveError>()),
        );

        // ...but the storage deletes it and reopens a clean box.
        await storage.write('k2', 'v2');
        final entry = await storage.readEntry<String>('k2');
        expect(entry?.data, 'v2');

        final box = await Hive.openLazyBox<String>('data_cache');
        expect(box.containsKey('k1'), isFalse);
        expect(box.containsKey('k2'), isTrue);
      },
    );

    test('clear recovers from a corrupt box instead of throwing', () async {
      await storage.write('k1', 'v1');
      await Hive.close();
      corruptBoxFile();

      await expectLater(storage.clear(), completes);

      await storage.write('k2', 'v2');
      expect(await storage.readEntry<String>('k2'), isNotNull);
    });

    test(
      'concurrent first reads recover from a corrupt box together',
      () async {
        await storage.write('k1', 'v1');
        await Hive.close();
        corruptBoxFile();

        // Without a single in-flight open, one recovery can delete the box the
        // other recovery just reopened, surfacing HiveError to the callers.
        final entries = await Future.wait([
          storage.readEntry<String>('k1'),
          storage.readEntry<String>('k2'),
        ]);

        expect(entries, [isNull, isNull]);
      },
    );
  });

  group('clear and delete before the first open', () {
    test('clear leaves no ghost LRU keys behind', () async {
      final seeder = HiveLocalStorage.withMaxEntries(
        clock: Clock(() => simulatedTime),
        maxEntries: 3,
      );
      await seeder.write('k1', 'v1');
      await seeder.write('k2', 'v2');
      await seeder.write('k3', 'v3');

      // A fresh instance clears before it ever opened the box: the keys
      // loaded from disk during the open must not survive as ghost LRU
      // entries that later evictions would delete from nothing.
      final fresh = HiveLocalStorage.withMaxEntries(
        clock: Clock(() => simulatedTime),
        maxEntries: 3,
      );
      await fresh.clear();

      // Five writes against a cap of 3: ghost keys let the box grow past it.
      for (final key in ['k4', 'k5', 'k6', 'k7', 'k8']) {
        await fresh.write(key, key);
      }

      final box = await Hive.openLazyBox<String>('data_cache');
      expect(box.length, 3);
      expect(box.containsKey('k1'), isFalse);
      expect(box.containsKey('k8'), isTrue);
    });

    test('delete succeeds cleanly', () async {
      final seeder = HiveLocalStorage.withMaxEntries(
        clock: Clock(() => simulatedTime),
        maxEntries: 3,
      );
      await seeder.write('k1', 'v1');

      final fresh = HiveLocalStorage.withMaxEntries(
        clock: Clock(() => simulatedTime),
        maxEntries: 3,
      );
      await expectLater(fresh.delete('k1'), completes);

      expect(await fresh.readEntry<String>('k1'), isNull);

      // A ghost LRU key left by a pre-open delete would be "evicted" against
      // nothing, letting the box grow past the cap.
      for (final key in ['k2', 'k3', 'k4', 'k5']) {
        await fresh.write(key, key);
      }

      final box = await Hive.openLazyBox<String>('data_cache');
      expect(box.length, 3);
      expect(box.containsKey('k5'), isTrue);
    });
  });

  test('concurrent writes keep the box within maxEntries', () async {
    // Without serialized writes, every caller checks the cap before any put
    // lands and the box grows past maxEntries.
    await Future.wait([
      for (var i = 0; i < 10; i++) storage.write('k$i', 'v$i'),
    ]);

    final box = await Hive.openLazyBox<String>('data_cache');
    expect(box.length, lessThanOrEqualTo(3));
  });

  test(
    'dispose serializes with queued writes and prevents reopening',
    () async {
      final write = storage.write('k1', 'v1');
      final dispose = storage.dispose();
      await Future.wait([write, dispose]);

      expect(() => storage.write('k2', 'v2'), throwsStateError);
      expect(() => storage.readEntry<String>('k1'), throwsStateError);
    },
  );

  test(
    'getByteSize reports 0 when empty and positive size after writes',
    () async {
      expect(await storage.getByteSize(), 0);

      await storage.write('k1', {'name': 'pikachu', 'id': 25});
      expect(await storage.getByteSize(), greaterThan(0));

      await storage.clear();
      expect(await storage.getByteSize(), 0);
    },
  );

  test('reads back large payloads decoded via background isolate', () async {
    final largePayload = {'blob': 'x' * 40000};
    await storage.write('large_key', largePayload);

    final entry = await storage.readEntry<Map<String, dynamic>>('large_key');
    expect(entry?.data, largePayload);
  });
}
