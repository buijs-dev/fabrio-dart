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
import 'dart:math';
import 'dart:typed_data';

import 'package:fabrio_core/src/equality.dart';
import 'package:test/test.dart';

void main() {
  group('DeepEquality', () {
    test('identical values and collections are equal', () {
      for (final value in <Object?>[
        null,
        Object(),
        <Object?>[1],
        <String, Object?>{'a': 1},
      ]) {
        expect(DeepEquality.equals(value, value), isTrue);
      }
    });

    test('empty collections and null values compare and hash by value', () {
      final equal = <(Object?, Object?)>[
        (<Object?>[], <Object?>[]),
        (<String, Object?>{}, <String, Object?>{}),
        ([null], [null]),
        ({'a': null}, {'a': null}),
        ([<Object?>[]], [<Object?>[]]),
        ([<String, Object?>{}], [<String, Object?>{}]),
        ({'a': <Object?>[]}, {'a': <Object?>[]}),
        ({'a': <String, Object?>{}}, {'a': <String, Object?>{}}),
      ];
      for (final (a, b) in equal) {
        expect(DeepEquality.equals(a, b), isTrue);
        expect(DeepEquality.equals(b, a), isTrue);
        expect(DeepEquality.hash(a), DeepEquality.hash(b));
      }
      expect(DeepEquality.equals(null, <Object?>[]), isFalse);
      expect(DeepEquality.equals(<Object?>[], null), isFalse);
      expect(DeepEquality.equals(null, <String, Object?>{}), isFalse);
      expect(DeepEquality.equals(<String, Object?>{}, null), isFalse);
      expect(DeepEquality.equals(<Object?>[], <String, Object?>{}), isFalse);
      expect(DeepEquality.equals(<String, Object?>{}, <Object?>[]), isFalse);
      expect(DeepEquality.equals([<Object?>[]], [<String, Object?>{}]), isFalse);
      expect(DeepEquality.equals({'a': <Object?>[]}, {'a': <String, Object?>{}}), isFalse);
      expect(DeepEquality.hash(null), null.hashCode);
    });

    test('a const Object map value is distinct from null', () {
      final withNull = {'k': null};
      final a = {'k': const Object()};
      final b = {'k': const Object()};

      expect(DeepEquality.equals(withNull, a), isFalse);
      expect(DeepEquality.equals(a, withNull), isFalse);
      expect(DeepEquality.equals(a, b), isTrue);
      expect(DeepEquality.hash(a), DeepEquality.hash(b));
    });

    test('scalar values use their own equality and hash', () {
      expect(DeepEquality.equals(_Point(1, 2), _Point(1, 2)), isTrue);
      expect(DeepEquality.equals(_Point(1, 2), _Point(2, 1)), isFalse);
      expect(DeepEquality.equals(1, '1'), isFalse);
      expect(DeepEquality.equals(true, 1), isFalse);
      final point = _Point(1, 2);
      expect(DeepEquality.hash(point), point.hashCode);
    });

    test('sets are equal by their items, in any order', () {
      final equal = <(Object?, Object?)>[
        (<Object?>{}, <Object?>{}),
        ({1, 2}, {2, 1}),
        (<int>{1, 2}, <num>{2.0, 1}),
        (HashSet<int>.of([1, 2, 3]), SplayTreeSet<int>.of([3, 2, 1])),
        (
          <Object?>{
            [1],
            {'a': 1},
          },
          <Object?>{
            {'a': 1.0},
            [1.0],
          },
        ),
        ({double.nan}, {_nanWithPayload()}),
        // Items that are equal to each other, which a set of lists can hold: each pairs with one item of the other.
        (
          <Object?>{
            [1],
            [1],
          },
          <Object?>{
            [1.0],
            [1],
          },
        ),
      ];
      for (final (a, b) in equal) {
        expect(DeepEquality.equals(a, b), isTrue, reason: '$a and $b');
        expect(DeepEquality.equals(b, a), isTrue, reason: '$b and $a');
        expect(DeepEquality.hash(a), DeepEquality.hash(b), reason: '$a and $b');
      }

      final different = <(Object?, Object?)>[
        ({1, 2}, {1, 3}),
        ({1}, {1, 2}),
        (
          <Object?>{
            [1],
            [1],
          },
          <Object?>{
            [1],
            [2],
          },
        ),
        ({1}, [1]),
        ({1}, {1: null}),
        (<Object?>{}, <Object?>[]),
      ];
      for (final (a, b) in different) {
        expect(DeepEquality.equals(a, b), isFalse, reason: '$a and $b');
        expect(DeepEquality.equals(b, a), isFalse, reason: '$b and $a');
      }
    });

    test('a set with a comparison of its own is compared by its items, under this equality', () {
      final twice = LinkedHashSet<Object?>.identity()
        ..add(_Point(1, 2))
        ..add(_Point(1, 2));
      final twiceToo = LinkedHashSet<Object?>.identity()
        ..add(_Point(1, 2))
        ..add(_Point(1, 2));
      expect(DeepEquality.equals(twice, twiceToo), isTrue);
      expect(DeepEquality.hash(twice), DeepEquality.hash(twiceToo));
      expect(DeepEquality.equals(twice, {_Point(1, 2), _Point(3, 4)}), isFalse);

      final caseless = SplayTreeSet<String>((a, b) => a.toLowerCase().compareTo(b.toLowerCase()))..add('A');
      expect(DeepEquality.equals(caseless, {'a'}), isFalse);
      expect(DeepEquality.equals({'a'}, caseless), isFalse);
    });

    test('other iterables that are no list or set use their own equality and hash', () {
      final queue = Queue<int>.of([1, 2]);
      expect(DeepEquality.equals(queue, queue), isTrue);
      expect(DeepEquality.equals(queue, Queue<int>.of([1, 2])), isFalse);
      expect(DeepEquality.equals(queue, [1, 2]), isFalse);
      expect(DeepEquality.equals([1, 2], queue), isFalse);
      expect(DeepEquality.hash(queue), queue.hashCode);
    });

    test('a DateTime equals a DateTime of the same moment, in UTC or not', () {
      final utc = DateTime.utc(2026, 12, 19, 12);
      final local = utc.toLocal();
      expect(utc == local, isFalse);

      final equal = <(Object?, Object?)>[
        (utc, local),
        ([utc], [local]),
        ({'a': utc}, {'a': local}),
        (<Object?, Object?>{utc: 1}, <Object?, Object?>{local: 1}),
        (<Object?, Object?>{utc: 1, 'a': 2}, <Object?, Object?>{'a': 2, local: 1}),
        ({utc}, {local}),
      ];
      for (final (a, b) in equal) {
        expect(DeepEquality.equals(a, b), isTrue, reason: '$a and $b');
        expect(DeepEquality.equals(b, a), isTrue, reason: '$b and $a');
        expect(DeepEquality.hash(a), DeepEquality.hash(b), reason: '$a and $b');
      }

      final different = <(Object?, Object?)>[
        (utc, DateTime.utc(2026, 12, 19, 13)),
        (utc, utc.microsecondsSinceEpoch),
        (utc, utc.toIso8601String()),
      ];
      for (final (a, b) in different) {
        expect(DeepEquality.equals(a, b), isFalse, reason: '$a and $b');
        expect(DeepEquality.equals(b, a), isFalse, reason: '$b and $a');
      }
    });

    test('a record uses its own equality, as any other value: a list in it is compared by identity', () {
      final list = [1];
      expect(DeepEquality.equals((list,), (list,)), isTrue);
      expect(DeepEquality.equals(([1],), ([1],)), isFalse);
      expect(DeepEquality.hash((1, 'a')), (1, 'a').hashCode);
    });

    test('special numbers compare and hash consistently', () {
      final equal = <(Object?, Object?)>[
        (0, 0.0),
        (0, -0.0),
        (0.0, -0.0),
        (double.infinity, double.infinity),
        (double.negativeInfinity, double.negativeInfinity),
      ];
      for (final (a, b) in equal) {
        expect(DeepEquality.equals(a, b), isTrue, reason: '$a and $b');
        expect(DeepEquality.equals(b, a), isTrue, reason: '$b and $a');
        expect(DeepEquality.hash(a), DeepEquality.hash(b), reason: '$a and $b');
      }
      expect(DeepEquality.equals(double.infinity, double.negativeInfinity), isFalse);
      expect(DeepEquality.equals(double.infinity, 0.0), isFalse);
    });

    test('different list and map implementations and type arguments compare by value', () {
      final equal = <(Object?, Object?)>[
        (<int>[1, 2], <num>[1, 2.0]),
        (const <int>[1, 2], List<Object?>.unmodifiable(<Object?>[1, 2])),
        (Float64List.fromList([1.0, 2.0]), [1, 2]),
        (<String, int>{'a': 1}, <Object?, Object?>{'a': 1.0}),
        (const <String, int>{'a': 1}, Map<Object?, Object?>.unmodifiable(<Object?, Object?>{'a': 1})),
      ];
      for (final (a, b) in equal) {
        expect(DeepEquality.equals(a, b), isTrue, reason: '$a and $b');
        expect(DeepEquality.equals(b, a), isTrue, reason: '$b and $a');
        expect(DeepEquality.hash(a), DeepEquality.hash(b), reason: '$a and $b');
      }
    });

    test('list element positions, multiplicities, and deep mismatches are detected', () {
      expect(DeepEquality.equals([null, 1], [1, null]), isFalse);
      expect(DeepEquality.equals([1, 1, 2], [1, 2, 2]), isFalse);
      expect(
        DeepEquality.equals(
          {
            'a': [
              {
                'b': [1, 2],
              },
            ],
          },
          {
            'a': [
              {
                'b': [1, 3],
              },
            ],
          },
        ),
        isFalse,
      );
      expect(
        DeepEquality.equals(
          {
            'a': [
              {
                'b': [1, 2],
              },
            ],
          },
          {
            'a': [
              {
                'b': [1, 2, 3],
              },
            ],
          },
        ),
        isFalse,
      );
    });

    test('lists and maps are equal by their elements, maps in any order', () {
      expect(
        DeepEquality.equals(
          [
            1,
            [2],
          ],
          [
            1,
            [2],
          ],
        ),
        isTrue,
      );
      expect(DeepEquality.equals([1, 2], [2, 1]), isFalse);
      expect(DeepEquality.equals([1], [1, 2]), isFalse);
      expect(
        DeepEquality.equals(
          {
            'a': 1,
            'b': [2],
          },
          {
            'b': [2],
            'a': 1,
          },
        ),
        isTrue,
      );
      expect(DeepEquality.equals({'a': 1}, {'b': 1}), isFalse);
      expect(DeepEquality.equals({'a': 1}, {'a': 2}), isFalse);
      expect(DeepEquality.equals({'a': 1}, {'a': 1, 'b': 2}), isFalse);
      expect(DeepEquality.equals('a', 'a'), isTrue);
      expect(DeepEquality.equals([1], {'a': 1}), isFalse);
    });

    test('equal collections have equal hashes', () {
      expect(
        DeepEquality.hash([
          1,
          [2],
        ]),
        DeepEquality.hash([
          1,
          [2],
        ]),
      );
      expect(DeepEquality.hash({'a': 1, 'b': 2}), DeepEquality.hash({'b': 2, 'a': 1}));
      expect(DeepEquality.hash('a'), 'a'.hashCode);
    });

    test('equal values have equal hashes, at every depth, which a hash set of the values needs', () {
      final equal = <(Object?, Object?)>[
        (1, 1.0),
        (null, null),
        ([1, 2], [1.0, 2]),
        (Uint8List.fromList([1, 2]), [1, 2]),
        ({'a': 1, 'b': 2}, {'b': 2, 'a': 1}),
        (
          {
            'a': [
              {'b': 1, 'c': 2},
            ],
          },
          {
            'a': [
              {'c': 2, 'b': 1.0},
            ],
          },
        ),
        ([_Point(1, 2)], [_Point(1, 2)]),
      ];
      for (final (a, b) in equal) {
        expect(DeepEquality.equals(a, b), isTrue, reason: '$a and $b');
        expect(DeepEquality.equals(b, a), isTrue, reason: '$b and $a');
        expect(DeepEquality.hash(a), DeepEquality.hash(b), reason: '$a and $b');
      }
    });

    test('values that are not equal are told apart, also when their hashes are the same', () {
      expect(DeepEquality.hash([_Colliding(1)]), DeepEquality.hash([_Colliding(2)]));
      expect(DeepEquality.equals([_Colliding(1)], [_Colliding(2)]), isFalse);
      expect(DeepEquality.equals({'a': _Colliding(1)}, {'a': _Colliding(2)}), isFalse);
      // A map of the same length that lacks a key of the other.
      expect(DeepEquality.equals({'a': null}, {'b': null}), isFalse);
    });

    test('NaN equals NaN, whatever its bits, and hashes to one value', () {
      final computed = 0.0 / 0.0;
      final payload = _nanWithPayload();
      final equal = <(Object?, Object?)>[
        (double.nan, double.nan),
        (computed, double.nan),
        (payload, double.nan),
        ([double.nan], [computed]),
        (Float64List.fromList([double.nan]), [payload]),
        ({'a': double.nan}, {'a': payload}),
        (<Object?, Object?>{double.nan: 1}, <Object?, Object?>{computed: 1}),
        (<Object?, Object?>{double.nan: 1, 'a': 2}, <Object?, Object?>{'a': 2, payload: 1}),
      ];
      for (final (a, b) in equal) {
        expect(DeepEquality.equals(a, b), isTrue, reason: '$a and $b');
        expect(DeepEquality.equals(b, a), isTrue, reason: '$b and $a');
        expect(DeepEquality.hash(a), DeepEquality.hash(b), reason: '$a and $b');
      }

      for (final other in <Object?>[null, 0.0, double.infinity, 'NaN', <Object?>[], false]) {
        expect(DeepEquality.equals(double.nan, other), isFalse, reason: '$other');
        expect(DeepEquality.equals(other, double.nan), isFalse, reason: '$other');
      }
      expect(DeepEquality.equals(<Object?, Object?>{double.nan: 1}, <Object?, Object?>{double.nan: 2}), isFalse);
      expect(DeepEquality.equals(<Object?, Object?>{double.nan: 1}, <Object?, Object?>{0.0: 1}), isFalse);
      expect(
        DeepEquality.equals(<Object?, Object?>{double.nan: 1, 'a': 2}, <Object?, Object?>{'a': 2, double.nan: 3}),
        isFalse,
      );
    });

    test(
      'NaNs whose bits differ have one hash, where their own hash codes differ',
      () {
        const nan = double.nan;
        final payload = _nanWithPayload();
        expect(payload.isNaN, isTrue);
        expect(payload.hashCode, isNot(nan.hashCode));
        expect(DeepEquality.hash(payload), DeepEquality.hash(nan));
        expect(DeepEquality.hash([payload]), DeepEquality.hash([nan]));
        expect(DeepEquality.hash({'a': payload}), DeepEquality.hash({'a': nan}));
        expect(DeepEquality.hash({payload: 1}), DeepEquality.hash({nan: 1}));
      },
      testOn: 'vm',
    );

    test('a value that holds NaN equals its copy, as it equals itself', () {
      final list = <Object?>[1, double.nan];
      final map = <String, Object?>{
        'a': [double.nan],
      };
      expect(DeepEquality.equals(list, list), isTrue);
      expect(DeepEquality.equals(list, [...list]), isTrue);
      expect(DeepEquality.equals(map, map), isTrue);
      expect(
        DeepEquality.equals(map, {
          'a': [double.nan],
        }),
        isTrue,
      );

      // A hash set finds it again, rather than growing with every copy.
      final set = HashSet<Object?>(equals: DeepEquality.equals, hashCode: DeepEquality.hash);
      expect(set.add([double.nan]), isTrue);
      expect(set.add([double.nan]), isFalse);
      expect(set.contains([0.0 / 0.0]), isTrue);
    });

    test(
      'an int and a double are equal only when they are exactly the same number',
      () {
        // Not literals: on the web they cannot be written.
        final twoTo53 = int.parse('9007199254740992');
        final next = int.parse('9007199254740993');
        const asDouble = 9007199254740992.0;
        final largest = int.parse('9223372036854775807');
        final smallest = int.parse('-9223372036854775808');
        const twoTo63 = 9223372036854775808.0;

        // The == of the VM rounds the int to a double first, which is not transitive, and their hashes differ.
        expect(next == asDouble, isTrue);
        expect(twoTo53 == next, isFalse);
        expect(next.hashCode, isNot(asDouble.hashCode));
        expect(largest == twoTo63, isTrue);

        final equal = <(Object?, Object?)>[
          (twoTo53, asDouble),
          (smallest, -twoTo63),
          ([twoTo53], [asDouble]),
          (<Object?, Object?>{twoTo53: 1}, <Object?, Object?>{asDouble: 1}),
          (<Object?, Object?>{twoTo53: 1, 'a': 2}, <Object?, Object?>{'a': 2, asDouble: 1}),
        ];
        for (final (a, b) in equal) {
          expect(DeepEquality.equals(a, b), isTrue, reason: '$a and $b');
          expect(DeepEquality.equals(b, a), isTrue, reason: '$b and $a');
          expect(DeepEquality.hash(a), DeepEquality.hash(b), reason: '$a and $b');
        }

        final different = <(Object?, Object?)>[
          (next, asDouble),
          (largest, twoTo63),
          ([next], [asDouble]),
          ({'a': next}, {'a': asDouble}),
          (<Object?, Object?>{next: 1}, <Object?, Object?>{asDouble: 1}),
          (<Object?, Object?>{next: 1, 'a': 2}, <Object?, Object?>{'a': 2, asDouble: 1}),
        ];
        for (final (a, b) in different) {
          expect(DeepEquality.equals(a, b), isFalse, reason: '$a and $b');
          expect(DeepEquality.equals(b, a), isFalse, reason: '$b and $a');
        }
      },
      testOn: 'vm',
    );

    test('works as equals and hashCode for a HashSet', () {
      final set = HashSet<Object?>(equals: DeepEquality.equals, hashCode: DeepEquality.hash);
      expect(
        set.add([
          1,
          {'a': 2, 'b': 3},
        ]),
        isTrue,
      );
      expect(
        set.add([
          1.0,
          {'b': 3, 'a': 2},
        ]),
        isFalse,
      );
      expect(
        set.contains([
          1.0,
          {'b': 3, 'a': 2},
        ]),
        isTrue,
      );
      expect(
        set.contains([
          1,
          {'a': 2, 'b': 4},
        ]),
        isFalse,
      );
      expect(set, hasLength(1));
    });
  });

  group('DeepEquality map keys', () {
    test('null map keys compare and hash by value', () {
      final equal = <(Object?, Object?)>[
        (<Object?, Object?>{null: 1}, <Object?, Object?>{null: 1.0}),
        (<Object?, Object?>{null: null}, <Object?, Object?>{null: null}),
      ];
      for (final (a, b) in equal) {
        expect(DeepEquality.equals(a, b), isTrue);
        expect(DeepEquality.equals(b, a), isTrue);
        expect(DeepEquality.hash(a), DeepEquality.hash(b));
      }

      expect(DeepEquality.equals(<Object?, Object?>{null: 1}, <Object?, Object?>{'a': 1}), isFalse);
      expect(DeepEquality.equals(<Object?, Object?>{null: 1}, <Object?, Object?>{null: 2}), isFalse);
    });

    test('a custom comparator cannot make different keys equal', () {
      final a = <String, Object?>{'a': 1};
      final b = SplayTreeMap<String, Object?>(
        (x, y) => x.toLowerCase().compareTo(y.toLowerCase()),
      )..['A'] = 1;

      expect(DeepEquality.equals(a, b), isFalse);
      expect(DeepEquality.equals(b, a), isFalse);
    });

    test('equal keys and nested values agree regardless of the map comparator', () {
      final a = <String, Object?>{
        'a': [1, null],
      };
      final b = SplayTreeMap<String, Object?>(
        (x, y) => x.toLowerCase().compareTo(y.toLowerCase()),
      )..['a'] = [1.0, null];

      expect(DeepEquality.equals(a, b), isTrue);
      expect(DeepEquality.equals(b, a), isTrue);
      expect(DeepEquality.hash(a), DeepEquality.hash(b));
    });

    test('custom-equality maps with keys equal under == match their multiset of entries', () {
      final a = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = null
        ..[_Point(1, 2)] = [1]
        ..[_Point(1, 2)] = 'x';
      final b = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = 'x'
        ..[_Point(1, 2)] = null
        ..[_Point(1, 2)] = [1.0];

      expect(DeepEquality.equals(a, b), isTrue);
      expect(DeepEquality.equals(b, a), isTrue);
      expect(DeepEquality.hash(a), DeepEquality.hash(b));

      final differentValues = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = null
        ..[_Point(1, 2)] = [1]
        ..[_Point(1, 2)] = 'y';
      expect(DeepEquality.equals(a, differentValues), isFalse);
      expect(DeepEquality.equals(differentValues, a), isFalse);

      final differentKey = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = null
        ..[_Point(1, 2)] = [1]
        ..[_Point(3, 4)] = 'x';
      expect(DeepEquality.equals(a, differentKey), isFalse);
      expect(DeepEquality.equals(differentKey, a), isFalse);
    });

    test('numerically equal map keys of different types match and hash equally', () {
      final equal = <(Object?, Object?)>[
        (<Object?, Object?>{1: 'a'}, <Object?, Object?>{1.0: 'a'}),
        (<Object?, Object?>{0: 'a'}, <Object?, Object?>{-0.0: 'a'}),
      ];
      for (final (a, b) in equal) {
        expect(DeepEquality.equals(a, b), isTrue);
        expect(DeepEquality.equals(b, a), isTrue);
        expect(DeepEquality.hash(a), DeepEquality.hash(b));
      }
    });

    test('list and map keys use ordinary equality rather than deep equality', () {
      expect(
        DeepEquality.equals(
          {
            [1]: 'a',
          },
          {
            [1]: 'a',
          },
        ),
        isFalse,
      );
      expect(
        DeepEquality.equals(
          {
            {'k': 1}: 'a',
          },
          {
            {'k': 1}: 'a',
          },
        ),
        isFalse,
      );

      final listKey = [1];
      final mapKey = {'k': 1};
      expect(
        DeepEquality.equals(
          {
            listKey: [2],
          },
          {
            listKey: [2.0],
          },
        ),
        isTrue,
      );
      expect(
        DeepEquality.hash({
          listKey: [2],
        }),
        DeepEquality.hash({
          listKey: [2.0],
        }),
      );
      expect(
        DeepEquality.equals(
          {
            mapKey: [2],
          },
          {
            mapKey: [2.0],
          },
        ),
        isTrue,
      );
      expect(
        DeepEquality.hash({
          mapKey: [2],
        }),
        DeepEquality.hash({
          mapKey: [2.0],
        }),
      );
    });

    test('hash-colliding map keys are told apart', () {
      expect(DeepEquality.equals({_Colliding(1): 'a'}, {_Colliding(2): 'a'}), isFalse);

      final a = {_Colliding(1): 'a', _Colliding(2): 'b'};
      final b = {_Colliding(2): 'b', _Colliding(1): 'a'};
      expect(DeepEquality.equals(a, b), isTrue);
      expect(DeepEquality.equals(b, a), isTrue);
      expect(DeepEquality.hash(a), DeepEquality.hash(b));
    });

    test('comparing a SplayTreeMap against a map with incompatible key types does not throw', () {
      final sorted = SplayTreeMap<String, Object?>()..['a'] = 1;
      final withIntKey = <Object?, Object?>{1: 1};
      final withNullKey = <Object?, Object?>{null: 1};

      expect(DeepEquality.equals(sorted, withIntKey), isFalse);
      expect(DeepEquality.equals(withIntKey, sorted), isFalse);
      expect(DeepEquality.equals(sorted, withNullKey), isFalse);
      expect(DeepEquality.equals(withNullKey, sorted), isFalse);
    });

    test('custom-equality maps compare multiplicities, multiple nulls, NaN, and ordinary maps', () {
      final twoOnes = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = 1
        ..[_Point(1, 2)] = 1
        ..[_Point(1, 2)] = 2;
      final twoTwos = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = 1
        ..[_Point(1, 2)] = 2
        ..[_Point(1, 2)] = 2;
      expect(DeepEquality.equals(twoOnes, twoTwos), isFalse);
      expect(DeepEquality.equals(twoTwos, twoOnes), isFalse);

      final nullsA = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = null
        ..[_Point(1, 2)] = null;
      final nullsB = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = null
        ..[_Point(1, 2)] = null;
      final nullAndOne = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = null
        ..[_Point(1, 2)] = 1;
      expect(DeepEquality.equals(nullsA, nullsB), isTrue);
      expect(DeepEquality.equals(nullsB, nullsA), isTrue);
      expect(DeepEquality.hash(nullsA), DeepEquality.hash(nullsB));
      expect(DeepEquality.equals(nullsA, nullAndOne), isFalse);
      expect(DeepEquality.equals(nullAndOne, nullsA), isFalse);

      final nanA = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = double.nan
        ..[_Point(1, 2)] = 1;
      final nanB = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = double.nan
        ..[_Point(1, 2)] = 1;
      expect(DeepEquality.equals(nanA, nanB), isTrue);
      expect(DeepEquality.equals(nanB, nanA), isTrue);
      expect(DeepEquality.hash(nanA), DeepEquality.hash(nanB));
      final nanAndTwo = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = double.nan
        ..[_Point(1, 2)] = 2;
      expect(DeepEquality.equals(nanA, nanAndTwo), isFalse);
      expect(DeepEquality.equals(nanAndTwo, nanA), isFalse);

      final ordinary = <Object?, Object?>{_Point(1, 2): 1, _Point(3, 4): 2};
      final identity = HashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = 1
        ..[_Point(1, 2)] = 2;
      expect(DeepEquality.equals(ordinary, identity), isFalse);
      expect(DeepEquality.equals(identity, ordinary), isFalse);
    });
  });

  group('DeepEquality map paths', () {
    void expectEquals(Object? a, Object? b, Matcher matcher) {
      expect(DeepEquality.equals(a, b), matcher, reason: '$a and $b');
      expect(DeepEquality.equals(b, a), matcher, reason: '$b and $a');
      if (matcher == isTrue) {
        expect(DeepEquality.hash(a), DeepEquality.hash(b), reason: '$a and $b');
      }
    }

    test('in the same key order: equal, a value that differs at any position, and another last key', () {
      expectEquals({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'b': 2, 'c': 3}, isTrue);
      expectEquals({'a': 1, 'b': 2, 'c': 3}, {'a': 0, 'b': 2, 'c': 3}, isFalse);
      expectEquals({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'b': 0, 'c': 3}, isFalse);
      expectEquals({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'b': 2, 'c': 0}, isFalse);
      expectEquals({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'b': 2, 'd': 3}, isFalse);
    });

    test('in another key order from the first key', () {
      expectEquals({'a': 1, 'b': 2, 'c': 3}, {'c': 3, 'b': 2, 'a': 1}, isTrue);
      expectEquals({'a': 1, 'b': 2, 'c': 3}, {'c': 3, 'b': 0, 'a': 1}, isFalse);
      expectEquals({'a': 1, 'b': 2, 'c': 3}, {'c': 3, 'b': 2, 'd': 1}, isFalse);
    });

    test('in another key order from the middle', () {
      expectEquals({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'c': 3, 'b': 2}, isTrue);
      expectEquals({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'c': 0, 'b': 2}, isFalse);
      expectEquals({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'c': 3, 'd': 2}, isFalse);
    });

    test('null values in another key order are values, not missing keys', () {
      expectEquals({'a': null, 'b': 1}, {'b': 1, 'a': null}, isTrue);
      expectEquals({'a': null, 'b': 1}, {'b': 1, 'c': null}, isFalse);
      expectEquals({'a': null, 'b': 1}, {'b': null, 'a': 1}, isFalse);
      expectEquals({'a': null, 'b': null}, {'b': null, 'a': null}, isTrue);
    });

    test('nested collections are compared by value on every path', () {
      expectEquals(
        {
          'a': [1],
          'b': {'c': 2},
        },
        {
          'b': {'c': 2.0},
          'a': [1.0],
        },
        isTrue,
      );
      expectEquals(
        {
          'a': [1],
          'b': {'c': 2},
        },
        {
          'b': {'c': 3},
          'a': [1],
        },
        isFalse,
      );
    });

    test('an entry pairs with one entry of the other map, not with two', () {
      final twice = LinkedHashMap<Object?, Object?>.identity()
        ..[_Point(1, 2)] = 1
        ..[_Point(1, 2)] = 1;
      expectEquals(twice, {_Point(3, 4): 1, _Point(1, 2): 1}, isFalse);
      expectEquals(twice, {_Point(1, 2): 1, _Point(3, 4): 1}, isFalse);
    });

    test('a value that differs under an equal key can still pair with a later equal key of an identity map', () {
      Map<Object?, Object?> identityMap(List<Object?> values) {
        final map = LinkedHashMap<Object?, Object?>.identity();
        for (final value in values) {
          map[_Point(1, 2)] = value;
        }

        return map;
      }

      expectEquals(identityMap([1, 2]), identityMap([2, 1]), isTrue);
      expectEquals(identityMap([1, 2, 3]), identityMap([1, 3, 2]), isTrue);
      expectEquals(identityMap([1, 2]), identityMap([2, 3]), isFalse);
      expectEquals(identityMap([1, 1, 2]), identityMap([2, 2, 1]), isFalse);
      expectEquals(
        identityMap([
          [1],
          null,
        ]),
        identityMap([
          null,
          [1.0],
        ]),
        isTrue,
      );
    });
  });

  // Values deeper than the call stack, and collections that contain themselves: what the worklist does.
  group('DeepEquality depth', () {
    /// [bottom] in [depth] lists, or in maps when [maps], or in both by turns when [both].
    Object? nested(int depth, Object? bottom, {bool maps = false, bool both = false}) {
      var value = bottom;
      for (var i = 0; i < depth; i++) {
        value = (both ? i.isEven : maps) ? <String, Object?>{'a': value, 'b': i} : <Object?>[i, value];
      }

      return value;
    }

    void expectEquals(Object? a, Object? b, Matcher matcher) {
      expect(DeepEquality.equals(a, b), matcher);
      expect(DeepEquality.equals(b, a), matcher);
      if (matcher == isTrue) {
        expect(DeepEquality.hash(a), DeepEquality.hash(b));
      }
    }

    test('values nested deeper than the call stack goes compare and hash', () {
      const depth = 100000;
      for (final (maps, both) in [(false, false), (true, false), (false, true)]) {
        final value = nested(depth, 1, maps: maps, both: both);
        expectEquals(value, nested(depth, 1.0, maps: maps, both: both), isTrue);
        expectEquals(value, nested(depth, 2, maps: maps, both: both), isFalse);
        expectEquals(value, nested(depth + 1, 1, maps: maps, both: both), isFalse);
      }
    });

    test('deep maps in another key order and deep sets compare, also on the web, where the call stack is shallow', () {
      const depth = 1000;
      Object? reordered(Object? bottom) {
        var value = bottom;
        for (var i = 0; i < depth; i++) {
          value = <String, Object?>{'b': i, 'a': value};
        }

        return value;
      }

      Object? sets(Object? bottom) {
        var value = bottom;
        for (var i = 0; i < depth; i++) {
          value = <Object?>{i, value};
        }

        return value;
      }

      expectEquals(nested(depth, 1, maps: true), reordered(1.0), isTrue);
      expectEquals(nested(depth, 1, maps: true), reordered(2), isFalse);
      expectEquals(sets(1), sets(1.0), isTrue);
      expectEquals(sets(1), sets(2), isFalse);
    });

    test('a collection that contains itself equals a value that unfolds to the same, however deep one looks', () {
      final a = <Object?>[];
      a.add(a);
      final b = <Object?>[];
      b.add(b);
      final c = <Object?>[];
      c.add([c]);
      final d = <Object?>[];
      final e = <Object?>[d];
      d.add(e);
      expectEquals(a, a, isTrue);
      expectEquals(a, b, isTrue);
      expectEquals(a, c, isTrue);
      expectEquals(a, d, isTrue);

      final one = <Object?>[1];
      one.add(one);
      final two = <Object?>[1];
      two.add(two);
      final other = <Object?>[2];
      other.add(other);
      expectEquals(one, two, isTrue);
      expectEquals(one, other, isFalse);
      expectEquals(one, a, isFalse);
    });

    test('maps and sets that contain themselves end too, in any order', () {
      final m = <String, Object?>{'x': 1};
      m['self'] = m;
      final n = <String, Object?>{};
      n['self'] = n;
      n['x'] = 1;
      final o = <String, Object?>{};
      o['self'] = o;
      o['x'] = 2;
      expectEquals(m, n, isTrue);
      expectEquals(m, o, isFalse);

      final s = <Object?>{1};
      s.add(s);
      final t = <Object?>{};
      t.add(t);
      t.add(1);
      final u = <Object?>{2};
      u.add(u);
      expectEquals(s, t, isTrue);
      expectEquals(s, u, isFalse);

      final mixed = <String, Object?>{};
      mixed['list'] = [
        <Object?>{mixed},
      ];
      final mixedToo = <String, Object?>{};
      mixedToo['list'] = [
        <Object?>{mixedToo},
      ];
      expectEquals(mixed, mixedToo, isTrue);
    });

    test('a hash set finds a value that contains itself', () {
      final a = <Object?>[];
      a.add(a);
      final b = <Object?>[];
      b.add([b]);
      final set = HashSet<Object?>(equals: DeepEquality.equals, hashCode: DeepEquality.hash)..add(a);
      expect(set.contains(b), isTrue);
    });
  });

  // The laws of an equality, checked on random values, and its answers compared with [_reference].
  group('DeepEquality laws', () {
    test('answers as the reference does, in both directions, with equal hashes for equal values', () {
      final random = Random(20261219);
      var equal = 0;
      var different = 0;
      for (var round = 0; round < 30000; round++) {
        final a = _value(random, 3);
        // Two independent values are almost never equal, so two of three pairs are a value and its copy in another
        // shape, half of them with one part replaced.
        final b = switch (round % 3) {
          0 => _value(random, 3),
          1 => _copy(a, random, _Replacement(pending: false)),
          _ => _copy(a, random, _Replacement(pending: true)),
        };
        final expected = _reference(a, b);
        if (DeepEquality.equals(a, b) != expected) {
          fail('equals is ${!expected}, the reference says $expected: $a and $b');
        }

        if (DeepEquality.equals(b, a) != expected) {
          fail('not symmetric: $a and $b');
        }

        if (expected && DeepEquality.hash(a) != DeepEquality.hash(b)) {
          fail('equal with different hashes: $a and $b');
        }

        if (!DeepEquality.equals(a, a)) {
          fail('not equal to itself: $a');
        }

        expected ? equal++ : different++;
      }

      // The generator has to produce both answers, or the test above checks only one.
      expect(equal, greaterThan(5000));
      expect(different, greaterThan(5000));
    });

    test('is transitive, and equal scalars have equal hashes', () {
      final scalars = [for (final make in _scalars) make()];
      for (final a in scalars) {
        for (final b in scalars) {
          if (!DeepEquality.equals(a, b)) {
            continue;
          }

          expect(DeepEquality.hash(a), DeepEquality.hash(b), reason: '$a and $b');
          for (final c in scalars) {
            if (DeepEquality.equals(b, c)) {
              expect(DeepEquality.equals(a, c), isTrue, reason: '$a, $b and $c');
            }
          }
        }
      }
    });
  });

  // How much work DeepEquality does, counted in the calls of `==` and `hashCode` of the values it is given. A count
  // is the same on every machine and in every run, which a time is not: this is the check on how the work grows, and
  // `benchmark/equality_benchmark.dart` is the check on how long it takes.
  group('DeepEquality work', () {
    const length = 32;
    late _Calls keys;
    late _Calls values;

    /// Keys 0 up to [length], in that order or the other way round, each with the value of [valueOf] or its own number.
    Map<Object?, Object?> map({
      bool reversed = false,
      int Function(int key)? valueOf,
    }) => {
      for (var i = 0; i < length; i++)
        _Counted(reversed ? length - 1 - i : i, keys): _Counted(
          (valueOf ?? (key) => key)(reversed ? length - 1 - i : i),
          values,
        ),
    };

    List<Object?> list({int Function(int index)? valueOf}) => [
      for (var i = 0; i < length; i++) _Counted((valueOf ?? (index) => index)(i), values),
    ];

    setUp(() {
      keys = _Calls();
      values = _Calls();
    });

    test('the same object, and another length, take no call at all', () {
      final a = map();
      final shorter = map()..remove(a.keys.first);
      final items = list();
      keys.reset();
      values.reset();

      expect(DeepEquality.equals(a, a), isTrue);
      expect(DeepEquality.equals(a, shorter), isFalse);
      expect(DeepEquality.equals(items, items), isTrue);
      expect(DeepEquality.equals(items, items.sublist(1)), isFalse);
      expect(keys.total, 0);
      expect(values.total, 0);
    });

    test('two scalars take one comparison, equal or not', () {
      expect(DeepEquality.equals(_Counted(1, values), _Counted(1, values)), isTrue);
      expect(DeepEquality.equals(_Counted(1, values), _Counted(2, values)), isFalse);
      expect(values.equals, 2);
      expect(values.hashes, 0);
    });

    test('equal lists compare each item once', () {
      expect(DeepEquality.equals(list(), list()), isTrue);
      expect(values.equals, length);
      expect(values.hashes, 0);
    });

    test('lists stop at the first item that differs', () {
      expect(DeepEquality.equals(list(), list(valueOf: (index) => index + 1)), isFalse);
      expect(values.equals, 1);
    });

    test('equal maps in the same key order compare each key and each value once, and hash nothing', () {
      final a = map();
      final b = map();
      keys.reset();

      expect(DeepEquality.equals(a, b), isTrue);
      expect(keys.equals, length);
      expect(values.equals, length);
      expect(keys.hashes, 0);
      expect(values.hashes, 0);
    });

    test('maps in the same key order stop at the first value that differs, with every key compared once', () {
      final a = map();
      final b = map(valueOf: (key) => key + 1);
      keys.reset();

      expect(DeepEquality.equals(a, b), isFalse);
      expect(values.equals, 1);
      // The first key, and each later key of a against it: no other entry can pair with that of b.
      expect(keys.equals, length);
      expect(keys.hashes, 0);
    });

    test('maps in another key order take a few calls for each entry, not one for each pair of entries', () {
      final a = map();
      final b = map(reversed: true);
      keys.reset();

      expect(DeepEquality.equals(a, b), isTrue);
      expect(values.equals, length);
      expect(values.hashes, 0);
      // An index of b by key: each key hashed to put it in and to take it out.
      expect(keys.hashes, inInclusiveRange(2 * length, 4 * length));
      expect(keys.equals, lessThanOrEqualTo(4 * length));
    });

    test('maps in the same key order up to the middle index only what follows', () {
      final a = map();
      final b = <Object?, Object?>{
        for (var i = 0; i < length ~/ 2; i++) _Counted(i, keys): _Counted(i, values),
        for (var i = length - 1; i >= length ~/ 2; i--) _Counted(i, keys): _Counted(i, values),
      };
      keys.reset();

      expect(DeepEquality.equals(a, b), isTrue);
      expect(values.equals, length);
      expect(keys.hashes, inInclusiveRange(length, 2 * length));
    });

    test('equal sets in the same order compare each item once, and hash nothing', () {
      final a = {for (var i = 0; i < length; i++) _Counted(i, values)};
      final b = {for (var i = 0; i < length; i++) _Counted(i, values)};
      values.reset();

      expect(DeepEquality.equals(a, b), isTrue);
      expect(values.equals, length);
      expect(values.hashes, 0);
    });

    test('sets in another order take a few calls for each item, not one for each pair of items', () {
      final a = {for (var i = 0; i < length; i++) _Counted(i, values)};
      final b = {for (var i = length - 1; i >= 0; i--) _Counted(i, values)};
      values.reset();

      expect(DeepEquality.equals(a, b), isTrue);
      expect(values.hashes, inInclusiveRange(2 * length, 4 * length));
      expect(values.equals, lessThanOrEqualTo(4 * length));
    });

    test('the hash takes one hash code for each key and each value, and compares nothing', () {
      final a = map();
      final items = list();
      keys.reset();

      DeepEquality.hash(a);
      expect(keys.hashes, length);
      expect(values.hashes, length);

      DeepEquality.hash(items);
      expect(values.hashes, 2 * length);
      expect(keys.equals, 0);
      expect(values.equals, 0);
    });
  });
}

