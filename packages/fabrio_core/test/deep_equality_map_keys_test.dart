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

import 'package:test/test.dart';

import 'deep_equality_matchers.dart';

void main() {
  group('DeepEquality map keys', () {
    test('null map keys compare and hash by value', () {
      expectAllDeepEqual([
        (<Object?, Object?>{null: 1}, <Object?, Object?>{null: 1.0}),
        (<Object?, Object?>{null: null}, <Object?, Object?>{null: null}),
      ]);
      expectAllDeepDifferent([
        (<Object?, Object?>{null: 1}, <Object?, Object?>{'a': 1}),
        (<Object?, Object?>{null: 1}, <Object?, Object?>{null: 2}),
      ]);
    });

    test('a custom comparator cannot make different keys equal', () {
      final a = <String, Object?>{'a': 1};
      final b = SplayTreeMap<String, Object?>(
        (x, y) => x.toLowerCase().compareTo(y.toLowerCase()),
      )..['A'] = 1;

      expectDeepDifferent(a, b);
    });

    test('equal keys and nested values agree regardless of the map comparator', () {
      final a = <String, Object?>{
        'a': [1, null],
      };
      final b = SplayTreeMap<String, Object?>(
        (x, y) => x.toLowerCase().compareTo(y.toLowerCase()),
      )..['a'] = [1.0, null];

      expectDeepEqual(a, b);
    });

    test('custom-equality maps with keys equal under == match their multiset of entries', () {
      final a = _pointsTo([
        null,
        [1],
        'x',
      ]);
      final b = _pointsTo([
        'x',
        null,
        [1.0],
      ]);
      expectDeepEqual(a, b);

      final differentValues = _pointsTo([
        null,
        [1],
        'y',
      ]);
      final differentKey = HashMap<Object?, Object?>.identity()
        ..[EqualityPoint(1, 2)] = null
        ..[EqualityPoint(1, 2)] = [1]
        ..[EqualityPoint(3, 4)] = 'x';
      expectAllDeepDifferent([
        (a, differentValues),
        (a, differentKey),
      ]);
    });

    test('numerically equal map keys of different types match and hash equally', () {
      expectAllDeepEqual([
        (<Object?, Object?>{1: 'a'}, <Object?, Object?>{1.0: 'a'}),
        (<Object?, Object?>{0: 'a'}, <Object?, Object?>{-0.0: 'a'}),
      ]);
    });

    test('list and map keys use ordinary equality rather than deep equality', () {
      expectAllDeepDifferent([
        (
          {
            [1]: 'a',
          },
          {
            [1]: 'a',
          },
        ),
        (
          {
            {'k': 1}: 'a',
          },
          {
            {'k': 1}: 'a',
          },
        ),
      ]);

      final listKey = [1];
      final mapKey = {'k': 1};
      expectAllDeepEqual([
        (
          {
            listKey: [2],
          },
          {
            listKey: [2.0],
          },
        ),
        (
          {
            mapKey: [2],
          },
          {
            mapKey: [2.0],
          },
        ),
      ]);
    });

    test('hash-colliding map keys are told apart', () {
      expectDeepDifferent({EqualityColliding(1): 'a'}, {EqualityColliding(2): 'a'});

      final a = {EqualityColliding(1): 'a', EqualityColliding(2): 'b'};
      final b = {EqualityColliding(2): 'b', EqualityColliding(1): 'a'};
      expectDeepEqual(a, b);
    });

    test('comparing a SplayTreeMap against a map with incompatible key types does not throw', () {
      final sorted = SplayTreeMap<String, Object?>()..['a'] = 1;
      expectAllDeepDifferent([
        (sorted, <Object?, Object?>{1: 1}),
        (sorted, <Object?, Object?>{null: 1}),
      ]);
    });

    test('custom-equality maps compare multiplicities, multiple nulls, NaN, and ordinary maps', () {
      expectAllDeepEqual([
        (_pointsTo([null, null]), _pointsTo([null, null])),
        (_pointsTo([double.nan, 1]), _pointsTo([double.nan, 1])),
      ]);
      expectAllDeepDifferent([
        (_pointsTo([1, 1, 2]), _pointsTo([1, 2, 2])),
        (_pointsTo([null, null]), _pointsTo([null, 1])),
        (_pointsTo([double.nan, 1]), _pointsTo([double.nan, 2])),
        (<Object?, Object?>{EqualityPoint(1, 2): 1, EqualityPoint(3, 4): 2}, _pointsTo([1, 2])),
      ]);
    });
  });
}

/// An identity map with a key `EqualityPoint(1, 2)` of its own for each of [values]: keys equal under ==.
Map<Object?, Object?> _pointsTo(List<Object?> values) {
  final map = HashMap<Object?, Object?>.identity();
  for (final value in values) {
    map[EqualityPoint(1, 2)] = value;
  }

  return map;
}
