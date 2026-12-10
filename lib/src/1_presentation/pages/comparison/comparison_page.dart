import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:pokefinder/l10n/translation_helper.dart';
import 'package:pokefinder/src/1_presentation/extensions/language_ext.dart';
import 'package:pokefinder/src/1_presentation/extensions/pokemon_failure_ext.dart';
import 'package:pokefinder/src/1_presentation/helpers/pokemon_link_copy.dart';
import 'package:pokefinder/src/1_presentation/pages/comparison/widgets/comparison_stats.dart';
import 'package:pokefinder/src/1_presentation/router/app_routes.dart';
import 'package:pokefinder/src/1_presentation/widgets/empty_state_view.dart';
import 'package:pokefinder/src/1_presentation/widgets/section_title.dart';
import 'package:pokefinder/src/1_presentation/widgets/sprite_box_image.dart';
import 'package:pokefinder/src/1_presentation/widgets/type_chip.dart';
import 'package:pokefinder/src/2_application/application.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

/// Side-by-side comparison of up to two Pokémon.
///
/// Each side shows its own loading or failure state, so a failure on one side
/// never hides the other.
class ComparisonPage extends StatelessWidget {
  const ComparisonPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t();
    return BlocBuilder<ComparisonCubit, ComparisonState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: Text(t.compareTitle),
            actions: [
              if (!state.isEmpty)
                IconButton(
                  tooltip: t.compareClear,
                  icon: const Icon(Icons.clear_all_rounded),
                  onPressed: () => context.read<ComparisonCubit>().clear(),
                ),
            ],
          ),
          body: state.isEmpty
              ? EmptyStateView(
                  icon: Icons.compare_arrows_rounded,
                  title: t.compareEmptyTitle,
                  message: t.compareEmptyMessage,
                  action: FilledButton(
                    onPressed: () => context.push(AppRoutes.pokedex),
                    child: Text(t.browsePokedex),
                  ),
                )
              : _ComparisonCard(state: state),
        );
      },
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({required this.state});

  final ComparisonState state;

  @override
  Widget build(BuildContext context) {
    final first = state.entries.first;
    final second = state.entries.length > 1 ? state.entries[1] : null;
    final firstDetail = state.detailOf(first);
    final secondDetail = second == null ? null : state.detailOf(second);

    Widget sides(Widget Function(PokemonSummary entry) side, Widget empty) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: side(first)),
          const SizedBox(width: 12),
          Expanded(child: second == null ? empty : side(second)),
        ],
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              sides(
                (entry) => _SlotHeader(entry: entry),
                const SizedBox.shrink(),
              ),
              const SizedBox(height: 12),
              sides(
                (entry) => _IdentityColumn(
                  entry: entry,
                  detail: state.detailOf(entry),
                ),
                const _EmptySlot(),
              ),
              const Divider(height: 24),
              SectionTitle(context.t().baseStats),
              switch ((firstDetail, secondDetail)) {
                (LoadSuccess(value: final a), LoadSuccess(value: final b)) =>
                  ComparisonDualStats(first: a, second: b),
                _ => sides(
                  (entry) => switch (state.detailOf(entry)) {
                    LoadSuccess(value: final pokemon) => ComparisonSingleStats(
                      pokemon: pokemon,
                    ),
                    LoadInProgress() ||
                    LoadFailure() => const SizedBox.shrink(),
                  },
                  const SizedBox.shrink(),
                ),
              },
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotHeader extends StatelessWidget {
  const _SlotHeader({required this.entry});

  final PokemonSummary entry;

  @override
  Widget build(BuildContext context) {
    final t = context.t();
    final textTheme = Theme.of(context).textTheme;
    final entryRef = entry.toIndexEntry();
    final idDisplay = entryRef.dexNumberDisplay;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The number and name keep the full column width; the actions sit
        // below them instead of squeezing both into a narrow half column.
        Text(
          idDisplay,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.labelMedium,
        ),
        Text(
          context.translatePokemonIndexEntry(entryRef),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            IconButton(
              tooltip: t.shareLink,
              icon: const Icon(Icons.link_rounded),
              onPressed: () => copyPokemonLink(context, entry.name),
            ),
            IconButton(
              tooltip: t.compareRemove,
              icon: const Icon(Icons.close_rounded),
              onPressed: () =>
                  context.read<ComparisonCubit>().removeEntry(entry.id),
            ),
          ],
        ),
      ],
    );
  }
}

/// Sprite, types and size of one side, or its loading or failure state.
class _IdentityColumn extends StatelessWidget {
  const _IdentityColumn({required this.entry, required this.detail});

  final PokemonSummary entry;
  final LoadState<Pokemon> detail;

  @override
  Widget build(BuildContext context) {
    final t = context.t();
    switch (detail) {
      case LoadInProgress():
        return const Center(
          child: SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      case LoadFailure(:final failure):
        return Column(
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 40,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 8),
            Text(
              failure.localizedMessage(context),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () =>
                  context.read<ComparisonCubit>().loadDetails(entry),
              child: Text(t.retryButton),
            ),
          ],
        );
      case LoadSuccess(value: final pokemon):
        final locale = Localizations.localeOf(context).languageCode;
        final unitSystem = context.select<PreferencesCubit, UnitSystem>(
          (cubit) => cubit.state.unitSystem,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: SpriteBoxImage(sprite: pokemon.sprite, size: 96)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final type in [pokemon.type1, pokemon.type2])
                  if (type != null) TypeChip(type: type),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${t.weight}: ${MeasurementFormatter.formatWeight(pokemon.weightInKg, unitSystem, locale: locale)}',
            ),
            const SizedBox(height: 4),
            Text(
              '${t.height}: ${MeasurementFormatter.formatHeight(pokemon.heightInMeters, unitSystem, locale: locale)}',
            ),
          ],
        );
    }
  }
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          Icons.add_circle_outline_rounded,
          size: 48,
          color: Theme.of(context).colorScheme.outline,
        ),
        const SizedBox(height: 8),
        Text(
          context.t().compareAddSecond,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => context.push(AppRoutes.pokedex),
          child: Text(context.t().browsePokedex),
        ),
      ],
    );
  }
}
