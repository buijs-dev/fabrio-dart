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
  group('DeepEquality map paths', () {
    test('in the same key order: equal, a value that differs at any position, and another last key', () {
      expectDeepEqualities([
        ({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'b': 2, 'c': 3}, true),
        ({'a': 1, 'b': 2, 'c': 3}, {'a': 0, 'b': 2, 'c': 3}, false),
        ({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'b': 0, 'c': 3}, false),
        ({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'b': 2, 'c': 0}, false),
        ({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'b': 2, 'd': 3}, false),
      ]);
    });

    test('in another key order from the first key', () {
      expectDeepEqualities([
        ({'a': 1, 'b': 2, 'c': 3}, {'c': 3, 'b': 2, 'a': 1}, true),
        ({'a': 1, 'b': 2, 'c': 3}, {'c': 3, 'b': 0, 'a': 1}, false),
        ({'a': 1, 'b': 2, 'c': 3}, {'c': 3, 'b': 2, 'd': 1}, false),
      ]);
    });

    test('in another key order from the middle', () {
      expectDeepEqualities([
        ({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'c': 3, 'b': 2}, true),
        ({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'c': 0, 'b': 2}, false),
        ({'a': 1, 'b': 2, 'c': 3}, {'a': 1, 'c': 3, 'd': 2}, false),
      ]);
    });

    test('null values in another key order are values, not missing keys', () {
      expectDeepEqualities([
        ({'a': null, 'b': 1}, {'b': 1, 'a': null}, true),
        ({'a': null, 'b': 1}, {'b': 1, 'c': null}, false),
        ({'a': null, 'b': 1}, {'b': null, 'a': 1}, false),
        ({'a': null, 'b': null}, {'b': null, 'a': null}, true),
      ]);
    });

    test('nested collections are compared by value on every path', () {
      expectDeepEqualities([
        (
          {
            'a': [1],
            'b': {'c': 2},
          },
          {
            'b': {'c': 2.0},
            'a': [1.0],
          },
          true,
        ),
        (
          {
            'a': [1],
            'b': {'c': 2},
          },
          {
            'b': {'c': 3},
            'a': [1],
          },
          false,
        ),
      ]);
    });

    test('an entry pairs with one entry of the other map, not with two', () {
      final twice = _pointsTo([1, 1]);
      expectAllDeepDifferent([
        (twice, {EqualityPoint(3, 4): 1, EqualityPoint(1, 2): 1}),
        (twice, {EqualityPoint(1, 2): 1, EqualityPoint(3, 4): 1}),
      ]);
    });

    test('a value that differs under an equal key can still pair with a later equal key of an identity map', () {
      expectDeepEqualities([
        (_pointsTo([1, 2]), _pointsTo([2, 1]), true),
        (_pointsTo([1, 2, 3]), _pointsTo([1, 3, 2]), true),
        (_pointsTo([1, 2]), _pointsTo([2, 3]), false),
        (_pointsTo([1, 1, 2]), _pointsTo([2, 2, 1]), false),
        (
          _pointsTo([
            [1],
            null,
          ]),
          _pointsTo([
            null,
            [1.0],
          ]),
          true,
        ),
      ]);
    });
  });
}

/// An identity map in the order of [values], with a key `EqualityPoint(1, 2)` of its own for each: keys equal under
/// ==.
Map<Object?, Object?> _pointsTo(List<Object?> values) {
  final map = LinkedHashMap<Object?, Object?>.identity();
  for (final value in values) {
    map[EqualityPoint(1, 2)] = value;
  }

  return map;
}
