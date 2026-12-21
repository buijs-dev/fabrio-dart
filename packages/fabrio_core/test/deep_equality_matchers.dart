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

import 'dart:typed_data';

import 'package:fabrio_core/src/equality.dart';
import 'package:test/test.dart';

/// That [a] and [b] are equal, both ways round, with one hash. A [describe] of false leaves the values out of the
/// reason, for values too deep to write.
void expectDeepEqual(Object? a, Object? b, {bool describe = true}) =>
    expectDeepEquality(a, b, equal: true, describe: describe);

/// That [a] and [b] are not equal, both ways round.
void expectDeepDifferent(Object? a, Object? b, {bool describe = true}) =>
    expectDeepEquality(a, b, equal: false, describe: describe);

/// That [a] and [b] are [equal], or not, both ways round; equal values with one hash.
void expectDeepEquality(Object? a, Object? b, {required bool equal, bool describe = true}) {
  expect(DeepEquality.equals(a, b), equal, reason: describe ? '$a and $b' : null);
  expect(DeepEquality.equals(b, a), equal, reason: describe ? '$b and $a' : null);
  if (equal) {
    expect(DeepEquality.hash(a), DeepEquality.hash(b), reason: describe ? '$a and $b' : null);
  }
}

/// That the values of each pair are equal, as [expectDeepEqual] checks it.
void expectAllDeepEqual(List<(Object?, Object?)> pairs) {
  for (final (a, b) in pairs) {
    expectDeepEqual(a, b);
  }
}

/// That the values of each pair are not equal, as [expectDeepDifferent] checks it.
void expectAllDeepDifferent(List<(Object?, Object?)> pairs) {
  for (final (a, b) in pairs) {
    expectDeepDifferent(a, b);
  }
}

/// That the values of each case are equal or not, as its last field says and [expectDeepEquality] checks it.
void expectDeepEqualities(List<(Object?, Object?, bool)> cases, {bool describe = true}) {
  for (final (a, b, equal) in cases) {
    expectDeepEquality(a, b, equal: equal, describe: describe);
  }
}

/// A NaN with other bits than [double.nan]: the VM hashes a NaN by its bits, and `Object.hash` uses the lowest.
double nanWithPayload() =>
    (ByteData(8)
          ..setUint32(0, 0x7ff80000)
          ..setUint32(4, 1))
        .getFloat64(0);

/// A value with an equality of its own, as a generated model has.
final class EqualityPoint {
  final int x;
  final int y;

  EqualityPoint(
    this.x,
    this.y,
  );

  @override
  bool operator ==(Object other) => other is EqualityPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'EqualityPoint($x, $y)';
}

/// Values whose hashes are all the same, so that only their equality tells them apart.
final class EqualityColliding {
  final int id;

  EqualityColliding(this.id);

  @override
  bool operator ==(Object other) => other is EqualityColliding && other.id == id;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'EqualityColliding($id)';
}
