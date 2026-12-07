import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/l10n/app_localizations.dart';

/// Loading page of the detail screen, with a back button.
class DetailLoading extends StatelessWidget {
  const DetailLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 16),
          Text(AppLocalizations.of(context).loading),
        ],
      ),
    );
  }
}
