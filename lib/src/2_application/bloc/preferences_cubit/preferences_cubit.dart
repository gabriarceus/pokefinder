import 'package:en_logger/en_logger.dart';
import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

/// User preferences state for theme, measurements, audio, and cache metrics.
class PreferencesState extends Equatable {
  const PreferencesState({
    this.themeMode = ThemeMode.system,
    this.unitSystem = UnitSystem.metric,
    this.autoPlayCry = false,
    this.cryVolume = 1.0,
    this.cacheSizeBytes = 0,
  });

  /// Active application theme mode.
  final ThemeMode themeMode;

  /// Active measurement unit system.
  final UnitSystem unitSystem;

  /// Whether cries automatically play upon opening the detail view.
  final bool autoPlayCry;

  /// Playback volume for Pokémon cries (0.0 to 1.0).
  final double cryVolume;

  /// Approximate cache size in bytes.
  final int cacheSizeBytes;

  PreferencesState copyWith({
    ThemeMode? themeMode,
    UnitSystem? unitSystem,
    bool? autoPlayCry,
    double? cryVolume,
    int? cacheSizeBytes,
  }) {
    return PreferencesState(
      themeMode: themeMode ?? this.themeMode,
      unitSystem: unitSystem ?? this.unitSystem,
      autoPlayCry: autoPlayCry ?? this.autoPlayCry,
      cryVolume: cryVolume ?? this.cryVolume,
      cacheSizeBytes: cacheSizeBytes ?? this.cacheSizeBytes,
    );
  }

  @override
  List<Object?> get props => [
    themeMode,
    unitSystem,
    autoPlayCry,
    cryVolume,
    cacheSizeBytes,
  ];
}

/// Manages persistent application settings and preferences.
@lazySingleton
class PreferencesCubit extends HydratedCubit<PreferencesState> {
  PreferencesCubit(this._logger, this._repository)
    : super(const PreferencesState());

  static const _prefix = 'PreferencesCubit';
  final EnLogger _logger;
  final IPokemonRepository _repository;
  int _cacheGeneration = 0;

  /// Sets the application theme mode.
  void setThemeMode(ThemeMode mode) {
    _logger.info('Setting theme mode: $mode', prefix: _prefix);
    emit(state.copyWith(themeMode: mode));
  }

  /// Sets the measurement unit system.
  void setUnitSystem(UnitSystem unit) {
    _logger.info('Setting unit system: $unit', prefix: _prefix);
    emit(state.copyWith(unitSystem: unit));
  }

  /// Sets whether cries should automatically play on detail view load.
  void setAutoPlayCry(bool autoPlay) {
    _logger.info('Setting auto-play cry: $autoPlay', prefix: _prefix);
    emit(state.copyWith(autoPlayCry: autoPlay));
  }

  /// Sets the Pokémon cry playback volume.
  void setCryVolume(double volume) {
    if (!volume.isFinite) {
      _logger.error('Ignoring non-finite cry volume: $volume', prefix: _prefix);
      return;
    }
    emit(state.copyWith(cryVolume: volume.clamp(0.0, 1.0)));
  }

  /// Refreshes the approximate cache size.
  ///
  /// A refresh started before [clearCache] cannot overwrite the cleared size.
  Future<void> refreshCacheSize() async {
    final generation = ++_cacheGeneration;
    final result = await _repository.getCacheSize();
    if (isClosed || generation != _cacheGeneration) return;
    switch (result) {
      case Err(:final failure):
        _logger.error('Failed to get cache size: $failure', prefix: _prefix);
      case Ok(value: final bytes):
        emit(state.copyWith(cacheSizeBytes: bytes));
    }
  }

  /// Clears repository cache and refreshes cache size.
  ///
  /// Returns whether the cache was cleared.
  Future<bool> clearCache() async {
    _logger.info('Clearing application cache', prefix: _prefix);
    final result = await _repository.clearCache();
    if (isClosed) return false;
    switch (result) {
      case Err(:final failure):
        _logger.error('Failed to clear cache: $failure', prefix: _prefix);
        return false;
      case Ok():
        // Invalidate refreshes still holding a pre-clear byte count.
        _cacheGeneration++;
        emit(state.copyWith(cacheSizeBytes: 0));
        await refreshCacheSize();
        return true;
    }
  }

  @override
  PreferencesState fromJson(Map<String, dynamic> json) {
    final rawThemeIndex = json['themeMode'];
    final themeMode =
        (rawThemeIndex is int &&
            rawThemeIndex >= 0 &&
            rawThemeIndex < ThemeMode.values.length)
        ? ThemeMode.values[rawThemeIndex]
        : ThemeMode.system;

    final rawUnitIndex = json['unitSystem'];
    final unitSystem =
        (rawUnitIndex is int &&
            rawUnitIndex >= 0 &&
            rawUnitIndex < UnitSystem.values.length)
        ? UnitSystem.values[rawUnitIndex]
        : UnitSystem.metric;

    final rawAutoPlayCry = json['autoPlayCry'];
    final autoPlayCry = rawAutoPlayCry is bool ? rawAutoPlayCry : false;
    final rawCryVolume = json['cryVolume'];
    final cryVolume = rawCryVolume is num && rawCryVolume.isFinite
        ? rawCryVolume.toDouble().clamp(0.0, 1.0)
        : 1.0;

    return PreferencesState(
      themeMode: themeMode,
      unitSystem: unitSystem,
      autoPlayCry: autoPlayCry,
      cryVolume: cryVolume,
    );
  }

  @override
  Map<String, dynamic> toJson(PreferencesState state) => {
    'themeMode': state.themeMode.index,
    'unitSystem': state.unitSystem.index,
    'autoPlayCry': state.autoPlayCry,
    'cryVolume': state.cryVolume,
  };

  @override
  @disposeMethod
  Future<void> close() => super.close();
}
