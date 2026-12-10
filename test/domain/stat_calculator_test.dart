import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/src/3_domain/helpers/stat_calculator.dart';

void main() {
  group('StatCalculator', () {
    test('HP uses its own min/max formula', () {
      expect(StatCalculator.calculateMinStat(StatKind.hp, 45), 200);
      expect(StatCalculator.calculateMaxStat(StatKind.hp, 45), 294);
    });

    test('HP base value of 1 is the Shedinja special case', () {
      expect(StatCalculator.calculateMinStat(StatKind.hp, 1), 1);
      expect(StatCalculator.calculateMaxStat(StatKind.hp, 1), 1);
    });

    test('non-HP stats share the standard formula', () {
      const base = 49;

      for (final kind in [
        StatKind.attack,
        StatKind.defense,
        StatKind.specialAttack,
        StatKind.specialDefense,
        StatKind.speed,
      ]) {
        expect(StatCalculator.calculateMinStat(kind, base), 92);
        expect(StatCalculator.calculateMaxStat(kind, base), 216);
      }
    });
  });
}
