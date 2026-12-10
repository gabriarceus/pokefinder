import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/src/3_domain/entities/result.dart';

void main() {
  group('Result', () {
    test('Ok exposes value, equality, hashCode and toString', () {
      const a = Ok<int, String>(42);
      const b = Ok<int, String>(42);
      const c = Ok<int, String>(7);

      expect(a.isOk, isTrue);
      expect(a.isErr, isFalse);
      expect(a.value, 42);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
      expect(a.toString(), 'Ok(42)');
    });

    test('Err exposes failure, equality, hashCode and toString', () {
      const a = Err<int, String>('boom');
      const b = Err<int, String>('boom');
      const c = Err<int, String>('other');

      expect(a.isErr, isTrue);
      expect(a.isOk, isFalse);
      expect(a.failure, 'boom');
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
      expect(a.toString(), 'Err(boom)');
    });
  });
}
