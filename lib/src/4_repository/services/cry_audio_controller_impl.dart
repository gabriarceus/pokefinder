import 'dart:async';

import 'package:en_logger/en_logger.dart';
import 'package:injectable/injectable.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meta/meta.dart';
import 'package:pokefinder/src/3_domain/services/cry_audio_controller.dart';

/// [CryAudioController] backed by a [just_audio] [AudioPlayer].
///
/// Each instance owns its own player and subscriptions; resolve a fresh
/// instance per screen and call [dispose] when done.
@Injectable(as: CryAudioController)
class JustAudioCryController implements CryAudioController {
  JustAudioCryController(this._logger) : _player = AudioPlayer() {
    _init();
  }

  @visibleForTesting
  JustAudioCryController.withPlayer(this._logger, this._player) {
    _init();
  }

  static const _prefix = 'CryAudioController';
  static const _loadTimeout = Duration(seconds: 10);

  final EnLogger _logger;
  final AudioPlayer _player;
  final StreamController<CryPlaybackState> _controller =
      StreamController<CryPlaybackState>.broadcast();

  late final StreamSubscription<PlaybackEvent> _playbackSubscription;
  late final StreamSubscription<PlayerException> _errorSubscription;
  late final StreamSubscription<PlayerState> _playerStateSubscription;

  String? _currentUrl;
  bool _loading = false;
  bool _unavailable = false;
  int _generation = 0;
  CryPlaybackState _last = const CryPlaybackState();

  void _init() {
    _playbackSubscription = _player.playbackEventStream.listen(
      (event) {
        _logger.info(
          'Playback event: ${event.processingState}',
          prefix: _prefix,
        );
      },
      onError: (Object e, StackTrace _) =>
          _handlePlaybackFailure('Playback error', e),
    );
    _errorSubscription = _player.errorStream.listen(
      (error) => _handlePlaybackFailure('Playback error', error),
      onError: (Object e, StackTrace _) =>
          _handlePlaybackFailure('Playback error', e),
    );
    _playerStateSubscription = _player.playerStateStream.listen(
      (_) => _emit(),
      onError: (Object e, StackTrace _) =>
          _handlePlaybackFailure('Playback state error', e),
    );
  }

  void _handlePlaybackFailure(String message, Object error) {
    _logger.error('$message: $error', prefix: _prefix);
    _unavailable = true;
    _loading = false;
    _emit();
  }

  @override
  Stream<CryPlaybackState> get stateStream => _controller.stream;

  @override
  CryPlaybackState get state => _snapshot();

  CryPlaybackState _snapshot() {
    final playerState = _player.playerState;
    return CryPlaybackState(
      currentUrl: _currentUrl,
      playing: playerState.playing && !_unavailable,
      completed:
          playerState.processingState == ProcessingState.completed &&
          !_unavailable,
      loading: _loading,
      unavailable: _unavailable,
    );
  }

  void _emit() {
    if (_controller.isClosed) return;
    final next = _snapshot();
    if (next == _last) return;
    _last = next;
    _controller.add(next);
  }

  @override
  Future<void> play(String url) async {
    final generation = ++_generation;
    final canReplay =
        _currentUrl == url &&
        !_unavailable &&
        !_loading &&
        _player.processingState != ProcessingState.idle;
    await _replayOrLoad(url, generation, replay: canReplay);
  }

  @override
  Future<void> setVolume(double volume) => _guard(
    'Error setting volume',
    () => _player.setVolume(volume.clamp(0.0, 1.0)),
  );

  @override
  Future<void> toggle(String url) async {
    final generation = ++_generation;
    final playerState = _player.playerState;
    final isReady = _currentUrl == url && !_unavailable;

    if (isReady &&
        playerState.playing &&
        playerState.processingState != ProcessingState.completed) {
      _loading = false;
      await _guard(
        'Error stopping audio',
        _player.stop,
        generation: generation,
      );
      _emit();
      return;
    }

    final canReplay =
        isReady &&
        !_loading &&
        playerState.processingState == ProcessingState.completed;
    await _replayOrLoad(url, generation, replay: canReplay);
  }

  @override
  Future<void> stop() async {
    final generation = ++_generation;
    _currentUrl = null;
    _loading = false;
    _unavailable = false;
    await _guard('Error stopping audio', _player.stop, generation: generation);
    _emit();
  }

  Future<void> _replayOrLoad(
    String url,
    int generation, {
    required bool replay,
  }) async {
    if (replay) {
      final sought = await _guard(
        'Error seeking audio',
        () => _player.seek(Duration.zero),
        generation: generation,
      );
      if (!sought || generation != _generation) return;
      await _guard('Error playing audio', _player.play, generation: generation);
      return;
    }

    final loaded = await _load(url, generation);
    if (loaded && generation == _generation) {
      await _guard('Error playing audio', _player.play, generation: generation);
    }
  }

  Future<bool> _guard(
    String label,
    Future<void> Function() action, {
    int? generation,
  }) async {
    try {
      await action();
      return true;
    } catch (e) {
      if (generation == null || generation == _generation) {
        _handlePlaybackFailure(label, e);
      }
      return false;
    }
  }

  Future<bool> _load(String url, int generation) async {
    _currentUrl = url;
    _loading = true;
    _unavailable = false;
    _emit();
    try {
      if (_player.processingState != ProcessingState.idle &&
          !await _guard(
            'Error stopping audio',
            _player.stop,
            generation: generation,
          )) {
        return false;
      }
      if (generation != _generation) return false;
      await _player
          .setAudioSource(AudioSource.uri(Uri.parse(url)), preload: true)
          .timeout(_loadTimeout);
      _logger.info('Audio source loaded successfully', prefix: _prefix);
      return generation == _generation && !_unavailable;
    } on TimeoutException catch (e) {
      if (generation != _generation) return false;
      _logger.error('Error loading audio source: $e', prefix: _prefix);
      await _stopQuietly();
      if (generation != _generation) return false;
      _unavailable = true;
      return false;
    } catch (e) {
      if (generation != _generation) return false;
      _logger.error('Error loading audio source: $e', prefix: _prefix);
      _unavailable = true;
      return false;
    } finally {
      if (generation == _generation) {
        _loading = false;
        _emit();
      }
    }
  }

  Future<void> _stopQuietly() async {
    try {
      await _player.stop();
    } catch (e) {
      _logger.error('Error stopping audio: $e', prefix: _prefix);
    }
  }

  @override
  Future<void> dispose() async {
    _generation++;
    await _playbackSubscription.cancel();
    await _errorSubscription.cancel();
    await _playerStateSubscription.cancel();
    await _controller.close();
    await _player.dispose();
  }
}
