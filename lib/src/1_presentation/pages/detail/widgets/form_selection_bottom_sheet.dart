import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/l10n/translation_helper.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pokefinder/src/3_domain/helpers/pokeapi_url_helper.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/type_color_scheme.dart';
import 'package:pokefinder/src/2_application/bloc/detail_bloc/detail_bloc.dart';
import 'package:pokefinder/src/1_presentation/extensions/language_ext.dart';
import 'package:pokefinder/src/1_presentation/extensions/pokemon_failure_ext.dart';
import 'package:pokefinder/src/1_presentation/theme/readable_color.dart';

/// Bottom sheet that lets the user toggle shiny sprites and pick an
/// alternate Pokémon form.
///
/// Reads the loaded Pokémon from [PokemonDetailBloc], so the selected form and
/// the accent color follow in-sheet switches. Uses internal state for the shiny
/// toggle so the switch reflects user interaction immediately, then syncs back
/// to the parent via [onShinyChanged].
class FormSelectionBottomSheet extends StatefulWidget {
  const FormSelectionBottomSheet({
    super.key,
    required this.showShiny,
    required this.onShinyChanged,
  });

  final bool showShiny;
  final ValueChanged<bool> onShinyChanged;

  @override
  State<FormSelectionBottomSheet> createState() =>
      _FormSelectionBottomSheetState();
}

class _FormSelectionBottomSheetState extends State<FormSelectionBottomSheet> {
  late bool _localShowShiny;

  @override
  void initState() {
    super.initState();
    _localShowShiny = widget.showShiny;
  }

  void _onShinyToggled(bool value) {
    setState(() => _localShowShiny = value);
    widget.onShinyChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PokemonDetailBloc, PokemonDetailState>(
      builder: (context, state) {
        // The sheet opens from a success state; any other state has no forms.
        if (state is! PokemonDetailSuccess) return const SizedBox.shrink();

        final pokemon = state.pokemon;
        final typeColor = TypeColorScheme.getColorFromType(pokemon.type1);
        final accentColor = typeColor.readableOn(Theme.of(context).brightness);
        final formFailure = state.formFailure;
        final failedForm = state.failedForm;

        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).dividerColor.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    context.t().formSelectorTitle,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).textTheme.titleLarge?.color,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile.adaptive(
                    secondary: Icon(
                      _localShowShiny
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: Theme.of(context).colorScheme.primary,
                      size: 28,
                    ),
                    title: Text(
                      context.t().formSelectorShiny,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    value: _localShowShiny,
                    onChanged: _onShinyToggled,
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  Text(
                    context.t().formSelectorForms,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).textTheme.titleMedium?.color,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (formFailure != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Theme.of(
                              context,
                            ).colorScheme.error.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.error_outline_rounded,
                                  color: Theme.of(context).colorScheme.error,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    formFailure.localizedMessage(context),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.error,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (failedForm != null)
                                  TextButton.icon(
                                    onPressed: () {
                                      context.read<PokemonDetailBloc>().add(
                                        SelectPokemonFormEvent(failedForm),
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.refresh_rounded,
                                      size: 16,
                                    ),
                                    label: Text(context.t().retryButton),
                                  ),
                                TextButton.icon(
                                  onPressed: () {
                                    // Keep the form that is already loaded:
                                    // re-requesting the default form would fail
                                    // again while offline.
                                    context.read<PokemonDetailBloc>().add(
                                      const ClearPokemonFormFailureEvent(),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                  ),
                                  label: Text(context.t().cancel),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (state.isLoadingForm)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24.0),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: pokemon.forms.length,
                      itemBuilder: (context, index) {
                        final form = pokemon.forms[index];
                        final isSelected = form.name == pokemon.name;
                        final displayFormName = context.translatePokemonName(
                          name: form.name,
                          id: PokeApiUrlHelper.extractId(form.url),
                          speciesName: pokemon.speciesName,
                        );

                        void selectForm() {
                          context.read<PokemonDetailBloc>().add(
                            SelectPokemonFormEvent(form),
                          );
                        }

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Semantics(
                            button: true,
                            selected: isSelected,
                            excludeSemantics: true,
                            label: displayFormName,
                            // The ink well below is excluded, so the node
                            // needs its own action.
                            onTap: selectForm,
                            child: InkWell(
                              onTap: selectForm,
                              borderRadius: BorderRadius.circular(12),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? typeColor.withValues(alpha: 0.1)
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: isSelected
                                          ? accentColor
                                          : Colors.transparent,
                                      width: 1.5,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          displayFormName,
                                          style: TextStyle(
                                            fontWeight: isSelected
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                            color: isSelected
                                                ? accentColor
                                                : null,
                                          ),
                                        ),
                                      ),
                                      if (isSelected)
                                        Icon(
                                          Icons.check_circle,
                                          color: accentColor,
                                          size: 20,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
