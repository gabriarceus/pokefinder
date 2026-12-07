import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/l10n/app_localizations.dart';
import 'package:pokefinder/src/1_presentation/helpers/localization_delegates.dart';
import 'package:pokefinder/src/1_presentation/pages/startup_error/startup_error_page.dart';
import 'package:pokefinder/src/1_presentation/theme/app_palette.dart';

void main() {
  group('StartupErrorPage', () {
    testWidgets('renders title, message, and calls onRetry when tapped', (
      tester,
    ) async {
      var retryCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: StartupErrorPage(
            onRetry: () => retryCalled = true,
            errorMessage: 'Storage path unavailable',
          ),
        ),
      );

      expect(find.text('Startup Failed'), findsOneWidget);
      expect(find.text('Storage path unavailable'), findsOneWidget);
      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.byType(FilledButton));
      await tester.pump();

      expect(retryCalled, isTrue);
    });

    testWidgets('StartupErrorApp applies the app theme', (tester) async {
      await tester.pumpWidget(StartupErrorApp(onRetry: () {}));

      final theme = Theme.of(tester.element(find.byType(StartupErrorPage)));
      expect(
        theme.colorScheme.primary,
        AppPalette.lightTheme.colorScheme.primary,
      );
      expect(
        theme.scaffoldBackgroundColor,
        AppPalette.lightTheme.scaffoldBackgroundColor,
      );
    });

    testWidgets(
      'renders localized fallback message when errorMessage is omitted',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            home: StartupErrorPage(onRetry: () {}),
          ),
        );

        expect(find.text('Startup Failed'), findsOneWidget);
        expect(
          find.text(
            'An error occurred while initializing app storage. Please try again.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('scrolls on a short screen instead of overflowing', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 300);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: StartupErrorPage(onRetry: () {}),
        ),
      );

      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders Italian localization correctly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('it'),
          home: StartupErrorPage(onRetry: () {}),
        ),
      );

      expect(find.text('Avvio non riuscito'), findsOneWidget);
      expect(
        find.text(
          "Si è verificato un errore durante l'inizializzazione della memoria. Riprova.",
        ),
        findsOneWidget,
      );
      expect(find.text('Riprova'), findsOneWidget);
    });
  });
}
