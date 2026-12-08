import 'dart:async';

import 'package:en_logger/en_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pokefinder/src/3_domain/services/cry_audio_controller.dart';
import 'package:pokefinder/src/4_repository/services/cry_audio_controller_impl.dart';

class _MockEnLogger extends Mock implements EnLogger {}

class _MockAudioPlayer extends Mock implements AudioPlayer {}

class _FakeAudioSource extends Fake implements AudioSource {}

void main() {
  late _MockEnLogger logger;
  late _MockAudioPlayer player;
  late StreamController<PlaybackEvent> playbackEventController;
  late StreamController<PlayerException> errorController;
  late StreamController<PlayerState> playerStateController;
  late JustAudioCryController controller;

  setUpAll(() {
    registerFallbackValue(_FakeAudioSource());
    registerFallbackValue(Duration.zero);
  });

  setUp(() {
    logger = _MockEnLogger();
    player = _MockAudioPlayer();
    playbackEventController = StreamController<PlaybackEvent>.broadcast();
    errorController = StreamController<PlayerException>.broadcast();
    playerStateController = StreamController<PlayerState>.broadcast();

    when(
      () => player.playbackEventStream,
    ).thenAnswer((_) => playbackEventController.stream);
    when(() => player.errorStream).thenAnswer((_) => errorController.stream);
    when(
      () => player.playerStateStream,
    ).thenAnswer((_) => playerStateController.stream);
    when(
      () => player.playerState,
    ).thenReturn(PlayerState(false, ProcessingState.idle));
    when(() => player.processingState).thenReturn(ProcessingState.idle);
    when(() => player.stop()).thenAnswer((_) async {});
    when(() => player.seek(any())).thenAnswer((_) async {});
    when(() => player.play()).thenAnswer((_) async {});
    when(() => player.setVolume(any())).thenAnswer((_) async {});
    when(() => player.dispose()).thenAnswer((_) async {});

    controller = JustAudioCryController.withPlayer(logger, player);
  });

  tearDown(() async {
    await playbackEventController.close();
    await errorController.close();
    await playerStateController.close();
  });

  group('JustAudioCryController', () {
    const testUrl = 'https://example.com/cry.ogg';

    test('stop cancels a pending cry before playback starts', () async {
      final pending = Completer<Duration?>();
      when(
        () => player.setAudioSource(any(), preload: any(named: 'preload')),
      ).thenAnswer((_) => pending.future);
      final playing = controller.play(testUrl);
      await pumpEventQueue();
      expect(controller.state.loading, isTrue);
      await controller.stop();
      pending.complete(const Duration(seconds: 1));
      await playing;
      expect(controller.state.currentUrl, isNull);
      expect(controller.state.loading, isFalse);
      verifyNever(() => player.play());
      await controller.dispose();
    });

    test('load failure emits unavailable state and does not play', () async {
      when(
        () => player.setAudioSource(any(), preload: any(named: 'preload')),
      ).thenThrow(Exception('Network error'));

      final emittedStates = <CryPlaybackState>[];
      final subscription = controller.stateStream.listen(emittedStates.add);

      await controller.toggle(testUrl);
      await pumpEventQueue();

      expect(controller.state.unavailable, isTrue);
      expect(controller.state.loading, isFalse);
      expect(controller.state.playing, isFalse);
      expect(controller.state.currentUrl, testUrl);
      verifyNever(() => player.play());

      // Should have emitted loading state then unavailable state
      expect(emittedStates.any((s) => s.loading && !s.unavailable), isTrue);
      expect(emittedStates.any((s) => !s.loading && s.unavailable), isTrue);

      await subscription.cancel();
    });

    test('retry after load failure succeeds and invokes play', () async {
      // First attempt fails
      when(
        () => player.setAudioSource(any(), preload: any(named: 'preload')),
      ).thenThrow(Exception('Network error'));

      await controller.toggle(testUrl);
      expect(controller.state.unavailable, isTrue);

      // Retry attempt succeeds
      when(
        () => player.setAudioSource(any(), preload: any(named: 'preload')),
      ).thenAnswer((_) async => const Duration(seconds: 1));

      await controller.toggle(testUrl);

      expect(controller.state.unavailable, isFalse);
      expect(controller.state.loading, isFalse);
      verify(() => player.play()).called(1);
    });

    test('error stream marks a loading controller as unavailable', () async {
      final pendingLoad = Completer<Duration?>();
      when(
        () => player.setAudioSource(any(), preload: any(named: 'preload')),
      ).thenAnswer((_) => pendingLoad.future);
      final emittedStates = <CryPlaybackState>[];
      final subscription = controller.stateStream.listen(emittedStates.add);

      final playing = controller.play(testUrl);
      await pumpEventQueue();
      expect(controller.state.loading, isTrue);

      errorController.add(PlayerException(1, 'Playback decode error', null));
      await pumpEventQueue();

      expect(controller.state.unavailable, isTrue);
      expect(controller.state.loading, isFalse);
      expect(emittedStates.any((s) => s.unavailable && !s.loading), isTrue);

      pendingLoad.complete(const Duration(seconds: 1));
      await playing;
      await subscription.cancel();
    });

    test(
      'playback stream error also marks the controller unavailable',
      () async {
        playbackEventController.addError(Exception('Playback stream error'));
        await pumpEventQueue();

        expect(controller.state.unavailable, isTrue);
        expect(controller.state.loading, isFalse);
      },
    );

    test('toggle stops playback if currently playing the same url', () async {
      // First, successful load
      when(
        () => player.setAudioSource(any(), preload: any(named: 'preload')),
      ).thenAnswer((_) async => const Duration(seconds: 1));

      await controller.toggle(testUrl);
      verify(() => player.play()).called(1);

      // Simulate player state transitioning to playing
      when(
        () => player.playerState,
      ).thenReturn(PlayerState(true, ProcessingState.ready));

      // Toggle again
      await controller.toggle(testUrl);

      verify(() => player.stop()).called(1);
    });

    test('toggle seeks to start and replays when completed', () async {
      // First, successful load
      when(
        () => player.setAudioSource(any(), preload: any(named: 'preload')),
      ).thenAnswer((_) async => const Duration(seconds: 1));

      await controller.toggle(testUrl);

      // Simulate completed playback
      when(
        () => player.playerState,
      ).thenReturn(PlayerState(false, ProcessingState.completed));

      await controller.toggle(testUrl);

      verify(() => player.seek(Duration.zero)).called(1);
      verify(() => player.play()).called(2);
    });

    test('stops active player before loading new audio source', () async {
      when(() => player.processingState).thenReturn(ProcessingState.ready);
      when(
        () => player.setAudioSource(any(), preload: any(named: 'preload')),
      ).thenAnswer((_) async => const Duration(seconds: 1));

      await controller.toggle(testUrl);

      verify(() => player.stop()).called(1);
      verify(() => player.setAudioSource(any(), preload: true)).called(1);
    });

    test('setVolume clamps volume and delegates to player', () async {
      await controller.setVolume(0.8);
      verify(() => player.setVolume(0.8)).called(1);

      await controller.setVolume(1.5);
      verify(() => player.setVolume(1.0)).called(1);

      await controller.setVolume(-0.5);
      verify(() => player.setVolume(0.0)).called(1);
    });

    test('play re-plays current url from start without reloading', () async {
      when(() => player.processingState).thenReturn(ProcessingState.ready);
      when(
        () => player.setAudioSource(any(), preload: any(named: 'preload')),
      ).thenAnswer((_) async => const Duration(seconds: 1));

      await controller.play(testUrl);
      verify(() => player.play()).called(1);

      // Play same url again -> seeks to zero and plays
      await controller.play(testUrl);
      verify(() => player.seek(Duration.zero)).called(1);
      verify(() => player.play()).called(1);
    });

    test(
      'play while the same url is loading never leaves loading stuck',
      () async {
        final firstLoad = Completer<Duration?>();
        final secondLoad = Completer<Duration?>();
        var loadCount = 0;
        when(
          () => player.setAudioSource(any(), preload: any(named: 'preload')),
        ).thenAnswer((_) {
          loadCount++;
          return loadCount == 1 ? firstLoad.future : secondLoad.future;
        });

        final firstPlay = controller.play(testUrl);
        await pumpEventQueue();
        expect(controller.state.loading, isTrue);

        final secondPlay = controller.play(testUrl);
        await pumpEventQueue();
        secondLoad.complete(const Duration(seconds: 1));
        await secondPlay;

        expect(controller.state.loading, isFalse);
        expect(controller.state.unavailable, isFalse);
        verify(() => player.play()).called(1);

        firstLoad.complete(const Duration(seconds: 1));
        await firstPlay;
        expect(controller.state.loading, isFalse);
      },
    );

    test(
      'load timeout stops the player and marks the cry unavailable',
      () async {
        when(
          () => player.setAudioSource(any(), preload: any(named: 'preload')),
        ).thenAnswer(
          (_) => Future<Duration?>.error(TimeoutException('timeout')),
        );

        await controller.toggle(testUrl);
        await pumpEventQueue();

        expect(controller.state.unavailable, isTrue);
        expect(controller.state.loading, isFalse);
        verify(() => player.stop()).called(1);
      },
    );

    test(
      'player play exception does not escape and marks unavailable',
      () async {
        when(
          () => player.setAudioSource(any(), preload: any(named: 'preload')),
        ).thenAnswer((_) async => const Duration(seconds: 1));
        when(() => player.play()).thenThrow(Exception('play failed'));

        await expectLater(controller.play(testUrl), completes);

        expect(controller.state.unavailable, isTrue);
        expect(controller.state.loading, isFalse);
      },
    );

    test('seek exception does not escape and marks unavailable', () async {
      when(
        () => player.setAudioSource(any(), preload: any(named: 'preload')),
      ).thenAnswer((_) async => const Duration(seconds: 1));

      await controller.play(testUrl);
      clearInteractions(player);
      when(() => player.processingState).thenReturn(ProcessingState.ready);
      when(() => player.seek(any())).thenThrow(Exception('seek failed'));

      await controller.play(testUrl);

      expect(controller.state.unavailable, isTrue);
      verifyNever(() => player.play());
    });

    test('stop exception does not escape and marks unavailable', () async {
      when(
        () => player.setAudioSource(any(), preload: any(named: 'preload')),
      ).thenAnswer((_) async => const Duration(seconds: 1));
      await controller.toggle(testUrl);
      when(
        () => player.playerState,
      ).thenReturn(PlayerState(true, ProcessingState.ready));
      when(() => player.stop()).thenThrow(Exception('stop failed'));

      await expectLater(controller.toggle(testUrl), completes);

      expect(controller.state.unavailable, isTrue);
    });

    test('setVolume exception does not escape and marks unavailable', () async {
      when(() => player.setVolume(any())).thenThrow(Exception('volume failed'));

      await expectLater(controller.setVolume(0.5), completes);

      expect(controller.state.unavailable, isTrue);
    });

    test(
      'toggle during an in-flight reload of a completed cry does not wedge loading',
      () async {
        final stopCompleter = Completer<void>();
        when(() => player.stop()).thenAnswer((_) => stopCompleter.future);
        when(
          () => player.setAudioSource(any(), preload: any(named: 'preload')),
        ).thenAnswer((_) async => const Duration(seconds: 1));

        // Seed _currentUrl with a previously completed cry, then mark it unavailable.
        await controller.play(testUrl);
        when(
          () => player.playerState,
        ).thenReturn(PlayerState(false, ProcessingState.completed));
        when(
          () => player.processingState,
        ).thenReturn(ProcessingState.completed);
        errorController.add(PlayerException(1, 'Temporary error', null));
        await pumpEventQueue();

        // Call 1 begins reloading and suspends in stop() while state is still completed.
        final firstToggle = controller.toggle(testUrl);
        await pumpEventQueue();
        expect(controller.state.loading, isTrue);

        // Call 2 toggles the same URL before Call 1 finishes stop().
        final secondToggle = controller.toggle(testUrl);
        stopCompleter.complete();
        await Future.wait([firstToggle, secondToggle]);

        expect(controller.state.loading, isFalse);
      },
    );

    test(
      'slow timeout stop does not poison a newer load with unavailable',
      () async {
        final stopCompleter = Completer<void>();
        var loadCalls = 0;
        when(
          () => player.setAudioSource(any(), preload: any(named: 'preload')),
        ).thenAnswer((_) {
          loadCalls++;
          if (loadCalls == 1) {
            return Future<Duration?>.error(TimeoutException('timeout'));
          }
          return Future<Duration?>.value(const Duration(seconds: 1));
        });
        when(() => player.stop()).thenAnswer((_) => stopCompleter.future);

        final first = controller.play(testUrl);
        await pumpEventQueue();

        // Start a newer load while the first timeout's stop() is still pending.
        when(() => player.processingState).thenReturn(ProcessingState.idle);
        final second = controller.play('https://example.com/other.ogg');
        stopCompleter.complete();
        await Future.wait([first, second]);

        expect(controller.state.unavailable, isFalse);
        expect(controller.state.loading, isFalse);
        verify(() => player.play()).called(1);
      },
    );

    test(
      'dispose cancels subscriptions, closes stream, and disposes player',
      () async {
        await controller.dispose();

        errorController.add(PlayerException(1, 'Late error', null));
        await pumpEventQueue();

        verify(() => player.dispose()).called(1);
        verifyNever(() => logger.error(any(), prefix: any(named: 'prefix')));
        expect(controller.stateStream, emitsDone);
      },
    );
  });
}
