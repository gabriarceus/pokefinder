import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/src/1_presentation/router/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:pokefinder/l10n/app_localizations.dart';
import 'package:pokefinder/src/1_presentation/widgets/empty_state_view.dart';

const _kSadAzurillAsset = 'assets/images/sad_azurill.png';

/// Fallback screen rendered when a route does not exist or route parameters are malformed.
class RouteErrorPage extends StatelessWidget {
  const RouteErrorPage({super.key, this.errorMessage});

  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.routeNotFoundTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: EmptyStateView(
                icon: Icons.search_off_rounded,
                title: l10n.routeNotFoundTitle,
                message: errorMessage ?? l10n.routeNotFoundMessage,
                action: FilledButton.icon(
                  onPressed: () => context.go(AppRoutes.home),
                  icon: const Icon(Icons.home_outlined),
                  label: Text(l10n.goHome),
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
