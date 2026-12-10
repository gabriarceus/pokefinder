import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:hive_ce/hive.dart';
import 'package:injectable/injectable.dart';
import 'package:meta/meta.dart';
import 'package:pokefinder/src/4_repository/datasources/abstract/local_storage.dart';
import 'package:pokefinder/src/4_repository/helpers/json_isolate_codec.dart';

/// Hive box name used for JSON cache entries.
const _kBoxName = 'data_cache';

/// Current schema version of the cache envelope.
const kCurrentCacheSchemaVersion = 1;

/// Default maximum number of cached entries before LRU eviction triggers.
const kDefaultMaxCacheEntries = 100;

/// Internal JSON keys for envelope fields.
const _kVersionKey = 'version';
const _kDataKey = 'data';
const _kStoredAtKey = 'storedAt';
const _kPinnedKey = 'pinned';

/// A [LocalStorage] implementation backed by [Hive] with envelope versioning
/// and LRU eviction.
@LazySingleton(as: LocalStorage)
class HiveLocalStorage implements LocalStorage {
  HiveLocalStorage({Clock clock = const Clock()})
    : this.withMaxEntries(clock: clock, maxEntries: kDefaultMaxCacheEntries);

  @visibleForTesting
  HiveLocalStorage.withMaxEntries({
    this._clock = const Clock(),
    required this._maxEntries,
  });

  final Clock _clock;
  final int _maxEntries;

  /// In-memory LRU tracker maintaining access order (least-recently used first).
  final Set<String> _accessOrder = <String>{};

  /// Keys known to be pinned, so eviction skips them without reading them.
  final Set<String> _pinnedKeys = <String>{};

  /// Lazily opened Hive lazy box, shared across all read/write calls so
  /// cached JSON strings stay on disk instead of resident in RAM.
  LazyBox<String>? _box;

  /// The single in-flight open: concurrent callers join the same open (and
  /// the same corruption recovery) instead of racing on the box file.
  Future<LazyBox<String>>? _openingBox;

  /// Serializes mutations ([write], [delete], [clear], [dispose]) so concurrent
  /// callers cannot push the box past [_maxEntries] or race with disposal.
  Future<void> _mutationLock = Future<void>.value();

  bool _disposed = false;

  /// Opens (or returns the already-opened) Hive box and initializes access tracking.
  Future<LazyBox<String>> _getBox() async {
    if (_disposed) {
      throw StateError('HiveLocalStorage has been disposed');
    }
    if (_box != null && _box!.isOpen) return _box!;
    final opening = _openingBox;
    if (opening != null) return opening;

    final future = _openAndTrack();
    _openingBox = future;
    try {
      return await future;
    } finally {
      if (identical(_openingBox, future)) _openingBox = null;
    }
  }

  Future<LazyBox<String>> _openAndTrack() async {
    final box = await _openBox();
    if (_disposed) {
      if (box.isOpen) await box.close();
      throw StateError('HiveLocalStorage has been disposed');
    }
    _box = box;
    for (final key in box.keys) {
      _accessOrder.add(key.toString());
    }
    return box;
  }

  /// Opens the cache box, recovering from a corrupt box on disk.
  ///
  /// The API cache is disposable, so the safe recovery is to delete the
  /// corrupt box and start from a clean one.
  Future<LazyBox<String>> _openBox() async {
    try {
      return await Hive.openLazyBox<String>(_kBoxName);
    } on HiveError {
      await Hive.deleteBoxFromDisk(_kBoxName);
      _accessOrder.clear();
      _pinnedKeys.clear();
      return await Hive.openLazyBox<String>(_kBoxName);
    }
  }

