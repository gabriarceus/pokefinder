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

  /// Epoch of the most recent persisted write per `url#type` key, so a slow
  /// pre-clear write never evicts a newer post-clear entry for the same URL.
  final Map<String, int> _persistedEpochs = {};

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
    // Captured before the first await, so a clear() racing with the cache
    // lookup still invalidates this request's write.
    final epoch = _epoch;

    // A forced refresh discards the cached entry, so decoding it up front
    // would only pay for the stale-if-error fallback below.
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
      final fallback = entry ?? await _readEntry<T>(url);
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
    // Bumping first: a request already in flight sees a different epoch and
    // drops its write instead of resurrecting what was just cleared.
    _epoch++;
    // Post-clear callers must start their own requests instead of joining a
    // pre-clear future whose write is about to be discarded.
    _inFlight.clear();
    await _localStorage.clear();
  }

  /// Returns the approximate size of the cached payloads, in bytes.
  Future<int> size() => _localStorage.getByteSize();

  /// Reads the cached entry for [url], or null when the read fails.
  ///
  /// A storage failure only costs a cache hit: it must never abort an online
  /// fetch nor mask the network error of a failing [forceRefresh].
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
      // Only clear our own slot: a clear() may have replaced it meanwhile.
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
    final slot = '$url#$T';
    try {
      await _localStorage.write<T>(url, data, evictable: evictable);
      final latest = _persistedEpochs[slot];
      if (latest == null || epoch > latest) _persistedEpochs[slot] = epoch;
    } catch (error) {
      // A failed write only costs a later refetch; the caller still gets data.
      _logger.error('Failed to cache $url: $error', prefix: _prefix);
    }
    // A clear that landed while the write was in flight has already wiped the
    // box, so this key is either ours or gone: either way it must not survive.
    // A newer post-clear write for the same key owns the entry instead, so the
    // delete only runs while this write is still the most recent one.
    if (epoch != _epoch && _persistedEpochs[slot] == epoch) {
      _persistedEpochs.remove(slot);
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
