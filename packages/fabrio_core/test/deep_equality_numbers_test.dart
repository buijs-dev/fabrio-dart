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
    test('special numbers compare and hash consistently', () {
      expectAllDeepEqual([
        (0, 0.0),
        (0, -0.0),
        (0.0, -0.0),
        (double.infinity, double.infinity),
        (double.negativeInfinity, double.negativeInfinity),
      ]);
      expectAllDeepDifferent([
        (double.infinity, double.negativeInfinity),
        (double.infinity, 0.0),
      ]);
    });

    test('NaN equals NaN, whatever its bits, and hashes to one value', () {
      final computed = 0.0 / 0.0;
      final payload = nanWithPayload();
      expectAllDeepEqual([
        (double.nan, double.nan),
        (computed, double.nan),
        (payload, double.nan),
        ([double.nan], [computed]),
        (Float64List.fromList([double.nan]), [payload]),
        ({'a': double.nan}, {'a': payload}),
        (<Object?, Object?>{double.nan: 1}, <Object?, Object?>{computed: 1}),
        (<Object?, Object?>{double.nan: 1, 'a': 2}, <Object?, Object?>{'a': 2, payload: 1}),
      ]);
      expectAllDeepDifferent([
        for (final other in <Object?>[null, 0.0, double.infinity, 'NaN', <Object?>[], false]) (double.nan, other),
        (<Object?, Object?>{double.nan: 1}, <Object?, Object?>{double.nan: 2}),
        (<Object?, Object?>{double.nan: 1}, <Object?, Object?>{0.0: 1}),
        (<Object?, Object?>{double.nan: 1, 'a': 2}, <Object?, Object?>{'a': 2, double.nan: 3}),
      ]);
    });

    test(
      'NaNs whose bits differ have one hash, where their own hash codes differ',
      () {
        const nan = double.nan;
        final payload = nanWithPayload();
        expect(payload.isNaN, isTrue);
        expect(payload.hashCode, isNot(nan.hashCode));
        final sameHash = <(Object?, Object?)>[
          (payload, nan),
          ([payload], [nan]),
          ({'a': payload}, {'a': nan}),
          ({payload: 1}, {nan: 1}),
        ];
        for (final (a, b) in sameHash) {
          expect(DeepEquality.hash(a), DeepEquality.hash(b), reason: '$a and $b');
        }
      },
      testOn: 'vm',
    );

    test('a value that holds NaN equals its copy, as it equals itself', () {
      final list = <Object?>[1, double.nan];
      final map = <String, Object?>{
        'a': [double.nan],
      };
      expectAllDeepEqual([
        (list, list),
        (list, [...list]),
        (map, map),
        (
          map,
          {
            'a': [double.nan],
          },
        ),
      ]);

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

        expectAllDeepEqual([
          (twoTo53, asDouble),
          (smallest, -twoTo63),
          ([twoTo53], [asDouble]),
          (<Object?, Object?>{twoTo53: 1}, <Object?, Object?>{asDouble: 1}),
          (<Object?, Object?>{twoTo53: 1, 'a': 2}, <Object?, Object?>{'a': 2, asDouble: 1}),
        ]);
        expectAllDeepDifferent([
          (next, asDouble),
          (largest, twoTo63),
          ([next], [asDouble]),
          ({'a': next}, {'a': asDouble}),
          (<Object?, Object?>{next: 1}, <Object?, Object?>{asDouble: 1}),
          (<Object?, Object?>{next: 1, 'a': 2}, <Object?, Object?>{'a': 2, asDouble: 1}),
        ]);
      },
      testOn: 'vm',
    );
  });
}
