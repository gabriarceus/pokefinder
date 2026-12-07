import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:hive_ce/hive.dart';
import 'package:injectable/injectable.dart';
import 'package:meta/meta.dart';
import 'package:pokefinder/src/4_repository/datasources/abstract/local_storage.dart';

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
    Clock clock = const Clock(),
    required int maxEntries,
  }) : _clock = clock,
       _maxEntries = maxEntries;

  final Clock _clock;
  final int _maxEntries;

  /// In-memory LRU tracker maintaining access order (least-recently used first).
  final Map<String, int> _accessOrder = <String, int>{};

  /// Keys known to be pinned, so eviction skips them without reading them.
  final Set<String> _pinnedKeys = <String>{};

  /// Lazily opened Hive box, shared across all read/write calls.
  Box<String>? _box;

  /// The single in-flight open: concurrent callers join the same open (and
  /// the same corruption recovery) instead of racing on the box file.
  Future<Box<String>>? _openingBox;

  /// Serializes write operations so concurrent writes at capacity cannot
  /// push the box past [_maxEntries].
  Future<void> _writeLock = Future<void>.value();

  /// Opens (or returns the already-opened) Hive box and initializes access tracking.
  Future<Box<String>> _getBox() async {
    if (_box != null && _box!.isOpen) return _box!;
    final opening = _openingBox;
    if (opening != null) return opening;

    final future = _openAndTrack();
    _openingBox = future;
    try {
      return await future;
    } finally {
      _openingBox = null;
    }
  }

  Future<Box<String>> _openAndTrack() async {
    final box = await _openBox();
    _box = box;
    for (final key in box.keys) {
      final keyStr = key.toString();
      _accessOrder.putIfAbsent(keyStr, () => 0);
    }
    return box;
  }

  /// Opens the cache box, recovering from a corrupt box on disk.
  ///
  /// A corrupt box would otherwise fail every read, write and clear forever.
  /// The API cache is disposable, so the safe recovery is to delete the
  /// corrupt box and start from a clean one.
  Future<Box<String>> _openBox() async {
    try {
      return await Hive.openBox<String>(_kBoxName);
    } on HiveError {
      await Hive.deleteBoxFromDisk(_kBoxName);
      _accessOrder.clear();
      _pinnedKeys.clear();
      return await Hive.openBox<String>(_kBoxName);
    }
  }

  /// Runs [action] after all previously scheduled writes, in call order.
  Future<T> _synchronized<T>(Future<T> Function() action) {
    final result = _writeLock.then((_) => action());
    // The chain must keep advancing even when an action fails.
    _writeLock = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  void _recordAccess(String key, int timestampMs) {
    _accessOrder.remove(key);
    _accessOrder[key] = timestampMs;
  }

  @override
  Future<CacheEntry<T>?> readEntry<T>(String key) async {
    final box = await _getBox();
    final raw = box.get(key);
    if (raw == null) return null;

    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return _discard(box, key);
    }
    if (decoded is! Map<String, dynamic>) return _discard(box, key);

    final version = decoded[_kVersionKey];
    final storedAtMs = decoded[_kStoredAtKey];
    final data = decoded[_kDataKey];
    if (version != kCurrentCacheSchemaVersion ||
        storedAtMs is! int ||
        data == null ||
        // Schema drift: the payload cannot be decoded as T, so evict it
        // instead of re-decoding it on every read.
        (T != dynamic && data is! T)) {
      return _discard(box, key);
    }
    if (decoded[_kPinnedKey] == true) _pinnedKeys.add(key);

    final nowMs = _clock.now().millisecondsSinceEpoch;

    // Update in-memory access tracking without re-encoding the full payload to disk
    _recordAccess(key, nowMs);

    return CacheEntry<T>(
      data: data as T,
      storedAt: DateTime.fromMillisecondsSinceEpoch(storedAtMs),
    );
  }

  /// Deletes the malformed or obsolete entry at [key] and returns null.
  Future<CacheEntry<T>?> _discard<T>(Box<String> box, String key) async {
    _accessOrder.remove(key);
    _pinnedKeys.remove(key);
    await box.delete(key);
    return null;
  }

  @override
  Future<void> write<T>(String key, T data, {bool evictable = true}) =>
      _synchronized(() async {
        final box = await _getBox();
        final nowMs = _clock.now().millisecondsSinceEpoch;

        // If new entry and cache is full, evict the least-recently used
        // entries until the box is below the cap.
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
        _recordAccess(key, nowMs);
        if (evictable) {
          _pinnedKeys.remove(key);
        } else {
          _pinnedKeys.add(key);
        }
      });

  /// Evicts least-recently-used entries until [box] is below [_maxEntries].
  Future<void> _evictLru(Box<String> box) async {
    while (box.length >= _maxEntries) {
      final candidateKey = await _nextEvictionCandidate(box);
      if (candidateKey == null) return;
      _accessOrder.remove(candidateKey);
      await box.delete(candidateKey);
    }
  }

  /// The least-recently used key present in [box] and not pinned, or null
  /// when only pinned entries remain. Ghost keys (tracked in memory but
  /// absent from the box, e.g. after a [clear]) are purged along the way.
  Future<String?> _nextEvictionCandidate(Box<String> box) async {
    for (final key in _accessOrder.keys.toList()) {
      if (!box.containsKey(key)) {
        _accessOrder.remove(key);
        _pinnedKeys.remove(key);
        continue;
      }
      if (!_isEvictable(box, key)) continue;
      return key;
    }
    for (final key in box.keys.map((key) => key.toString())) {
      // Keys already considered (or purged) in the first pass.
      if (_accessOrder.containsKey(key)) continue;
      if (!_isEvictable(box, key)) continue;
      return key;
    }
    return null;
  }

  /// Whether [key] can be evicted, learning the stored pinned flag on first
  /// look.
  bool _isEvictable(Box<String> box, String key) {
    if (_pinnedKeys.contains(key)) return false;
    // After a restart the set is empty: the stored envelope is the source.
    // The pinned flag is the last field written by [write].
    if (box.get(key)?.endsWith('"$_kPinnedKey":true}') ?? false) {
      _pinnedKeys.add(key);
      return false;
    }
    return true;
  }

  @override
  Future<void> delete(String key) async {
    final box = await _getBox();
    await box.delete(key);
    // Only after the box operation: a pre-open mutation would be undone by
    // the keys [_getBox] loads from disk, leaving ghost LRU entries.
    _accessOrder.remove(key);
    _pinnedKeys.remove(key);
  }

  @override
  Future<void> clear() async {
    final box = await _getBox();
    await box.clear();
    _accessOrder.clear();
    _pinnedKeys.clear();
  }

  @override
  Future<int> getByteSize() async {
    final box = await _getBox();
    var totalBytes = 0;
    for (final value in box.values) {
      totalBytes += utf8.encode(value).length;
    }
    return totalBytes;
  }

  /// Closes the Hive box so a disposed instance releases its file handle.
  @override
  @disposeMethod
  Future<void> dispose() async {
    // Join an in-flight open first, so it cannot register a box after the
    // close below and leave the file handle held.
    final opening = _openingBox;
    _openingBox = null;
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
  }
}
