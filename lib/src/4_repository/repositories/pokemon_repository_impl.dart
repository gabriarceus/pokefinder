import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:en_logger/en_logger.dart';
import 'package:hive_ce/hive.dart';
import 'package:injectable/injectable.dart';
import 'package:pokefinder/src/3_domain/domain.dart';
import 'package:pokefinder/src/4_repository/repositories/pokemon_mapper.dart';
import 'package:pokefinder/src/4_repository/repository.dart';

@LazySingleton(as: IPokemonRepository, env: [Environment.prod])
class PokemonRepositoryImpl implements IPokemonRepository {
  PokemonRepositoryImpl(
    this._cache,
    this._logger, {
    this._clock = const Clock(),
  });

  static const _prefix = 'PokemonRepositoryImpl';

  /// How long the memoized index catalog stays valid.
  static const _kCatalogMaxAge = Duration(hours: 24);

  /// Delay before retrying a failed or stale refresh of an expired catalog.
  static const _kCatalogRetryDelay = Duration(minutes: 5);

  final PokeApiCache _cache;
  final EnLogger _logger;
  final Clock _clock;

  /// Enriched index catalog, retained until refreshed, expired or cleared.
  ///
  /// `/pokemon/{name}` lists only a Pokémon's own resource in `forms`, so the
  /// catalog is the only place that knows every form of a species.
  ({List<PokemonIndexEntry> entries, DateTime loadedAt})? _catalog;
  DateTime? _catalogRetryAfter;
  Future<Result<PokemonIndex, PokemonFailure>>? _inFlightIndex;
  int _catalogEpoch = 0;

  @override
  Future<Result<Pokemon, PokemonFailure>> getPokemon(String nameOrId) {
    final canonical = parsePokemonRouteParam(nameOrId);
    if (canonical == null) {
      return Future.value(const Err(BadRequestFailure()));
    }
    return _getPokemon(canonical);
  }

  Future<Result<Pokemon, PokemonFailure>> _getPokemon(String canonical) async {
    // Load the catalog concurrently on cold opens so form grouping adds no
    // sequential round-trip when the Pokémon request is also hitting the network.
    final catalogFuture = _loadCatalog();
    try {
      final response = await _cache.get<RawJson>(
        PokeApiUrlHelper.pokemonUrl(canonical),
      );
      final catalog = await catalogFuture;
      final raw = RawPokemon.fromJson(response.data);
      return Ok(
        mapRawPokemon(raw, isStale: response.isStale, catalog: catalog),
      );
    } catch (error) {
      unawaited(catalogFuture);
      return Err(_toFailure(error));
    }
  }

  @override
  Future<Result<PokemonFormDetails, PokemonFailure>> getFormDetails(
    String url,
  ) => _fetch<RawJson, PokemonFormDetails>(
    url,
    (json, _) => mapRawFormDetails(json),
  );

  @override
  Future<Result<List<PokemonEncounter>, PokemonFailure>> getEncounters(
    String url,
  ) => _fetch<List<dynamic>, List<PokemonEncounter>>(
    url,
    (json, _) => mapRawEncounters(json),
  );

  @override
  Future<Result<PokemonIndex, PokemonFailure>> getPokemonIndex({
    bool forceRefresh = false,
  }) {
    final memoized = _catalog;
    final now = _clock.now();
    if (!forceRefresh && memoized != null) {
      if (now.difference(memoized.loadedAt) < _kCatalogMaxAge) {
        return Future.value(Ok((entries: memoized.entries, isStale: false)));
      }
      final retryAfter = _catalogRetryAfter;
      if (retryAfter != null && now.isBefore(retryAfter)) {
        return Future.value(Ok((entries: memoized.entries, isStale: true)));
      }
    }

    if (!forceRefresh && _inFlightIndex != null) {
      return _inFlightIndex!;
    }

    final load = _fetchCatalog(forceRefresh: forceRefresh);
    if (!forceRefresh) {
      _inFlightIndex = load;
      unawaited(
        load.whenComplete(() {
          if (identical(_inFlightIndex, load)) _inFlightIndex = null;
        }),
      );
    }
    return load;
  }