/// A NaN with other bits than [double.nan]: the VM hashes a NaN by its bits, and `Object.hash` uses the lowest.
double _nanWithPayload() =>
    (ByteData(8)
          ..setUint32(0, 0x7ff80000)
          ..setUint32(4, 1))
        .getFloat64(0);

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

/// The identity maps among the generated values: no other way tells one from a map with the same entries.
final _identityMaps = Expando<bool>();

/// A list, a map and a set that are a key of both sides, as a key that is a collection is found by identity.
final _sharedList = <Object?>[1];
final _sharedMap = <Object?, Object?>{'k': 1};
final _sharedSet = <Object?>{1};

/// The scalars a generated value is made of: the values around every decision of the equality. Each call makes a
/// new one. The largest numbers are parsed: on the web they cannot be written, and round there.
final _scalars = <Object? Function()>[
  () => null,
  () => true,
  () => false,
  () => 0,
  () => 1,
  () => 2,
  () => 1.0,
  () => 0.0,
  () => -0.0,
  () => 0.5,
  () => double.nan,
  _nanWithPayload,
  () => double.infinity,
  () => '',
  () => 'a',
  () => 'b',
  () => 'A',
  () => '1',
  () => int.parse('9007199254740992'),
  () => int.parse('9007199254740993'),
  () => 9007199254740992.0,
  () => int.parse('9223372036854775807'),
  () => 9223372036854775808.0,
  () => _Model(1),
  () => _Model(2),
  () => _Colliding(1),
  () => _Colliding(2),
  () => _sharedList,
  () => _sharedMap,
  () => _sharedSet,
  () => <Object?>[1],
  () => DateTime.utc(2026, 12, 19, 12),
  () => DateTime.utc(2026, 12, 19, 12).toLocal(),
  () => DateTime.utc(2026, 12, 19, 13),
];

