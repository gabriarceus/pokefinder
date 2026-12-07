import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/_app_bar.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/bold_label_value.dart';
import '../helpers/pump_app.dart';

void main() {
  Future<void> pumpInApp(WidgetTester tester, Widget child) {
    return mockNetworkImagesFor(
      () => tester.pumpApp(home: Scaffold(body: child)),
    );
  }

  /// [DetailAppBar] is a `SliverAppBar`, so it needs a scroll view around it.
  Widget appBarHost(Widget appBar) => Scaffold(
    body: CustomScrollView(
      slivers: [
        appBar,
        const SliverToBoxAdapter(child: SizedBox(height: 200)),
      ],
    ),
  );

  group('BoldLabelValue', () {
    testWidgets('renders nothing when the value is empty', (tester) async {
      await pumpInApp(
        tester,
        const BoldLabelValue(
          label: 'Ability 2',
          value: '',
          textColor: Colors.black,
        ),
      );

      expect(find.byType(Row), findsNothing);
      expect(find.textContaining('Ability 2'), findsNothing);
    });

    testWidgets('renders the label and the capitalized value', (tester) async {
      await pumpInApp(
        tester,
        const BoldLabelValue(
          label: 'Ability 1',
          value: 'overgrow',
          textColor: Colors.black,
        ),
      );

      expect(find.text('Ability 1: '), findsOneWidget);
      expect(find.text('Overgrow'), findsOneWidget);
    });
  });

  group('DetailAppBar stale indicator', () {
    testWidgets('displays cloud_off icon and tooltip when isStale is true', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        appBarHost(
          const DetailAppBar(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
            expandedHeight: kToolbarHeight + 120,
            background: SizedBox.shrink(),
            isStale: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
      expect(find.byTooltip('Offline cached data'), findsOneWidget);
    });

    testWidgets('hides cloud_off icon when isStale is false', (tester) async {
      await pumpInApp(
        tester,
        appBarHost(
          const DetailAppBar(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
            expandedHeight: kToolbarHeight + 120,
            background: SizedBox.shrink(),
            isStale: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.cloud_off_rounded), findsNothing);
    });
  });

  group('DetailAppBar compact actions', () {
    DetailAppBar fullActionsBar() => DetailAppBar(
      backgroundColor: Colors.blue,
      foregroundColor: Colors.white,
      expandedHeight: kToolbarHeight + 120,
      background: const SizedBox.shrink(),
      isStale: true,
      isFavorite: true,
      onToggleFavorite: () {},
      onToggleShiny: () {},
      onShare: () {},
      onCompare: () {},
      onTeam: () {},
    );

    testWidgets('fits on a 320 dp phone at 2.0 text scale with every action', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) =>
                const Scaffold(body: SizedBox.shrink()),
          ),
          GoRoute(
            path: '/detail',
            builder: (context, state) => appBarHost(fullActionsBar()),
          ),
        ],
      );
      await tester.pumpApp(
        router: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(2.0)),
          child: child!,
        ),
      );
      // Pushing a route adds the leading BackButton the real screen shows.
      unawaited(router.push('/detail'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(BackButton), findsOneWidget);
      // Primary actions and the stale indicator stay in the toolbar.
      expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
      expect(find.byTooltip('Toggle Shiny View'), findsOneWidget);
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
      // Secondary actions move into the overflow menu.
      expect(find.byIcon(Icons.link_rounded), findsNothing);

      await tester.tap(find.byTooltip('Show menu'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Copy link'), findsOneWidget);
      expect(find.text('Add to comparison'), findsOneWidget);
      expect(find.text('Add to team'), findsOneWidget);
    });
  });
}
