import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:en_logger/en_logger.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pokefinder/l10n/app_localizations.dart';
import 'package:pokefinder/src/1_presentation/helpers/localization_delegates.dart';
import 'package:pokefinder/src/1_presentation/theme/app_palette.dart';
import 'package:pokefinder/src/2_application/application.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

import 'in_memory_hydrated_storage.dart';

class _MockEnLogger extends Mock implements EnLogger {}

class _MockPokemonRepository extends Mock implements IPokemonRepository {}

/// The six app-lifetime cubits that `MyApp` provides at the app root.
///
/// Every cubit left out of the constructor is a fresh real instance with a
/// mock logger. The default [ComparisonCubit] and [PreferencesCubit] use a
/// repository that answers every call with a [NetworkUnavailableFailure].
/// When no hydrated cubit is passed in, the constructor installs a fresh
/// [InMemoryHydratedStorage] so persisted state cannot leak between tests;
/// otherwise it preserves the caller's existing storage via
/// [ensureHydratedStorage].
class TestAppCubits {
  TestAppCubits({
    PreferencesCubit? preferences,
    LanguageCubit? language,
    FavoritesCubit? favorites,
    RecentHistoryCubit? recentHistory,
    ComparisonCubit? comparison,
    TeamsCubit? teams,
  }) {
    final hasExternalHydratedCubit =
        preferences != null ||
        language != null ||
        favorites != null ||
        recentHistory != null ||
        teams != null;
    if (!hasExternalHydratedCubit) {
      HydratedBloc.storage = InMemoryHydratedStorage();
    } else {
      ensureHydratedStorage();
    }
    final logger = _MockEnLogger();
    this.preferences =
        preferences ?? PreferencesCubit(logger, _offlineRepository());
    this.language = language ?? LanguageCubit(logger);
    this.favorites = favorites ?? FavoritesCubit(logger);
    this.recentHistory = recentHistory ?? RecentHistoryCubit(logger);
    this.comparison =
        comparison ?? ComparisonCubit(logger, _offlineRepository());
    this.teams = teams ?? TeamsCubit(logger);
  }

  late final PreferencesCubit preferences;
  late final LanguageCubit language;
  late final FavoritesCubit favorites;
  late final RecentHistoryCubit recentHistory;
  late final ComparisonCubit comparison;
  late final TeamsCubit teams;

  static IPokemonRepository _offlineRepository() {
    final repository = _MockPokemonRepository();
    const offline = NetworkUnavailableFailure('offline');
    when(
      () => repository.getPokemon(any()),
    ).thenAnswer((_) async => left(offline));
    when(() => repository.getCacheSize()).thenAnswer((_) async => right(0));
    return repository;
  }

  /// Wraps [child] in a provider for each cubit.
  Widget provide(Widget child) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: preferences),
        BlocProvider.value(value: language),
        BlocProvider.value(value: favorites),
        BlocProvider.value(value: recentHistory),
        BlocProvider.value(value: comparison),
        BlocProvider.value(value: teams),
      ],
      child: child,
    );
  }

  /// Closes every cubit.
  Future<void> close() async {
    await preferences.close();
    await language.close();
    await favorites.close();
    await recentHistory.close();
    await comparison.close();
    await teams.close();
  }
}

extension PumpApp on WidgetTester {
  /// Pumps [home], or the screen [router] points to, inside the app shell:
  /// the app cubits, the app themes and the localizations for [locale].
  ///
  /// Uses [cubits] when given; otherwise builds a [TestAppCubits] and closes
  /// it at the end of the test. Storage isolation is handled by
  /// [TestAppCubits] when no hydrated cubit is passed in; callers that
  /// construct their own hydrated cubits must reset [HydratedBloc.storage]
  /// beforehand. [builder] is passed to the `MaterialApp`, for example to
  /// override the `MediaQuery`. Pumps one frame; settling is up to the test.
  Future<void> pumpApp({
    Widget? home,
    GoRouter? router,
    TestAppCubits? cubits,
    Locale locale = const Locale('en'),
    ThemeMode themeMode = ThemeMode.light,
    TransitionBuilder? builder,
  }) async {
    assert(
      (home == null) != (router == null),
      'Pass exactly one of home or router.',
    );
    final appCubits = cubits ?? TestAppCubits();
    if (cubits == null) addTearDown(appCubits.close);

    const delegates = appLocalizationsDelegates;
    const locales = AppLocalizations.supportedLocales;
    final app = router != null
        ? MaterialApp.router(
            routerConfig: router,
            theme: AppPalette.lightTheme,
            darkTheme: AppPalette.darkTheme,
            themeMode: themeMode,
            localizationsDelegates: delegates,
            supportedLocales: locales,
            locale: locale,
            builder: builder,
          )
        : MaterialApp(
            home: home,
            theme: AppPalette.lightTheme,
            darkTheme: AppPalette.darkTheme,
            themeMode: themeMode,
            localizationsDelegates: delegates,
            supportedLocales: locales,
            locale: locale,
            builder: builder,
          );
    await pumpWidget(appCubits.provide(app));
  }