Object? _scalar(Random random) => _scalars[random.nextInt(_scalars.length)]();

/// A random value, nested at most [depth] deep: a scalar, a list, a map or a set, of every kind the equality tells
/// apart.
Object? _value(Random random, int depth) {
  final kind = depth == 0 ? 0 : random.nextInt(100);
  if (kind < 35) {
    return _scalar(random);
  }

  final length = random.nextInt(5);
  if (kind < 55) {
    return <Object?>[for (var i = 0; i < length; i++) _value(random, depth - 1)];
  }

  if (kind < 60) {
    return Uint8List.fromList([for (var i = 0; i < length; i++) random.nextInt(3)]);
  }

  if (kind < 64) {
    return Float64List.fromList([
      for (var i = 0; i < length; i++) random.nextBool() ? double.nan : random.nextInt(3).toDouble(),
    ]);
  }

  if (kind < 80) {
    return <Object?, Object?>{
      for (var i = 0; i < length; i++)
        (random.nextInt(4) == 0 ? _scalar(random) : 'k${random.nextInt(5)}'): _value(random, depth - 1),
    };
  }

  if (kind < 88) {
    // Its keys can be equal to each other.
    final map = HashMap<Object?, Object?>.identity();
    for (var i = 0; i < length; i++) {
      map[random.nextBool() ? _Model(random.nextInt(2)) : _scalar(random)] = _value(random, depth - 1);
    }
    _identityMaps[map] = true;
    return map;
  }

  if (kind < 93) {
    final sorted = SplayTreeMap<String, Object?>((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    for (var i = 0; i < length; i++) {
      sorted['${random.nextBool() ? 'k' : 'K'}${random.nextInt(3)}'] = _value(random, depth - 1);
    }

    return sorted;
  }

  // Its items can be equal to each other, as two lists with the same items are two items of a set.
  final items = [for (var i = 0; i < length; i++) _value(random, depth - 1)];
  return random.nextBool() ? LinkedHashSet<Object?>.of(items) : HashSet<Object?>.of(items);
}

/// A copy of [value] in another shape: its maps and sets in another order, its lists of another class, its numbers as an int
/// or a double, its NaNs with other bits. A pending [replacement] may put another scalar in the place of one part.
Object? _copy(Object? value, Random random, _Replacement replacement) {
  if (replacement.pending && random.nextInt(6) == 0) {
    replacement.pending = false;
    return _scalar(random);
  }

  if (value is List<Object?>) {
    final items = [for (final item in value) _copy(item, random, replacement)];
    return random.nextBool() ? items : List<Object?>.unmodifiable(items);
  }

  if (value is Map<Object?, Object?>) {
    final keepKey = _Replacement(pending: false);
    final entries = [
      for (final MapEntry(:key, value: item) in value.entries)
        MapEntry(
          key is List || key is Map || key is Set ? key : _copy(key, random, keepKey),
          _copy(item, random, replacement),
        ),
    ]..shuffle(random);
    final isIdentityMap = _identityMaps[value] ?? false;
    final copy = isIdentityMap ? HashMap<Object?, Object?>.identity() : <Object?, Object?>{};
    if (isIdentityMap) {
      _identityMaps[copy] = true;
    }

    for (final entry in entries) {
      copy[entry.key] = entry.value;
    }

    return copy;
  }

  if (value is Set<Object?>) {
    final items = [for (final item in value) _copy(item, random, replacement)]..shuffle(random);
    return random.nextBool() ? LinkedHashSet<Object?>.of(items) : HashSet<Object?>.of(items);
  }

  return switch (value) {
    _Model(:final id) => _Model(id),
    DateTime() => random.nextBool() ? value.toUtc() : value.toLocal(),
    1 => random.nextBool() ? 1 : 1.0,
    double(isNaN: true) => random.nextBool() ? double.nan : _nanWithPayload(),
    0 => const [0, 0.0, -0.0][random.nextInt(3)],
    _ => value,
  };
}

/// What [DeepEquality.equals] has to answer, written to be read rather than to be fast: the entries of two maps and
/// the items of two sets are paired by trying each against each, and numbers compare as integers of any size.
bool _reference(Object? a, Object? b) {
  if (a is List<Object?>) {
    if (b is! List<Object?> || a.length != b.length) {
      return false;
    }

    for (var i = 0; i < a.length; i++) {
      if (!_reference(a[i], b[i])) {
        return false;
      }
    }

    return true;
  }

  if (a is Map<Object?, Object?>) {
    if (b is! Map<Object?, Object?> || a.length != b.length) {
      return false;
    }

    final unpaired = b.entries.toList();
    for (final entry in a.entries) {
      final match = unpaired.indexWhere(
        (other) => _referenceScalar(entry.key, other.key) && _reference(entry.value, other.value),
      );
      if (match < 0) {
        return false;
      }
      unpaired.removeAt(match);
    }

    return true;
  }

  if (a is Set<Object?>) {
    if (b is! Set<Object?> || a.length != b.length) {
      return false;
    }

    final unpaired = b.toList();
    for (final item in a) {
      final match = unpaired.indexWhere((other) => _reference(item, other));
      if (match < 0) {
        return false;
      }
      unpaired.removeAt(match);
    }

    return true;
  }

  return _referenceScalar(a, b);
}

bool _referenceScalar(Object? a, Object? b) {
  if (a is num && b is num) {
    return _referenceNumber(a, b);
  }

  if (a is List || a is Map || a is Set || b is List || b is Map || b is Set) {
    return identical(a, b);
  }

  if (a is DateTime && b is DateTime) {
    return a.isAtSameMomentAs(b);
  }

  return a == b;
}

bool _referenceNumber(num a, num b) {
  if (a.isNaN || b.isNaN) {
    return a.isNaN && b.isNaN;
  }

  if (!a.isFinite || !b.isFinite) {
    return a == b;
  }

  final bothWhole = a == a.truncateToDouble() && b == b.truncateToDouble();
  return bothWhole ? BigInt.from(a) == BigInt.from(b) : a == b;
}

/// Whether a copy still has a part to replace with another value.
final class _Replacement {
  bool pending;

  _Replacement({
    required this.pending,
  });
}

/// A value with an equality of its own, as a generated model has.
final class _Model {
  final int id;

  _Model(
    this.id,
  );

  @override
  bool operator ==(Object other) => other is _Model && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '_Model($id)';
}

/// The calls of `==` and `hashCode` of the values that share it.
final class _Calls {
  int equals = 0;
  int hashes = 0;

  int get total => equals + hashes;

  void reset() {
    equals = 0;
    hashes = 0;
  }
}

/// A value that counts how often it is compared and hashed.
final class _Counted {
  final int id;
  final _Calls calls;

  _Counted(
    this.id,
    this.calls,
  );

  @override
  bool operator ==(Object other) {
    calls.equals++;
    return other is _Counted && other.id == id;
  }

  @override
  int get hashCode {
    calls.hashes++;
    return id.hashCode;
  }

  @override
  String toString() => '_Counted($id)';
}
