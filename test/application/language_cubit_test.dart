import 'package:en_logger/en_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pokefinder/src/2_application/bloc/language_cubit/language_cubit.dart';
import 'package:pokefinder/src/3_domain/entities/language.dart';

import '../helpers/in_memory_hydrated_storage.dart';

class _MockEnLogger extends Mock implements EnLogger {}

void main() {
  setUp(() {
    HydratedBloc.storage = InMemoryHydratedStorage();
  });

  LanguageCubit buildCubit() => LanguageCubit(_MockEnLogger());

  group('locale resolution', () {
    test('follows the system language by default', () {
      expect(buildCubit().state.locale, isNull);
    });

    test('resolves a manually selected language to its locale', () {
      final cubit = buildCubit()..setLanguage(Language.italian.id);

      expect(cubit.state.locale, const Locale('it', 'IT'));
    });

    test('falls back to the system language for an unknown id', () {
      final cubit = buildCubit()..setLanguage(9999);

      expect(cubit.state.locale, isNull);
    });

    test('selecting the system option goes back to the device language', () {
      final cubit = buildCubit()
        ..setLanguage(Language.italian.id)
        ..setLanguage(Language.system.id);

      expect(cubit.state.languageId, Language.system.id);
      expect(cubit.state.locale, isNull);
    });
  });

  group('persistence', () {
    test('a selected language survives a cubit restart', () async {
      final cubit = buildCubit()..setLanguage(Language.italian.id);
      await cubit.close();

      expect(buildCubit().state.languageId, Language.italian.id);
    });

    test('the system-language choice survives a cubit restart', () async {
      final cubit = buildCubit()
        ..setLanguage(Language.italian.id)
        ..setLanguage(Language.system.id);
      await cubit.close();

      final restored = buildCubit();
      expect(restored.state.languageId, Language.system.id);
      expect(restored.state.locale, isNull);
    });

    test('a stored payload missing the key falls back to the default', () {
      final restored = buildCubit().fromJson(const {});

      expect(restored.languageId, Language.system.id);
    });

    test('a wrong-typed language id falls back to the default', () {
      final restored = buildCubit().fromJson({'language': 'italian'});

      expect(restored.languageId, Language.system.id);
    });
  });
}