  /// Pumps a detail tab [child] inside the [NestedScrollView] and
  /// [SliverOverlapAbsorber] shell that `PokemonDetailPage` provides.
  ///
  /// Pass [gameVersionCubit] when the tab reads `DetailGameVersionCubit`.
  Future<void> pumpDetailTab({
    required Widget child,
    DetailGameVersionCubit? gameVersionCubit,
    double headerHeight = 100,
    Size? viewportSize,
    TestAppCubits? cubits,
    Locale locale = const Locale('en'),
  }) {
    final body = gameVersionCubit == null
        ? child
        : BlocProvider<DetailGameVersionCubit>.value(
            value: gameVersionCubit,
            child: child,
          );
    Widget scrollView = NestedScrollView(
      headerSliverBuilder: (context, _) => [
        SliverOverlapAbsorber(
          handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
          sliver: SliverToBoxAdapter(child: SizedBox(height: headerHeight)),
        ),
      ],
      body: body,
    );
    if (viewportSize != null) {
      scrollView = SizedBox(
        width: viewportSize.width,
        height: viewportSize.height,
        child: scrollView,
      );
    }
    return pumpApp(
      home: Scaffold(body: scrollView),
      cubits: cubits,
      locale: locale,
    );
  }

  /// Flushes pending async work, waits for mounted [Image] widgets to resolve,
  /// and advances up to [maxFrames] frames until no frame is scheduled.
  ///
  /// The default budget (30 × 50 ms = 1.5 s of fake clock) settles route,
  /// sheet, SnackBar entrance animations and mock 1-second repository delays
  /// without expiring a 4-second SnackBar timer when an indeterminate progress
  /// indicator keeps scheduling frames.
  Future<void> settleBounded({
    int maxFrames = 30,
    Duration step = const Duration(milliseconds: 50),
  }) async {
    // Allow immediate microtasks/futures to build any new Image widgets, then
    // await their ImageStreams directly instead of sleeping for fixed delays.
    await pump();
    await _flushMountedImages();
    for (var i = 0; i < maxFrames; i++) {
      if (!binding.hasScheduledFrame) {
        await pump();
        if (!binding.hasScheduledFrame) break;
      }
      await pump(step);
    }
    await _flushMountedImages();
    await pump();
  }

  Future<void> _flushMountedImages() async {
    final resolved = <(ImageProvider<Object>, ImageConfiguration)>{};
    for (final element in find.byType(Image).evaluate()) {
      final widget = element.widget as Image;
      resolved.add((widget.image, createLocalImageConfiguration(element)));
    }
    if (resolved.isEmpty) return;
    await runAsync(() async {
      await Future.wait(
        resolved.map((entry) async {
          final (provider, config) = entry;
          final completer = Completer<void>();
          final stream = provider.resolve(config);
          late final ImageStreamListener listener;
          listener = ImageStreamListener(
            (info, _) {
              info.dispose();
              if (!completer.isCompleted) completer.complete();
            },
            onError: (_, _) {
              if (!completer.isCompleted) completer.complete();
            },
          );
          stream.addListener(listener);
          try {
            await completer.future.timeout(
              const Duration(milliseconds: 500),
              onTimeout: () {},
            );
          } finally {
            stream.removeListener(listener);
          }
        }),
      );
    });
  }
}
