import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/cry_play_button.dart';
import 'package:pokefinder/src/3_domain/services/cry_audio_controller.dart';

import '../helpers/pump_app.dart';

class _MockCryAudioController extends Mock implements CryAudioController {}

void main() {
  late _MockCryAudioController controller;

  setUp(() {
    controller = _MockCryAudioController();
    when(() => controller.state).thenReturn(const CryPlaybackState());
    when(
      () => controller.stateStream,
    ).thenAnswer((_) => const Stream<CryPlaybackState>.empty());
    when(() => controller.setVolume(any())).thenAnswer((_) async {});
    when(() => controller.toggle(any())).thenAnswer((_) async {});
  });

  Future<void> pumpButton(WidgetTester tester, {required String cryUrl}) {
    return tester.pumpApp(
      home: Scaffold(
        body: CryPlayButton(
          controller: controller,
          cryUrl: cryUrl,
          label: 'Latest',
          pokemonName: 'Pikachu',
        ),
      ),
    );
  }

  testWidgets('an empty URL is disabled and never toggles playback', (
    tester,
  ) async {
    await pumpButton(tester, cryUrl: '');
    await tester.pumpAndSettle();

    final semantics = tester.getSemantics(find.byType(CryPlayButton));
    expect(semantics.flagsCollection.isEnabled, Tristate.isFalse);
    expect(
      semantics.getSemanticsData().hasAction(SemanticsAction.tap),
      isFalse,
    );

    await tester.tap(find.byType(CryPlayButton));
    await tester.pump();

    verifyNever(() => controller.toggle(any()));
    verifyNever(() => controller.setVolume(any()));
  }, semanticsEnabled: true);

  testWidgets('tapping a playable cry applies the volume then toggles it', (
    tester,
  ) async {
    await pumpButton(tester, cryUrl: 'cry.ogg');
    await tester.pumpAndSettle();

    final semantics = tester.getSemantics(find.byType(CryPlayButton));
    expect(semantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

    await tester.tap(find.byType(CryPlayButton));
    await tester.pump();

    verifyInOrder([
      () => controller.setVolume(1.0),
      () => controller.toggle('cry.ogg'),
    ]);
  }, semanticsEnabled: true);

  group('cryButtonModeFor', () {
    const url = 'cry-a';
    const otherUrl = 'cry-b';

    test('unavailable when url is empty', () {
      expect(
        cryButtonModeFor(const CryPlaybackState(), ''),
        CryButtonMode.unavailable,
      );
    });

    test('unavailable when this url has unavailable state', () {
      expect(
        cryButtonModeFor(
          const CryPlaybackState(currentUrl: url, unavailable: true),
          url,
        ),
        CryButtonMode.unavailable,
      );
    });

    test('play when this url is not the current source', () {
      expect(
        cryButtonModeFor(const CryPlaybackState(), url),
        CryButtonMode.play,
      );
      expect(
        cryButtonModeFor(
          const CryPlaybackState(currentUrl: otherUrl, playing: true),
          url,
        ),
        CryButtonMode.play,
      );
    });

    test('loading when this url is the current source and loading', () {
      expect(
        cryButtonModeFor(
          const CryPlaybackState(currentUrl: url, loading: true),
          url,
        ),
        CryButtonMode.loading,
      );
    });

    test('stop when this url is the current source and playing', () {
      expect(
        cryButtonModeFor(
          const CryPlaybackState(currentUrl: url, playing: true),
          url,
        ),
        CryButtonMode.stop,
      );
    });

    test('replay when this url is the current source and completed', () {
      expect(
        cryButtonModeFor(
          const CryPlaybackState(
            currentUrl: url,
            playing: true,
            completed: true,
          ),
          url,
        ),
        CryButtonMode.replay,
      );
    });
  });
}
