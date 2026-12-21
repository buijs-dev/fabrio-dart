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

import 'package:fabrio_core/src/equality.dart';
import 'package:test/test.dart';

import 'deep_equality_matchers.dart';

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
      expectAllDeepEqual([
        (<Object?>[], <Object?>[]),
        (<String, Object?>{}, <String, Object?>{}),
        ([null], [null]),
        ({'a': null}, {'a': null}),
        ([<Object?>[]], [<Object?>[]]),
        ([<String, Object?>{}], [<String, Object?>{}]),
        ({'a': <Object?>[]}, {'a': <Object?>[]}),
        ({'a': <String, Object?>{}}, {'a': <String, Object?>{}}),
      ]);
      expectAllDeepDifferent([
        (null, <Object?>[]),
        (null, <String, Object?>{}),
        (<Object?>[], <String, Object?>{}),
        ([<Object?>[]], [<String, Object?>{}]),
        ({'a': <Object?>[]}, {'a': <String, Object?>{}}),
      ]);
      expect(DeepEquality.hash(null), null.hashCode);
    });

    test('a const Object map value is distinct from null', () {
      final withNull = {'k': null};
      final a = {'k': const Object()};
      final b = {'k': const Object()};

      expectDeepDifferent(withNull, a);
      expectDeepEqual(a, b);
    });

    test('scalar values use their own equality and hash', () {
      expectDeepEqual(EqualityPoint(1, 2), EqualityPoint(1, 2));
      expectAllDeepDifferent([
        (EqualityPoint(1, 2), EqualityPoint(2, 1)),
        (1, '1'),
        (true, 1),
      ]);
      final point = EqualityPoint(1, 2);
      expect(DeepEquality.hash(point), point.hashCode);
    });

    test('a record uses its own equality, as any other value: a list in it is compared by identity', () {
      final list = [1];
      expect(DeepEquality.equals((list,), (list,)), isTrue);
      expect(DeepEquality.equals(([1],), ([1],)), isFalse);
      expect(DeepEquality.hash((1, 'a')), (1, 'a').hashCode);
    });

    test('different list and map implementations and type arguments compare by value', () {
      expectAllDeepEqual([
        (<int>[1, 2], <num>[1, 2.0]),
        (const <int>[1, 2], List<Object?>.unmodifiable(<Object?>[1, 2])),
        (Float64List.fromList([1.0, 2.0]), [1, 2]),
        (<String, int>{'a': 1}, <Object?, Object?>{'a': 1.0}),
        (const <String, int>{'a': 1}, Map<Object?, Object?>.unmodifiable(<Object?, Object?>{'a': 1})),
      ]);
    });

    test('list element positions, multiplicities, and deep mismatches are detected', () {
      expectAllDeepDifferent([
        ([null, 1], [1, null]),
        ([1, 1, 2], [1, 2, 2]),
        (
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
        (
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
      ]);
    });

    test('lists and maps are equal by their elements, maps in any order', () {
      expectDeepEqualities([
        (
          [
            1,
            [2],
          ],
          [
            1,
            [2],
          ],
          true,
        ),
        ([1, 2], [2, 1], false),
        ([1], [1, 2], false),
        (
          {
            'a': 1,
            'b': [2],
          },
          {
            'b': [2],
            'a': 1,
          },
          true,
        ),
        ({'a': 1}, {'b': 1}, false),
        ({'a': 1}, {'a': 2}, false),
        ({'a': 1}, {'a': 1, 'b': 2}, false),
        ('a', 'a', true),
        ([1], {'a': 1}, false),
      ]);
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
      expectAllDeepEqual([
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
        ([EqualityPoint(1, 2)], [EqualityPoint(1, 2)]),
      ]);
    });

    test('values that are not equal are told apart, also when their hashes are the same', () {
      expect(DeepEquality.hash([EqualityColliding(1)]), DeepEquality.hash([EqualityColliding(2)]));
      expectAllDeepDifferent([
        ([EqualityColliding(1)], [EqualityColliding(2)]),
        ({'a': EqualityColliding(1)}, {'a': EqualityColliding(2)}),
        // A map of the same length that lacks a key of the other.
        ({'a': null}, {'b': null}),
      ]);
    });

    test('works as equals and hashCode for a HashSet', () {
      final set = HashSet<Object?>(equals: DeepEquality.equals, hashCode: DeepEquality.hash);
      // Each step, the value it takes, and what it answers.
      final steps = <(bool Function(Object?), Object?, bool)>[
        (
          set.add,
          [
            1,
            {'a': 2, 'b': 3},
          ],
          true,
        ),
        (
          set.add,
          [
            1.0,
            {'b': 3, 'a': 2},
          ],
          false,
        ),
        (
          set.contains,
          [
            1.0,
            {'b': 3, 'a': 2},
          ],
          true,
        ),
        (
          set.contains,
          [
            1,
            {'a': 2, 'b': 4},
          ],
          false,
        ),
      ];
      for (final (step, value, answer) in steps) {
        expect(step(value), answer, reason: '$value');
      }
      expect(set, hasLength(1));
    });
  });
}
