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

import 'package:fabrio_core/fabrio_core.dart';

import 'src/budget.dart';
import 'src/lookup_equality.dart';

/// The speed of [DeepEquality], and the check that a change did not make it slower: see [runBudgets]. The yardstick is
/// [LookupEquality], on the same values.
void main() => runBudgets(
  file: 'benchmark/equality_benchmark.dart',
  subject: 'DeepEquality',
  yardstick: 'yardstick',
  cases: _cases(),
);

List<BudgetCase> _cases() {
  final object = _object(1);
  final ints = List<int>.generate(1000, (i) => i);
  final bytes = Uint8List.fromList(List.generate(1000, (i) => i & 255));
  final objects = [for (var i = 0; i < 50; i++) _object(i)];
  return [
    _equals(name: 'object, equal, same key order', budget: 0.60, a: object, b: _object(1)),
    _equals(name: 'object, equal, other key order', budget: 0.31, a: object, b: _object(1, reversed: true)),
    _equals(
      name: 'object, last value differs',
      budget: 0.59,
      a: object,
      b: _object(1, createdAt: '2026-01-02T00:00:00Z'),
    ),
    _equals(name: 'object, first value differs', budget: 0.17, a: object, b: _object(2)),
    _equals(
      name: 'list of 50 objects, equal',
      budget: 0.62,
      a: objects,
      b: [for (var i = 0; i < 50; i++) _object(i)],
    ),
    _equals(name: 'List<int> of 1000, equal', budget: 0.80, a: ints, b: List<int>.of(ints)),
    _equals(name: 'Uint8List of 1000, equal', budget: 0.77, a: bytes, b: Uint8List.fromList(bytes)),
    _equals(
      name: 'List<String> of 200, equal',
      budget: 0.61,
      a: List<String>.generate(200, (i) => 's$i'),
      b: List<String>.generate(200, (i) => 's$i'),
    ),
    _hash(name: 'hash of the list of 50 objects', budget: 0.73, value: objects),
    _hash(name: 'hash of the object', budget: 0.69, value: object),
    _hash(name: 'hash of the List<int> of 1000', budget: 1.16, value: ints),
  ];
}

/// A JSON object as an API sends one: twelve keys, with a list and an object within.
Map<String, Object?> _object(
  int id, {
  String createdAt = '2026-01-01T00:00:00Z',
  bool reversed = false,
}) {
  final object = <String, Object?>{
    'id': id,
    'name': 'name$id',
    'status': 'OPEN',
    'weight': 1.5,
    'tags': ['a', 'b'],
    'address': {'street': 's$id', 'city': 'c', 'zip': '1234'},
    'active': true,
    'note': null,
    'count': 3,
    'code': 'X$id',
    'ref': 'R',
    'createdAt': createdAt,
  };
  return reversed ? Map.fromEntries(object.entries.toList().reversed) : object;
}

/// Compares [a] with [b], with each.
BudgetCase _equals({
  required String name,
  required double budget,
  required Object? a,
  required Object? b,
}) => BudgetCase(
  name: name,
  budget: budget,
  subject: (_) => DeepEquality.equals(a, b),
  yardstick: (_) => LookupEquality.equals(a, b),
);

/// Hashes [value], with each.
BudgetCase _hash({
  required String name,
  required double budget,
  required Object? value,
}) => BudgetCase(
  name: name,
  budget: budget,
  subject: (_) => DeepEquality.hash(value).isEven,
  yardstick: (_) => LookupEquality.hash(value).isEven,
);