  /// Runs [action] after all previously scheduled mutations, in call order.
  Future<T> _synchronized<T>(Future<T> Function() action) {
    final result = _mutationLock.then((_) => action());
    // The chain must keep advancing even when an action fails.
    _mutationLock = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  void _recordAccess(String key) {
    _accessOrder.remove(key);
    _accessOrder.add(key);
  }

  @override
  Future<CacheEntry<T>?> readEntry<T>(String key) async {
    final box = await _getBox();
    if (_disposed || !box.isOpen) {
      throw StateError('HiveLocalStorage has been disposed');
    }
    final raw = await box.get(key);
    if (raw == null) return null;

    final Object? decoded;
    try {
      decoded = await decodeJsonInBackground(raw);
    } catch (_) {
      return _discard(key, raw);
    }
    if (decoded is! Map<String, dynamic>) return _discard(key, raw);

    final version = decoded[_kVersionKey];
    final storedAtMs = decoded[_kStoredAtKey];
    final data = decoded[_kDataKey];
    if (version != kCurrentCacheSchemaVersion ||
        storedAtMs is! int ||
        data == null ||
        // Schema drift: the payload cannot be decoded as T, so evict it
        // instead of re-decoding it on every read.
        (T != dynamic && data is! T)) {
      return _discard(key, raw);
    }
    if (decoded[_kPinnedKey] == true) _pinnedKeys.add(key);

    _recordAccess(key);

    return CacheEntry<T>(
      data: data as T,
      storedAt: DateTime.fromMillisecondsSinceEpoch(storedAtMs),
    );
  }

  /// Deletes the malformed or obsolete entry at [key] if it still holds
  /// [expectedRaw], serialized with other box mutations.
  Future<CacheEntry<T>?> _discard<T>(String key, String expectedRaw) =>
      _synchronized(() async {
        if (_disposed) return null;
        final box = await _getBox();
        if (await box.get(key) != expectedRaw) return null;
        await box.delete(key);
        _accessOrder.remove(key);
        _pinnedKeys.remove(key);
        return null;
      });

  @override
  Future<void> write<T>(String key, T data, {bool evictable = true}) =>
      _synchronized(() async {
        final box = await _getBox();
        final nowMs = _clock.now().millisecondsSinceEpoch;

        if (!box.containsKey(key) && box.length >= _maxEntries) {
          await _evictLru(box);
        }

        final envelope = {
          _kVersionKey: kCurrentCacheSchemaVersion,
          _kDataKey: data,
          _kStoredAtKey: nowMs,
          _kPinnedKey: !evictable,
        };

        await box.put(key, jsonEncode(envelope));
        _recordAccess(key);
        if (evictable) {
          _pinnedKeys.remove(key);
        } else {
          _pinnedKeys.add(key);
        }
      });

  /// Evicts least-recently-used entries until [box] is below [_maxEntries].
  Future<void> _evictLru(LazyBox<String> box) async {
    while (box.length >= _maxEntries) {
      final candidateKey = await _nextEvictionCandidate(box);
      if (candidateKey == null) return;
      _accessOrder.remove(candidateKey);
      await box.delete(candidateKey);
    }
  }

  /// The least-recently used key present in [box] and not pinned, or null
  /// when only pinned entries remain. Ghost keys are purged along the way.
  Future<String?> _nextEvictionCandidate(LazyBox<String> box) async {
    final ghosts = <String>[];
    String? candidate;
    for (final key in _accessOrder) {
      if (!box.containsKey(key)) {
        ghosts.add(key);
        continue;
      }
      if (await _isEvictable(box, key)) {
        candidate = key;
        break;
      }
    }
    for (final ghost in ghosts) {
      _accessOrder.remove(ghost);
      _pinnedKeys.remove(ghost);
    }
    if (candidate != null) return candidate;

    for (final rawKey in box.keys) {
      final key = rawKey.toString();
      if (!_accessOrder.contains(key) && await _isEvictable(box, key)) {
        return key;
      }
    }
    return null;
  }

  /// Whether [key] can be evicted, learning the stored pinned flag on first look.
  Future<bool> _isEvictable(LazyBox<String> box, String key) async {
    if (_pinnedKeys.contains(key)) return false;
    // After a restart the set is empty: the stored envelope is the source.
    // The pinned flag is the last field written by [write].
    final raw = await box.get(key);
    if (raw?.endsWith('"$_kPinnedKey":true}') ?? false) {
      _pinnedKeys.add(key);
      return false;
    }
    return true;
  }

  @override
  Future<void> delete(String key) => _synchronized(() async {
    final box = await _getBox();
    await box.delete(key);
    _accessOrder.remove(key);
    _pinnedKeys.remove(key);
  });

  @override
  Future<void> clear() => _synchronized(() async {
    final box = await _getBox();
    await box.clear();
    _accessOrder.clear();
    _pinnedKeys.clear();
  });

  @override
  Future<int> getByteSize() async {
    final box = await _getBox();
    if (_disposed || !box.isOpen) {
      throw StateError('HiveLocalStorage has been disposed');
    }
    if (box.isEmpty) return 0;
    final path = box.path;
    if (path == null) return 0;
    final file = File(path);
    return await file.exists() ? await file.length() : 0;
  }

  /// Closes the Hive box so a disposed instance releases its file handle.
  @override
  @disposeMethod
  Future<void> dispose() => _synchronized(() async {
    _disposed = true;
    final opening = _openingBox;
    if (opening != null) {
      try {
        await opening;
      } catch (_) {
        // A failed open has nothing to close.
      }
    }
    final box = _box;
    _box = null;
    _accessOrder.clear();
    _pinnedKeys.clear();
    if (box != null && box.isOpen) await box.close();
  });
}
