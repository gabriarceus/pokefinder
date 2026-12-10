import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/src/1_presentation/extensions/language_ext.dart';
import 'package:pokefinder/src/1_presentation/router/app_routes.dart';
import 'package:pokefinder/src/1_presentation/widgets/empty_state_view.dart';

const _kSadAzurillAsset = 'assets/images/sad_azurill.png';

/// Fallback screen rendered when a route does not exist or route parameters are
/// malformed.
class RouteErrorPage extends StatelessWidget {
  const RouteErrorPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t();

    return Scaffold(
      appBar: AppBar(title: Text(t.routeNotFoundTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: EmptyStateView(
                icon: Icons.search_off_rounded,
                title: t.routeNotFoundTitle,
                message: t.routeNotFoundMessage,
                action: FilledButton.icon(
                  onPressed: () => context.go(AppRoutes.home),
                  icon: const Icon(Icons.home_outlined),
                  label: Text(t.goHome),
                ),
              ),
            ),
            // The illustration sits below the scrollable content, so short
            // landscape screens never push it over the text.
            IgnorePointer(
              child: Image.asset(
                _kSadAzurillAsset,
                height: 120,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
