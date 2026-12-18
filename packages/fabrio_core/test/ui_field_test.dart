// Copyright (c) 2021 - 2026 Buijs Software
//
// Licensed under the Apache License, Version 2.0 (the "License"); you may not use this file except in compliance with
// the License. You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on
// an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the
// specific language governing permissions and limitations under the License.

import 'dart:collection';
import 'dart:typed_data';

import 'package:fabrio_core/fabrio_core.dart';
import 'package:test/test.dart';

void main() {
  group('UiFieldValidation.check', () {
    test('required counts null and an empty string as missing', () {
      const rules = UiFieldValidation(required: true);
      expect(rules.check(null), const UiFieldError.required());
      expect(rules.check(''), const UiFieldError.required());
      expect(rules.check('x'), isNull);
      expect(rules.check(true), isNull);
    });

    test('a required list only has to be there; minItems decides about an empty one', () {
      expect(const UiFieldValidation(required: true).check(const <int>[]), isNull);
      expect(const UiFieldValidation(required: true, minItems: 1).check(const <int>[]), const UiFieldError.minItems(1));
    });

    test('the length of a string counts code points', () {
      const rules = UiFieldValidation(maxLength: 2);
      expect(rules.check('🎲🎲'), isNull);
      expect(rules.check('🎲🎲🎲'), const UiFieldError.maxLength(2));
      expect(const UiFieldValidation(minLength: 2).check('a'), const UiFieldError.minLength(2));
    });

    test('the number of items', () {
      const rules = UiFieldValidation(minItems: 2, maxItems: 3);
      expect(rules.check([1]), const UiFieldError.minItems(2));
      expect(rules.check([1, 2, 3, 4]), const UiFieldError.maxItems(3));
      expect(rules.check([1, 2]), isNull);
    });

    test('uniqueItems: two equal items fail with the code uniqueItems, by value (D3.8)', () {
      const rules = UiFieldValidation(uniqueItems: true);
      const duplicate = UiFieldError.code('uniqueItems');
      // Equal, though not identical: each pair is a duplicate, wherever its items are in the list.
      final equal = <String, List<Object?>>{
        'numbers': [1, 1],
        'numbers by their value: 1 and 1.0': [1, 1.0],
        'nulls': [null, null],
        'strings built apart': ['ab', 'a${'b'}'],
        'decimals, canonical': [Decimal.parse('1.50'), Decimal.parse('1.5')],
        'lists': [
          [1, 2],
          [1, 2],
        ],
        'bytes': [
          Uint8List.fromList([1, 2]),
          Uint8List.fromList([1, 2]),
        ],
        'a list of bytes and of ints': [
          Uint8List.fromList([1, 2]),
          [1, 2],
        ],
        'objects in any order': [
          {'a': 1, 'b': 2},
          {'b': 2, 'a': 1},
        ],
        'nested': [
          {
            'a': [
              {'b': 1},
              [2, 3],
            ],
          },
          {
            'a': [
              {'b': 1.0},
              [2, 3],
            ],
          },
        ],
        'values with an == of their own': [_Point(1, 2), _Point(1, 2)],
        'values whose hashes collide': [_Colliding(1), _Colliding(1)],
      };
      for (final MapEntry(key: what, value: pair) in equal.entries) {
        expect(rules.check(pair), duplicate, reason: what);
        expect(rules.check(['first', pair[0], 'between', pair[1], 'last']), duplicate, reason: '$what, apart');
      }

      // Not equal: no pair is a duplicate.
      final different = <String, List<Object?>>{
        'numbers': [1, 2],
        'a number and its text': [1, '1'],
        'a boolean and a number': [true, 1],
        'null and zero': [null, 0],
        'null and an empty list': [null, <Object?>[]],
        'an empty list and an empty object': [<Object?>[], <String, Object?>{}],
        'lists in another order': [
          [1, 2],
          [2, 1],
        ],
        'a list and a longer one': [
          [1],
          [1, 1],
        ],
        'objects with another value': [
          {'a': 1},
          {'a': 2},
        ],
        'objects with another key': [
          {'a': 1},
          {'b': 1},
        ],
        'an object and a larger one': [
          {'a': 1},
          {'a': 1, 'b': 2},
        ],
        'nested, deep down': [
          {
            'a': [
              {'b': 1},
            ],
          },
          {
            'a': [
              {'b': 2},
            ],
          },
        ],
        'decimals': [Decimal.parse('1.5'), Decimal.parse('1.05')],
        'values with an == of their own': [_Point(1, 2), _Point(2, 1)],
        // The same hash: only their equality tells them apart.
        'values whose hashes collide': [_Colliding(1), _Colliding(2), _Colliding(3)],
      };
      for (final MapEntry(key: what, value: items) in different.entries) {
        expect(rules.check(items), isNull, reason: what);
      }

      expect(rules.check(const <Object?>[]), isNull);
      expect(rules.check(const [1]), isNull);
      final many = [for (var i = 0; i < 10000; i++) i];
      expect(rules.check(many), isNull);
      expect(rules.check([...many, 9999]), duplicate);
      expect(rules.check([...many, 9999.0]), duplicate);
      expect(const UiFieldValidation().check([1, 1]), isNull);
      // The count of the items comes first.
      expect(const UiFieldValidation(uniqueItems: true, maxItems: 1).check([1, 1]), const UiFieldError.maxItems(1));
    });

    test('uniqueItems uses ordinary map keys regardless of a custom comparator', () {
      const rules = UiFieldValidation(uniqueItems: true);
      final a = <String, Object?>{
        'a': [1, null],
      };
      final b = SplayTreeMap<String, Object?>(
        (x, y) => x.toLowerCase().compareTo(y.toLowerCase()),
      )..['A'] = [1.0, null];

      expect(rules.check([a, b]), isNull);
      expect(rules.check([b, a]), isNull);

      b
        ..clear()
        ..['a'] = [1.0, null];
      expect(rules.check([a, b]), const UiFieldError.code('uniqueItems'));
      expect(rules.check([b, a]), const UiFieldError.code('uniqueItems'));
    });

    test('bounds of a number, inclusive and exclusive', () {
      expect(const UiFieldValidation(minimum: 1).check(1), isNull);
      expect(const UiFieldValidation(minimum: 1).check(0), const UiFieldError.minimum(1));
      expect(
        const UiFieldValidation(minimum: 1, exclusiveMinimum: true).check(1),
        const UiFieldError.minimum(1, exclusive: true),
      );
      expect(const UiFieldValidation(maximum: 10).check(10), isNull);
      expect(const UiFieldValidation(maximum: 10).check(11), const UiFieldError.maximum(10));
      expect(
        const UiFieldValidation(maximum: 10, exclusiveMaximum: true).check(10),
        const UiFieldError.maximum(10, exclusive: true),
      );
      expect(const UiFieldValidation(minimum: 0).check(double.nan), const UiFieldError.code('number'));
      expect(const UiFieldValidation().check(double.infinity), isNull);
    });

    test('a Decimal, a String at runtime, has the bounds of a number, compared exactly', () {
      const positive = UiFieldValidation(minimum: 0, exclusiveMinimum: true);
      expect(positive.check(Decimal.parse('-5')), const UiFieldError.minimum(0, exclusive: true));
      expect(positive.check(Decimal.parse('0')), const UiFieldError.minimum(0, exclusive: true));
      expect(positive.check(Decimal.parse('0.0000000000000000001')), isNull);
      const upTo = UiFieldValidation(maximum: 0.1);
      expect(upTo.check(Decimal.parse('0.1')), isNull);
      expect(upTo.check(Decimal.parse('0.10000000000000000001')), const UiFieldError.maximum(0.1));
      expect(
        const UiFieldValidation(maximum: 1, exclusiveMaximum: true).check(Decimal.parse('1.0')),
        const UiFieldError.maximum(1, exclusive: true),
      );
    });

    test('the text of a form field has the rules of a number when there are any; other text fails as number', () {
      expect(const UiFieldValidation(minimum: 1).check('0'), const UiFieldError.minimum(1));
      expect(const UiFieldValidation(minimum: 1).check(' 2 '), isNull);
      expect(const UiFieldValidation(maximum: 10).check('1e2'), const UiFieldError.maximum(10));
      expect(const UiFieldValidation(minimum: 1).check('abc'), const UiFieldError.code('number'));
      expect(const UiFieldValidation(precision: 4, scale: 2).check('1,5'), const UiFieldError.code('number'));
      // Without a rule of a number, text is just text.
      expect(const UiFieldValidation(precision: 4).check('abc'), isNull);
      expect(const UiFieldValidation(maxLength: 5).check('abc'), isNull);
      // The rules of a string come first.
      expect(const UiFieldValidation(maxLength: 2, minimum: 1).check('abc'), const UiFieldError.maxLength(2));
    });

    test('decimal(p,s): more digits fail with the code precision (K2.2)', () {
      const money = UiFieldValidation(precision: 5, scale: 2);
      expect(money.check(Decimal.parse('999.99')), isNull);
      expect(money.check(Decimal.parse('-999.99')), isNull);
      expect(money.check(Decimal.parse('1000')), const UiFieldError.code('precision'));
      expect(money.check(Decimal.parse('1.005')), const UiFieldError.code('precision'));
      expect(money.check('12.345'), const UiFieldError.code('precision'));
      expect(money.check(12.5), isNull);
      expect(money.check(12.345), const UiFieldError.code('precision'));
      // The bounds come first.
      expect(
        const UiFieldValidation(minimum: 0, precision: 5, scale: 2).check('-1.005'),
        const UiFieldError.minimum(0),
      );
    });

    test('a pattern matches anywhere, unless the contract anchors it', () {
      expect(const UiFieldValidation(pattern: '[A-Z]{3}').check('xABCx'), isNull);
      const anchored = UiFieldValidation(pattern: r'^[A-Z]{3}$');
      expect(anchored.check('ABC'), isNull);
      expect(anchored.check('ABCD'), const UiFieldError.pattern(r'^[A-Z]{3}$'));
    });

    test('rules are equal when each rule is', () {
      expect(const UiFieldValidation(minLength: 1, format: UiFieldFormat.uri), UiFieldValidation.none.copy(1));
      expect(UiFieldValidation.none.hashCode, const UiFieldValidation().hashCode);
      expect(UiFieldValidation.none, isNot(const UiFieldValidation(required: true)));
      expect(const UiFieldValidation(precision: 5, scale: 2), isNot(const UiFieldValidation(precision: 5, scale: 1)));
    });
  });

  test('UiFieldFormat.matches, per format', () {
    expect(UiFieldFormat.date.matches('2026-10-11'), isTrue);
    expect(UiFieldFormat.date.matches('11-10-2026'), isFalse);
    expect(UiFieldFormat.dateTime.matches('2026-10-11T10:00:00Z'), isTrue);
    expect(UiFieldFormat.dateTime.matches('later'), isFalse);
    expect(UiFieldFormat.uri.matches('https://example.org'), isTrue);
    expect(UiFieldFormat.uri.matches('example'), isFalse);
    expect(UiFieldFormat.uri.matches('http://[::1'), isFalse);
    expect(UiFieldFormat.password.matches(''), isTrue);
  });

  test('a field error is equal to one with the same code and limit, and says which', () {
    const errors = [
      UiFieldError.required(),
      UiFieldError.minLength(1),
      UiFieldError.maxLength(2),
      UiFieldError.minItems(3),
      UiFieldError.maxItems(4),
      UiFieldError.minimum(5),
      UiFieldError.maximum(6, exclusive: true),
      UiFieldError.pattern('a+'),
      UiFieldError.format(UiFieldFormat.uri),
      UiFieldError.code('uniqueItems'),
    ];
    expect(errors.map((e) => '$e'), [
      'UiFieldError.required()',
      'UiFieldError.minLength(1)',
      'UiFieldError.maxLength(2)',
      'UiFieldError.minItems(3)',
      'UiFieldError.maxItems(4)',
      'UiFieldError.minimum(5, exclusive: false)',
      'UiFieldError.maximum(6, exclusive: true)',
      'UiFieldError.pattern(a+)',
      'UiFieldError.format(uri)',
      'UiFieldError.code(uniqueItems)',
    ]);
    for (final (index, error) in errors.indexed) {
      for (final (other, compared) in errors.indexed) {
        expect(error == compared, index == other, reason: '$error == $compared');
      }
    }
    expect(errors.map((e) => e.hashCode).toSet(), hasLength(errors.length));
    expect(const UiFieldError.minimum(5).hashCode, const UiFieldError.minimum(5).hashCode);
  });
}

/// A value with an equality of its own, as a generated model has.
final class _Point {
  final int x;
  final int y;

  _Point(
    this.x,
    this.y,
  );

  @override
  bool operator ==(Object other) => other is _Point && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '_Point($x, $y)';
}

/// Values whose hashes are all the same, so that only their equality tells them apart.
final class _Colliding {
  final int id;

  _Colliding(this.id);

  @override
  bool operator ==(Object other) => other is _Colliding && other.id == id;

  @override
  int get hashCode => 0;

  @override
  String toString() => '_Colliding($id)';
}

extension on UiFieldValidation {
  /// The rules of the test for equality, built at run time instead of as a constant.
  UiFieldValidation copy(int minLength) => UiFieldValidation(minLength: minLength, format: UiFieldFormat.uri);
}
