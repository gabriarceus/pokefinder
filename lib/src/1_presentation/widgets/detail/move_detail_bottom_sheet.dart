import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/l10n/translation_helper.dart';
import 'package:pokefinder/src/1_presentation/di/presentation_bloc_factory.dart';
import 'package:pokefinder/src/1_presentation/extensions/language_ext.dart';
import 'package:pokefinder/src/1_presentation/extensions/pokemon_failure_ext.dart';
import 'package:pokefinder/src/1_presentation/widgets/failure_retry_card.dart';
import 'package:pokefinder/src/1_presentation/widgets/section_title.dart';
import 'package:pokefinder/src/1_presentation/widgets/surface_card.dart';
import 'package:pokefinder/src/2_application/bloc/load_cubit/load_cubit.dart';
import 'package:pokefinder/src/2_application/bloc/load_cubit/load_state.dart';
import 'package:pokefinder/src/3_domain/entities/move_detail.dart';
import 'package:pokefinder/src/3_domain/helpers/text_normalizer.dart';

class MoveDetailBottomSheet extends StatelessWidget {
  const MoveDetailBottomSheet({
    super.key,
    required this.moveName,
    required this.capitalizedName,
  });

  final String moveName;
  final String capitalizedName;

  static void show(
    BuildContext context,
    String moveName,
    String capitalizedName,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => MoveDetailBottomSheet(
        moveName: moveName,
        capitalizedName: capitalizedName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => createLoadCubit((repo) => repo.getMoveDetail(moveName)),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  capitalizedName,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                BlocBuilder<LoadCubit<MoveDetail>, LoadState<MoveDetail>>(
                  builder: (context, state) => switch (state) {
                    LoadInProgress() => const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32.0),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    LoadFailure(:final failure) => FailureRetryCard(
                      message: failure.localizedMessage(context),
                      onRetry: () =>
                          context.read<LoadCubit<MoveDetail>>().load(),
                    ),
                    LoadSuccess(:final value) => _MoveDetailContent(
                      moveDetail: value,
                    ),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MoveDetailContent extends StatelessWidget {
  const _MoveDetailContent({required this.moveDetail});

  final MoveDetail moveDetail;

  @override
  Widget build(BuildContext context) {
    final t = context.t();
    final locale = Localizations.localeOf(context).languageCode;

    final typeName = moveDetail.type != null
        ? context.translateType(moveDetail.type!.apiName)
        : '-';

    final damageClassName = context.translateDamageClass(
      moveDetail.damageClass,
    );

    final localizedText = moveDetail.flavorTexts[locale]?.trim();
    final englishText = moveDetail.flavorTexts['en']?.trim();
    final effectText = (localizedText != null && localizedText.isNotEmpty)
        ? localizedText
        : (englishText != null && englishText.isNotEmpty)
        ? englishText
        : '-';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          spacing: 12,
          runSpacing: 12,
          children: [
            _StatBadge(label: t.moveDetailType, value: typeName),
            _StatBadge(label: t.moveDetailClass, value: damageClassName),
            _StatBadge(
              label: t.moveDetailPower,
              value: moveDetail.power?.toString() ?? '-',
            ),
            _StatBadge(
              label: t.moveDetailAccuracy,
              value: moveDetail.accuracy?.toString() ?? '-',
            ),
            _StatBadge(
              label: t.moveDetailPP,
              value: moveDetail.pp?.toString() ?? '-',
            ),
          ],
        ),
        const SizedBox(height: 24),
        SectionTitle(t.moveDetailEffect),
        SurfaceCard(
          alpha: 0.4,
          borderRadius: 12,
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              TextNormalizer.cleanPokeApiText(effectText),
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(height: 1.4),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatBadge extends StatelessWidget {
  const _StatBadge({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            value,
            style: TextStyle(fontWeight: FontWeight.bold, color: primary),
          ),
        ),
      ],
    );
  }
}
