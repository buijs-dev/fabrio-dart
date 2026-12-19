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

import 'package:fabrio_core/fabrio_core.dart';
import 'package:test/test.dart';

void main() {
  group('FrozenList', () {
    test('of copies, so that changing what it was given changes nothing', () {
      final items = [1, 2];
      final frozen = FrozenList.of(items);
      items.add(3);
      expect(frozen, [1, 2]);
      expect(() => frozen.add(4), throwsUnsupportedError);
      expect(() => frozen[0] = 9, throwsUnsupportedError);
    });

    test('constant keeps the list itself: a const list cannot change, and costs no copy', () {
      const items = [1, 2];
      const frozen = FrozenList.constant(items);
      expect(identical(frozen, items), isTrue);
      expect(() => frozen.add(3), throwsUnsupportedError);
    });

    test('is a list while the app runs', () {
      final Object frozen = FrozenList.of([1]);
      expect(frozen, isA<List<int>>());
    });
  });

  group('FrozenMap', () {
    test('of copies, and cannot change', () {
      final entries = {'a': 1};
      final frozen = FrozenMap.of(entries);
      entries['b'] = 2;
      expect(frozen, {'a': 1});
      expect(() => frozen['c'] = 3, throwsUnsupportedError);
    });

    test('constant keeps the map itself', () {
      const entries = {'a': 1};
      expect(identical(const FrozenMap.constant(entries), entries), isTrue);
    });

    test('json copies a free JSON object, unmodifiable also within', () {
      final inner = [1];
      final frozen = FrozenMap.json({'a': inner});
      inner.add(2);
      expect(frozen, {
        'a': [1],
      });
      expect(() => (frozen['a']! as List<Object?>).add(3), throwsUnsupportedError);
    });
  });

  group('FrozenBytes', () {
    test('of copies, and cannot change', () {
      final bytes = [1, 2];
      final frozen = FrozenBytes.of(bytes);
      bytes[0] = 9;
      expect(frozen, [1, 2]);
      expect(() => frozen[0] = 9, throwsUnsupportedError);
    });
  });

  group('FrozenJson', () {
    test('of copies any JSON value, unmodifiable also within; null is a JSON value', () {
      final inner = <String, Object?>{'n': 1};
      final frozen = FrozenJson.of([inner]);
      inner['n'] = 2;
      expect(frozen.value, [
        {'n': 1},
      ]);
      expect(() => (frozen.value! as List<Object?>).add(1), throwsUnsupportedError);
      expect(FrozenJson.of(null).value, isNull);
      expect(FrozenJson.of('a').value, 'a');
    });

    test('constant keeps the value itself', () {
      const value = [1];
      expect(identical(const FrozenJson.constant(value).value, value), isTrue);
    });
  });

  test('the decoders of Json give frozen collections', () {
    final FrozenList<int> list = Json.listValue([1], Json.integerValue);
    final FrozenMap<String, int> map = Json.mapOf({'a': 1}, Json.integerValue);
    final FrozenMap<String, Object?> object = Json.objectValue({'a': 1});
    final FrozenBytes bytes = Json.bytesValue('AQI=');
    final FrozenJson any = Json.anyValue([1]);
    expect(() => list.add(2), throwsUnsupportedError);
    expect(() => map['b'] = 2, throwsUnsupportedError);
    expect(() => object['b'] = 2, throwsUnsupportedError);
    expect(() => bytes[0] = 2, throwsUnsupportedError);
    expect(() => (any.value! as List<Object?>).add(2), throwsUnsupportedError);
  });
}
