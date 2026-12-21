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

import 'package:test/test.dart';

import 'deep_equality_matchers.dart';

void main() {
  group('DeepEquality', () {
    test('a DateTime equals a DateTime of the same moment, in UTC or not', () {
      final utc = DateTime.utc(2026, 12, 19, 12);
      final local = utc.toLocal();
      expect(utc == local, isFalse);

      expectAllDeepEqual([
        (utc, local),
        ([utc], [local]),
        ({'a': utc}, {'a': local}),
        (<Object?, Object?>{utc: 1}, <Object?, Object?>{local: 1}),
        (<Object?, Object?>{utc: 1, 'a': 2}, <Object?, Object?>{'a': 2, local: 1}),
        ({utc}, {local}),
      ]);
      expectAllDeepDifferent([
        (utc, DateTime.utc(2026, 12, 19, 13)),
        (utc, utc.microsecondsSinceEpoch),
        (utc, utc.toIso8601String()),
      ]);
    });
  });
}
