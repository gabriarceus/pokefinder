import 'package:material_ui/material_ui.dart';

/// Number of Pokémon cards shown in one row for a grid [width].
int _crossAxisCount(double width) {
  if (width < 340) return 1;
  if (width < 600) return 2;
  if (width < 900) return 3;
  if (width < 1200) return 4;
  return 5;
}

/// Grid layout shared by every Pokémon card grid, so breakpoints and card
/// proportions stay consistent between screens.
SliverGridDelegate pokemonGridDelegate(double width) {
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: _crossAxisCount(width),
    childAspectRatio: 0.85,
    crossAxisSpacing: 12,
    mainAxisSpacing: 12,
  );
}
