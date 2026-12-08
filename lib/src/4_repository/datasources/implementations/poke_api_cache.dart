import 'package:clock/clock.dart';
import 'package:en_logger/en_logger.dart';
import 'package:injectable/injectable.dart';
import 'package:pokefinder/src/4_repository/datasources/abstract/api_client.dart';
import 'package:pokefinder/src/4_repository/datasources/abstract/local_storage.dart';

/// Time after which a cached payload is fetched again.
const _kMaxAge = Duration(hours: 24);

/// Cache-first JSON client for PokeAPI endpoints.
@lazySingleton
class PokeApiCache {
  PokeApiCache({
    required ApiClient apiClient,
    required LocalStorage localStorage,
    required EnLogger logger,
    Clock clock = const Clock(),
  }) : _apiClient = apiClient,
       _localStorage = localStorage,
       _logger = logger,
       _clock = clock;

  static const _prefix = 'PokeApiCache';

  final ApiClient _apiClient;
  final LocalStorage _localStorage;
  final EnLogger _logger;
  final Clock _clock;

  /// Incremented by every [clear] so writes started before it can be dropped.
  int _epoch = 0;

  /// Network requests currently running, keyed by URL and payload type.
  final Map<String, Future<Object?>> _inFlight = {};

  /// URLs persisted during the current [_epoch], so a slow pre-clear write
  /// never deletes a newer post-clear entry for the same URL.
  final Set<String> _writtenInCurrentEpoch = {};

  /// Count of in-flight writes per URL started during the current [_epoch],
  /// so a pre-clear write cannot queue a delete behind a pending post-clear write.
  final Map<String, int> _activeWritesInCurrentEpoch = {};

  /// Returns the JSON payload for [url].
  ///
  /// Serves a cached entry younger than 24 hours, unless [forceRefresh] is
  /// true. Otherwise fetches the payload and stores it. When the request fails
  /// and a cached entry exists, returns that entry with `isStale: true`;
  /// without a cached entry, rethrows the request error. A payload stored with
  /// [evictable] false is never evicted to make room for others.
  Future<({T data, bool isStale})> get<T>(
    String url, {
    bool forceRefresh = false,
    bool evictable = true,
  }) async {
    final epoch = _epoch;

    CacheEntry<T>? entry;
    if (!forceRefresh) {
      entry = await _readEntry<T>(url);
      if (entry != null && entry.isFresh(_kMaxAge, now: _clock.now())) {
        return (data: entry.data, isStale: false);
      }
    }

    try {
      final data = await _fetchShared<T>(url, epoch, evictable: evictable);
      return (data: data, isStale: false);
    } catch (error) {
      final fallback = epoch != _epoch
          ? null
          : (entry ?? await _readEntry<T>(url));
      if (fallback == null) rethrow;
      _logger.warning(
        'Request failed for $url ($error), serving the cached copy',
        prefix: _prefix,
      );
      return (data: fallback.data, isStale: true);
    }
  }

  /// Removes every cached payload.
  Future<void> clear() async {
    _epoch++;
    _inFlight.clear();
    _writtenInCurrentEpoch.clear();
    _activeWritesInCurrentEpoch.clear();
    await _localStorage.clear();
  }

  /// Returns the approximate size of the cached payloads, in bytes.
  Future<int> size() => _localStorage.getByteSize();

  Future<CacheEntry<T>?> _readEntry<T>(String url) async {
    try {
      return await _localStorage.readEntry<T>(url);
    } catch (error) {
      _logger.error(
        'Failed to read the cache entry for $url: $error',
        prefix: _prefix,
      );
      return null;
    }
  }

  /// Joins the running request for [url], or starts a new one and persists
  /// its payload once, so joined callers do not duplicate the disk write.
  Future<T> _fetchShared<T>(
    String url,
    int epoch, {
    required bool evictable,
  }) async {
    final key = '$url#$T';
    final running = _inFlight[key];
    if (running != null) return await running as T;

    final request = _apiClient.get<T>(url);
    _inFlight[key] = request;
    try {
      final data = await request;
      await _persist(url, data, epoch, evictable: evictable);
      return data;
    } finally {
      _inFlight.removeWhere(
        (slot, inFlight) => slot == key && identical(inFlight, request),
      );
    }
  }

  /// Stores [data] under [url] unless a [clear] started after [epoch].
  Future<void> _persist<T>(
    String url,
    T data,
    int epoch, {
    required bool evictable,
  }) async {
    if (epoch != _epoch) {
      _logger.info(
        'Not caching $url: the cache was cleared while the request ran',
        prefix: _prefix,
      );
      return;
    }
    var wrote = false;
    _activeWritesInCurrentEpoch[url] =
        (_activeWritesInCurrentEpoch[url] ?? 0) + 1;
    try {
      await _localStorage.write<T>(url, data, evictable: evictable);
      wrote = true;
      if (epoch == _epoch) _writtenInCurrentEpoch.add(url);
    } catch (error) {
      _logger.error('Failed to cache $url: $error', prefix: _prefix);
    } finally {
      if (epoch == _epoch) {
        final remaining = (_activeWritesInCurrentEpoch[url] ?? 1) - 1;
        if (remaining <= 0) {
          _activeWritesInCurrentEpoch.remove(url);
        } else {
          _activeWritesInCurrentEpoch[url] = remaining;
        }
      }
    }
    final ownedByCurrentEpoch =
        _writtenInCurrentEpoch.contains(url) ||
        (_activeWritesInCurrentEpoch[url] ?? 0) > 0;
    if (wrote && epoch != _epoch && !ownedByCurrentEpoch) {
      try {
        await _localStorage.delete(url);
      } catch (error) {
        _logger.error(
          'Failed to evict $url after the cache was cleared: $error',
          prefix: _prefix,
        );
      }
    }
  }
}
