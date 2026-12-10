import 'package:en_logger/en_logger.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:injectable/injectable.dart';
import 'package:pokefinder/bootstrap.dart';
import 'package:pokefinder/src/1_presentation/presentation.dart';
import 'package:pokefinder/src/2_application/application.dart';
import 'package:pokefinder/bootstrap/mobile_storage_initializer.dart';

void main() {
  bootstrap(then: () => const MyApp());
}

/// Whether the `dev` flavor runs on the mock repository instead of PokeAPI.
///
/// Set `--dart-define=USE_MOCK=false` to point a dev build at the live API.
const _kUseMockData = bool.fromEnvironment('USE_MOCK', defaultValue: true);

/// Stable log prefix for startup failures.
const _kStartupPrefix = 'Bootstrap';

/// Whether a startup attempt is currently running, so repeated Retry taps
/// cannot race `getIt.reset()`/`init()` or the storage initialization.
bool _bootstrapInFlight = false;

/// Executes mobile application startup with isolated storage initialization.
///
/// If storage or dependency setup fails, renders [StartupErrorApp] with a retry action
/// instead of crashing before the first frame renders. Concurrent calls (for
/// example repeated Retry taps while a previous attempt is still running) are
/// ignored.
Future<void> bootstrap({
  required Widget Function() then,
  Future<void> Function()? initializeStorage,
  void Function(Widget)? appRunner,
}) async {
  if (_bootstrapInFlight) return;
  _bootstrapInFlight = true;

  WidgetsFlutterBinding.ensureInitialized();
  final run = appRunner ?? runApp;

  try {
    if (initializeStorage != null) {
      await initializeStorage();
    } else {
      await initializeMobileStorage();
    }

    await configureDependencies(
      appFlavor == 'dev' && _kUseMockData ? Environment.dev : Environment.prod,
    );
    run(then());
  } catch (error, stackTrace) {
    _logStartupError(error, stackTrace);
    run(
      StartupErrorApp(
        onRetry: () => bootstrap(
          then: then,
          initializeStorage: initializeStorage,
          appRunner: appRunner,
        ),
        errorMessage: kDebugMode ? error.toString() : null,
      ),
    );
  } finally {
    _bootstrapInFlight = false;
  }
}

/// Logs a startup failure with its stack trace in debug builds, so a failed
/// bootstrap is still diagnosable from the console.
void _logStartupError(Object error, StackTrace stackTrace) {
  if (!kDebugMode) return;
  if (getIt.isRegistered<EnLogger>()) {
    getIt<EnLogger>().error(
      'Startup failed',
      prefix: _kStartupPrefix,
      error: error,
      stackTrace: stackTrace,
    );
    return;
  }
  debugPrint('[$_kStartupPrefix] Startup failed: $error\n$stackTrace');
}

/// The main app root widget.
class MyApp extends StatelessWidget {
  /// Constructs a [MyApp] with an optional [router] override.
  const MyApp({super.key, this.router});

  final GoRouter? router;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: getIt<PreferencesCubit>()),
        BlocProvider.value(value: getIt<LanguageCubit>()),
        BlocProvider.value(value: getIt<FavoritesCubit>()),
        BlocProvider.value(value: getIt<RecentHistoryCubit>()),
        BlocProvider.value(value: getIt<ComparisonCubit>()),
        BlocProvider.value(value: getIt<TeamsCubit>()),
      ],
      child: BlocSelector<PreferencesCubit, PreferencesState, ThemeMode>(
        selector: (state) => state.themeMode,
        builder: (context, themeMode) {
          return BlocSelector<LanguageCubit, LanguageState, Locale?>(
            selector: (state) => state.locale,
            builder: (context, locale) {
              return MaterialApp.router(
                routerConfig: router ?? appRouter,
                themeMode: themeMode,
                theme: AppPalette.lightTheme,
                darkTheme: AppPalette.darkTheme,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: locale,
                debugShowCheckedModeBanner: false,
              );
            },
          );
        },
      ),
    );
  }
}
