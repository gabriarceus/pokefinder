import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:dartz/dartz.dart';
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
    Clock clock = const Clock(),
  }) : _clock = clock;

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
  Future<Either<PokemonFailure, PokemonIndex>>? _inFlightIndex;
  int _catalogEpoch = 0;

  @override
  Future<Either<PokemonFailure, Pokemon>> getPokemon(String nameOrId) {
    final canonical = parsePokemonRouteParam(nameOrId);
    if (canonical == null) {
      return Future.value(left(const BadRequestFailure()));
    }
    return _getPokemon(canonical);
  }

  Future<Either<PokemonFailure, Pokemon>> _getPokemon(String canonical) async {
    // Load the catalog concurrently on cold opens so form grouping adds no
    // sequential round-trip when the Pokémon request is also hitting the network.
    final catalogFuture = _loadCatalog();
    try {
      final response = await _cache.get<RawJson>(
        PokeApiUrlHelper.pokemonUrl(canonical),
      );
      final catalog = await catalogFuture;
      final raw = RawPokemon.fromJson(response.data);
      return right(
        mapRawPokemon(raw, isStale: response.isStale, catalog: catalog),
      );
    } catch (error) {
      unawaited(catalogFuture);
      return left(_toFailure(error));
    }
  }

  @override
  Future<Either<PokemonFailure, PokemonFormDetails>> getFormDetails(
    String url,
  ) => _fetch<RawJson, PokemonFormDetails>(
    url,
    (json, _) => mapRawFormDetails(json),
  );

  @override
  Future<Either<PokemonFailure, List<PokemonEncounter>>> getEncounters(
    String url,
  ) => _fetch<List<dynamic>, List<PokemonEncounter>>(
    url,
    (json, _) => mapRawEncounters(json),
  );

  @override
  Future<Either<PokemonFailure, PokemonIndex>> getPokemonIndex({
    bool forceRefresh = false,
  }) {
    final memoized = _catalog;
    final now = _clock.now();
    if (!forceRefresh && memoized != null) {
      if (now.difference(memoized.loadedAt) < _kCatalogMaxAge) {
        return Future.value(right((entries: memoized.entries, isStale: false)));
      }
      final retryAfter = _catalogRetryAfter;
      if (retryAfter != null && now.isBefore(retryAfter)) {
        return Future.value(right((entries: memoized.entries, isStale: true)));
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

  Future<Either<PokemonFailure, PokemonIndex>> _fetchCatalog({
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
    return result.fold(
      (failure) {
        if (memoized == null || epoch != _catalogEpoch) return left(failure);
        _catalogRetryAfter = _clock.now().add(_kCatalogRetryDelay);
        return right((entries: memoized.entries, isStale: true));
      },
      (index) {
        if (epoch != _catalogEpoch) return right(index);
        if (!index.isStale) {
          _catalog = (entries: index.entries, loadedAt: _clock.now());
          _catalogRetryAfter = null;
        } else if (memoized != null) {
          // Offline refresh of an already-memoized catalog: throttle retries
          // instead of re-parsing the full index on every tap.
          _catalogRetryAfter = _clock.now().add(_kCatalogRetryDelay);
        }
        return right(index);
      },
    );
  }

  /// The catalog entries, or null when unavailable. Never throws.
  Future<List<PokemonIndexEntry>?> _loadCatalog() async {
    final result = await getPokemonIndex();
    return result.fold((failure) {
      _logger.warning(
        'Pokédex index unavailable, forms fall back to the resource list: $failure',
        prefix: _prefix,
      );
      return null;
    }, (index) => index.entries);
  }

  @override
  Future<Either<PokemonFailure, Set<int>>> getPokemonIdsForType(
    PokemonType type,
  ) => _fetch<RawJson, Set<int>>(
    PokeApiUrlHelper.typeUrl(type.apiName),
    (json, _) => mapRawPokemonIdsForType(json),
  );

  @override
  Future<Either<PokemonFailure, MoveDetail>> getMoveDetail(String name) =>
      _fetch<RawJson, MoveDetail>(
        PokeApiUrlHelper.moveUrl(name),
        (json, _) => mapRawMoveDetail(json),
      );

  @override
  Future<Either<PokemonFailure, PokemonSpecies>> getPokemonSpecies(
    String url,
  ) => _fetch<RawJson, PokemonSpecies>(
    url,
    (json, _) => mapRawPokemonSpecies(json),
  );

  @override
  Future<Either<PokemonFailure, EvolutionChain>> getEvolutionChain(
    String url,
  ) => _fetch<RawJson, EvolutionChain>(
    url,
    (json, _) => mapRawEvolutionChain(json),
  );

  @override
  Future<Either<PokemonFailure, AbilityDetail>> getAbilityDetail(String name) {
    final url = name.startsWith('http')
        ? name
        : PokeApiUrlHelper.abilityUrl(name);
    return _fetch<RawJson, AbilityDetail>(
      url,
      (json, _) => mapRawAbilityDetail(json),
    );
  }

  @override
  Future<Either<PokemonFailure, Unit>> clearCache() async {
    _catalog = null;
    _catalogRetryAfter = null;
    _inFlightIndex = null;
    _catalogEpoch++;
    try {
      await _cache.clear();
      return right(unit);
    } catch (error) {
      return left(_toFailure(error));
    } finally {
      _catalog = null;
      _catalogRetryAfter = null;
      _catalogEpoch++;
    }
  }

  @override
  Future<Either<PokemonFailure, int>> getCacheSize() async {
    try {
      return right(await _cache.size());
    } catch (error) {
      return left(_toFailure(error));
    }
  }

  Future<Either<PokemonFailure, T>> _fetch<J, T>(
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
      return right(toEntity(response.data, response.isStale));
    } catch (error) {
      return left(_toFailure(error));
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
