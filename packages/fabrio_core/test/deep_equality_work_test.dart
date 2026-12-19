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

import 'package:fabrio_core/src/equality.dart';
import 'package:test/test.dart';

// How much work DeepEquality does, counted in the calls of `==` and `hashCode` of the values it is given. A count
// is the same on every machine and in every run, which a time is not: this is the check on how the work grows, and
// `benchmark/equality_benchmark.dart` is the check on how long it takes.
void main() {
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

      final cases = <(Object?, Object?, bool)>[
        (a, a, true),
        (a, shorter, false),
        (items, items, true),
        (items, items.sublist(1), false),
      ];
      for (final (left, right, equal) in cases) {
        expect(DeepEquality.equals(left, right), equal);
      }
      expect((keys: keys.total, values: values.total), (keys: 0, values: 0));
    });

    test('two scalars take one comparison, equal or not', () {
      expect(DeepEquality.equals(_Counted(1, values), _Counted(1, values)), isTrue);
      expect(DeepEquality.equals(_Counted(1, values), _Counted(2, values)), isFalse);
      expect(values.counts, (equals: 2, hashes: 0));
    });

    test('equal lists compare each item once', () {
      expect(DeepEquality.equals(list(), list()), isTrue);
      expect(values.counts, (equals: length, hashes: 0));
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
      expect(keys.counts, (equals: length, hashes: 0));
      expect(values.counts, (equals: length, hashes: 0));
    });

    test('maps in the same key order stop at the first value that differs, with every key compared once', () {
      final a = map();
      final b = map(valueOf: (key) => key + 1);
      keys.reset();

      expect(DeepEquality.equals(a, b), isFalse);
      expect(values.equals, 1);
      // The first key, and each later key of a against it: no other entry can pair with that of b.
      expect(keys.counts, (equals: length, hashes: 0));
    });

    test('maps in another key order take a few calls for each entry, not one for each pair of entries', () {
      final a = map();
      final b = map(reversed: true);
      keys.reset();

      expect(DeepEquality.equals(a, b), isTrue);
      expect(values.counts, (equals: length, hashes: 0));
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
      expect(values.counts, (equals: length, hashes: 0));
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
      expect((keys: keys.hashes, values: values.hashes), (keys: length, values: length));

      DeepEquality.hash(items);
      expect(values.counts, (equals: 0, hashes: 2 * length));
      expect(keys.equals, 0);
    });
  });
}

/// The calls of `==` and `hashCode` of the values that share it.
final class _Calls {
  int equals = 0;
  int hashes = 0;

  int get total => equals + hashes;

  /// The calls of both, to compare at once.
  ({int equals, int hashes}) get counts => (equals: equals, hashes: hashes);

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