  Future<Result<PokemonIndex, PokemonFailure>> _fetchCatalog({
    required bool forceRefresh,
  }) async {
    final memoized = _catalog;
    final epoch = _catalogEpoch;
    final result = await _fetch<RawJson, PokemonIndex>(
      PokeApiUrlHelper.pokemonIndexUrl(),
      (json, isStale) => (entries: mapRawIndexEntries(json), isStale: isStale),
      forceRefresh: forceRefresh,
      evictable: false,
    );
    return switch (result) {
      Err(:final failure) => () {
        if (memoized == null || epoch != _catalogEpoch) {
          return Err<PokemonIndex, PokemonFailure>(failure);
        }
        _catalogRetryAfter = _clock.now().add(_kCatalogRetryDelay);
        return Ok<PokemonIndex, PokemonFailure>((
          entries: memoized.entries,
          isStale: true,
        ));
      }(),
      Ok(:final value) => () {
        if (epoch != _catalogEpoch) {
          return Ok<PokemonIndex, PokemonFailure>(value);
        }
        if (!value.isStale) {
          _catalog = (entries: value.entries, loadedAt: _clock.now());
          _catalogRetryAfter = null;
        } else if (memoized != null) {
          // Offline refresh of an already-memoized catalog: throttle retries
          // instead of re-parsing the full index on every tap.
          _catalogRetryAfter = _clock.now().add(_kCatalogRetryDelay);
        }
        return Ok<PokemonIndex, PokemonFailure>(value);
      }(),
    };
  }

  /// The catalog entries, or null when unavailable. Never throws.
  Future<List<PokemonIndexEntry>?> _loadCatalog() async {
    final result = await getPokemonIndex();
    switch (result) {
      case Err(:final failure):
        _logger.warning(
          'Pokédex index unavailable, forms fall back to the resource list: $failure',
          prefix: _prefix,
        );
        return null;
      case Ok(:final value):
        return value.entries;
    }
  }

  @override
  Future<Result<Set<int>, PokemonFailure>> getPokemonIdsForType(
    PokemonType type,
  ) => _fetch<RawJson, Set<int>>(
    PokeApiUrlHelper.typeUrl(type.apiName),
    (json, _) => mapRawPokemonIdsForType(json),
  );

  @override
  Future<Result<MoveDetail, PokemonFailure>> getMoveDetail(String name) =>
      _fetch<RawJson, MoveDetail>(
        PokeApiUrlHelper.moveUrl(name),
        (json, _) => mapRawMoveDetail(json),
      );

  @override
  Future<Result<PokemonSpecies, PokemonFailure>> getPokemonSpecies(
    String url,
  ) => _fetch<RawJson, PokemonSpecies>(
    url,
    (json, _) => mapRawPokemonSpecies(json),
  );

  @override
  Future<Result<EvolutionChain, PokemonFailure>> getEvolutionChain(
    String url,
  ) => _fetch<RawJson, EvolutionChain>(
    url,
    (json, _) => mapRawEvolutionChain(json),
  );

  @override
  Future<Result<AbilityDetail, PokemonFailure>> getAbilityDetail(String name) {
    final url = name.startsWith('http')
        ? name
        : PokeApiUrlHelper.abilityUrl(name);
    return _fetch<RawJson, AbilityDetail>(
      url,
      (json, _) => mapRawAbilityDetail(json),
    );
  }

  @override
  Future<Result<void, PokemonFailure>> clearCache() async {
    _catalog = null;
    _catalogRetryAfter = null;
    _inFlightIndex = null;
    _catalogEpoch++;
    try {
      await _cache.clear();
      return const Ok(null);
    } catch (error) {
      return Err(_toFailure(error));
    } finally {
      _catalog = null;
      _catalogRetryAfter = null;
      _catalogEpoch++;
    }
  }

  @override
  Future<Result<int, PokemonFailure>> getCacheSize() async {
    try {
      return Ok(await _cache.size());
    } catch (error) {
      return Err(_toFailure(error));
    }
  }

  Future<Result<T, PokemonFailure>> _fetch<J, T>(
    String url,
    T Function(J json, bool isStale) toEntity, {
    bool forceRefresh = false,
    bool evictable = true,
  }) async {
    try {
      final response = await _cache.get<J>(
        url,
        forceRefresh: forceRefresh,
        evictable: evictable,
      );
      return Ok(toEntity(response.data, response.isStale));
    } catch (error) {
      return Err(_toFailure(error));
    }
  }

  PokemonFailure _toFailure(Object error) {
    switch (error) {
      case ApiException(isConnectionError: true):
        return const NetworkUnavailableFailure();
      case ApiException(isTimeout: true):
        return const RequestTimeoutFailure();
      case ApiException(statusCode: 404):
        return const PokemonNotFoundFailure();
      case ApiException(statusCode: 401):
        return const UnauthorizedFailure();
      case ApiException(statusCode: 400):
        return const BadRequestFailure();
      case ApiException(statusCode: 429):
        return const RateLimitedFailure();
      case ApiException(:final int statusCode)
          when statusCode >= 500 && statusCode < 600:
        return ServerFailure(statusCode);
      case ApiException(:final message):
        return UnexpectedFailure(message);
      case SocketException():
        return const NetworkUnavailableFailure();
      case FormatException() ||
          TypeError() ||
          StateError() ||
          EmptyResponseException():
        return InvalidResponseFailure(error.toString());
      case HiveError(:final message):
        return StorageFailure(message);
      case FileSystemException():
        return StorageFailure(error.message);
      default:
        return UnexpectedFailure(error.toString());
    }
  }
}
