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

import 'package:fabrio_core/src/equality.dart';
import 'package:test/test.dart';

import 'deep_equality_matchers.dart';

void main() {
  group('DeepEquality', () {
    test('sets are equal by their items, in any order', () {
      expectAllDeepEqual([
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
        ({double.nan}, {nanWithPayload()}),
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
      ]);
      expectAllDeepDifferent([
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
      ]);
    });

    test('a set with a comparison of its own is compared by its items, under this equality', () {
      final twice = LinkedHashSet<Object?>.identity()
        ..add(EqualityPoint(1, 2))
        ..add(EqualityPoint(1, 2));
      final twiceToo = LinkedHashSet<Object?>.identity()
        ..add(EqualityPoint(1, 2))
        ..add(EqualityPoint(1, 2));
      expectDeepEqual(twice, twiceToo);

      final caseless = SplayTreeSet<String>((a, b) => a.toLowerCase().compareTo(b.toLowerCase()))..add('A');
      expectAllDeepDifferent([
        (twice, {EqualityPoint(1, 2), EqualityPoint(3, 4)}),
        (caseless, {'a'}),
      ]);
    });

    test('other iterables that are no list or set use their own equality and hash', () {
      final queue = Queue<int>.of([1, 2]);
      expect(DeepEquality.equals(queue, queue), isTrue);
      expectAllDeepDifferent([
        (queue, Queue<int>.of([1, 2])),
        (queue, [1, 2]),
      ]);
      expect(DeepEquality.hash(queue), queue.hashCode);
    });
  });
}
