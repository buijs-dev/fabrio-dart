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
import 'dart:math';
import 'dart:typed_data';

import 'package:fabrio_core/src/equality.dart';
import 'package:test/test.dart';

import 'deep_equality_matchers.dart';

// The laws of an equality, checked on random values, and its answers compared with [_reference].
void main() {
  group('DeepEquality laws', () {
    test('answers as the reference does, in both directions, with equal hashes for equal values', () {
      final random = Random(20261219);
      var equal = 0;
      var different = 0;
      for (var round = 0; round < 30000; round++) {
        final a = _value(random, 3);
        // Two independent values are almost never equal, so two of three pairs are a value and its copy in another
        // shape, half of them with one part replaced.
        final b = switch (round % 3) {
          0 => _value(random, 3),
          1 => _copy(a, random, _Replacement(pending: false)),
          _ => _copy(a, random, _Replacement(pending: true)),
        };
        final expected = _reference(a, b);
        final broken = _brokenLaw(a, b, expected);
        if (broken != null) {
          fail(broken);
        }

        expected ? equal++ : different++;
      }

      // The generator has to produce both answers, or the test above checks only one.
      expect(equal, greaterThan(5000));
      expect(different, greaterThan(5000));
    });

    test('is transitive, and equal scalars have equal hashes', () {
      final scalars = [for (final make in _scalars) make()];
      final equalPairs = [
        for (final a in scalars)
          for (final b in scalars)
            if (DeepEquality.equals(a, b)) (a, b),
      ];
      for (final (a, b) in equalPairs) {
        expect(DeepEquality.hash(a), DeepEquality.hash(b), reason: '$a and $b');
        for (final c in scalars.where((c) => DeepEquality.equals(b, c))) {
          expect(DeepEquality.equals(a, c), isTrue, reason: '$a, $b and $c');
        }
      }
    });
  });
}

/// The first law that [DeepEquality] breaks for [a] and [b], which the reference says are [expected] to be equal or
/// not, or null when it breaks none.
String? _brokenLaw(Object? a, Object? b, bool expected) => [
  if (DeepEquality.equals(a, b) != expected) 'equals is ${!expected}, the reference says $expected: $a and $b',
  if (DeepEquality.equals(b, a) != expected) 'not symmetric: $a and $b',
  if (expected && DeepEquality.hash(a) != DeepEquality.hash(b)) 'equal with different hashes: $a and $b',
  if (!DeepEquality.equals(a, a)) 'not equal to itself: $a',
].firstOrNull;

/// The identity maps among the generated values: no other way tells one from a map with the same entries.
final _identityMaps = Expando<bool>();

/// A list, a map and a set that are a key of both sides, as a key that is a collection is found by identity.
final _sharedList = <Object?>[1];
final _sharedMap = <Object?, Object?>{'k': 1};
final _sharedSet = <Object?>{1};

/// The scalars a generated value is made of: the values around every decision of the equality. Each call makes a
/// new one. The largest numbers are parsed: on the web they cannot be written, and round there.
final _scalars = <Object? Function()>[
  () => null,
  () => true,
  () => false,
  () => 0,
  () => 1,
  () => 2,
  () => 1.0,
  () => 0.0,
  () => -0.0,
  () => 0.5,
  () => double.nan,
  nanWithPayload,
  () => double.infinity,
  () => '',
  () => 'a',
  () => 'b',
  () => 'A',
  () => '1',
  () => int.parse('9007199254740992'),
  () => int.parse('9007199254740993'),
  () => 9007199254740992.0,
  () => int.parse('9223372036854775807'),
  () => 9223372036854775808.0,
  () => _Model(1),
  () => _Model(2),
  () => EqualityColliding(1),
  () => EqualityColliding(2),
  () => _sharedList,
  () => _sharedMap,
  () => _sharedSet,
  () => <Object?>[1],
  () => DateTime.utc(2026, 12, 19, 12),
  () => DateTime.utc(2026, 12, 19, 12).toLocal(),
  () => DateTime.utc(2026, 12, 19, 13),
];

/// The kinds of a generated value that is no scalar, each with the share it has of a hundred: a kind below the first
/// bound is a scalar, one below the next bound a list, and so on.
final _collectionKinds = <(int, Object? Function(_Draw draw))>[
  (55, _list),
  (60, _bytes),
  (64, _doubles),
  (80, _map),
  (88, _identityMap),
  (93, _sortedMap),
  (100, _set),
];

Object? _scalar(Random random) => _scalars[random.nextInt(_scalars.length)]();

/// A random value, nested at most [depth] deep: a scalar, a list, a map or a set, of every kind the equality tells
/// apart.
Object? _value(Random random, int depth) {
  final kind = depth == 0 ? 0 : random.nextInt(100);
  if (kind < 35) {
    return _scalar(random);
  }

  final (_, make) = _collectionKinds.firstWhere((collection) => kind < collection.$1);
  return make(_Draw(random, depth, random.nextInt(5)));
}

Object? _list(_Draw draw) => <Object?>[for (var i = 0; i < draw.length; i++) draw.item()];

Object? _bytes(_Draw draw) => Uint8List.fromList([for (var i = 0; i < draw.length; i++) draw.random.nextInt(3)]);

Object? _doubles(_Draw draw) => Float64List.fromList([
  for (var i = 0; i < draw.length; i++) draw.random.nextBool() ? double.nan : draw.random.nextInt(3).toDouble(),
]);

Object? _map(_Draw draw) => <Object?, Object?>{
  for (var i = 0; i < draw.length; i++)
    (draw.random.nextInt(4) == 0 ? _scalar(draw.random) : 'k${draw.random.nextInt(5)}'): draw.item(),
};

/// A map whose keys can be equal to each other.
Object? _identityMap(_Draw draw) {
  final map = HashMap<Object?, Object?>.identity();
  for (var i = 0; i < draw.length; i++) {
    map[draw.random.nextBool() ? _Model(draw.random.nextInt(2)) : _scalar(draw.random)] = draw.item();
  }
  _identityMaps[map] = true;
  return map;
}

Object? _sortedMap(_Draw draw) {
  final sorted = SplayTreeMap<String, Object?>((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  for (var i = 0; i < draw.length; i++) {
    sorted['${draw.random.nextBool() ? 'k' : 'K'}${draw.random.nextInt(3)}'] = draw.item();
  }

  return sorted;
}

/// A set whose items can be equal to each other, as two lists with the same items are two items of a set.
Object? _set(_Draw draw) {
  final items = [for (var i = 0; i < draw.length; i++) draw.item()];
  return draw.random.nextBool() ? LinkedHashSet<Object?>.of(items) : HashSet<Object?>.of(items);
}

/// A copy of [value] in another shape: its maps and sets in another order, its lists of another class, its numbers as an int
/// or a double, its NaNs with other bits. A pending [replacement] may put another scalar in the place of one part.
Object? _copy(Object? value, Random random, _Replacement replacement) {
  if (replacement.pending && random.nextInt(6) == 0) {
    replacement.pending = false;
    return _scalar(random);
  }

  return switch (value) {
    List<Object?>() => _copyList(value, random, replacement),
    Map<Object?, Object?>() => _copyMap(value, random, replacement),
    Set<Object?>() => _copySet(value, random, replacement),
    _ => _copyScalar(value, random),
  };
}

Object? _copyList(List<Object?> value, Random random, _Replacement replacement) {
  final items = [for (final item in value) _copy(item, random, replacement)];
  return random.nextBool() ? items : List<Object?>.unmodifiable(items);
}

/// A copy of the map [value] whose keys that are a collection stay the same, as they are found by identity.
Object? _copyMap(Map<Object?, Object?> value, Random random, _Replacement replacement) {
  final keepKey = _Replacement(pending: false);
  final entries = [
    for (final MapEntry(:key, value: item) in value.entries)
      MapEntry(
        _isCollection(key) ? key : _copy(key, random, keepKey),
        _copy(item, random, replacement),
      ),
  ]..shuffle(random);
  final isIdentityMap = _identityMaps[value] ?? false;
  final copy = isIdentityMap ? HashMap<Object?, Object?>.identity() : <Object?, Object?>{};
  if (isIdentityMap) {
    _identityMaps[copy] = true;
  }

  copy.addEntries(entries);
  return copy;
}

Object? _copySet(Set<Object?> value, Random random, _Replacement replacement) {
  final items = [for (final item in value) _copy(item, random, replacement)]..shuffle(random);
  return random.nextBool() ? LinkedHashSet<Object?>.of(items) : HashSet<Object?>.of(items);
}

Object? _copyScalar(Object? value, Random random) => switch (value) {
  _Model(:final id) => _Model(id),
  DateTime() => random.nextBool() ? value.toUtc() : value.toLocal(),
  1 => random.nextBool() ? 1 : 1.0,
  double(isNaN: true) => random.nextBool() ? double.nan : nanWithPayload(),
  0 => const [0, 0.0, -0.0][random.nextInt(3)],
  _ => value,
};

bool _isCollection(Object? value) => value is List || value is Map || value is Set;

/// What [DeepEquality.equals] has to answer, written to be read rather than to be fast: the entries of two maps and
/// the items of two sets are paired by trying each against each, and numbers compare as integers of any size.
bool _reference(Object? a, Object? b) => switch ((a, b)) {
  (List<Object?> a, List<Object?> b) => a.length == b.length && _referenceLists(a, b),
  (List<Object?>(), _) => false,
  (Map<Object?, Object?> a, Map<Object?, Object?> b) => a.length == b.length && _referenceMaps(a, b),
  (Map<Object?, Object?>(), _) => false,
  (Set<Object?> a, Set<Object?> b) => a.length == b.length && _referenceSets(a, b),
  (Set<Object?>(), _) => false,
  _ => _referenceScalar(a, b),
};

bool _referenceLists(List<Object?> a, List<Object?> b) {
  for (var i = 0; i < a.length; i++) {
    if (!_reference(a[i], b[i])) {
      return false;
    }
  }

  return true;
}

bool _referenceMaps(Map<Object?, Object?> a, Map<Object?, Object?> b) => _pairsEach(
  a.entries,
  b.entries,
  (entry, other) => _referenceScalar(entry.key, other.key) && _reference(entry.value, other.value),
);

bool _referenceSets(Set<Object?> a, Set<Object?> b) => _pairsEach(a, b, _reference);

/// Whether each item of [a] pairs with an item of [b] of its own, under [matches].
bool _pairsEach<T>(Iterable<T> a, Iterable<T> b, bool Function(T item, T other) matches) {
  final unpaired = b.toList();
  for (final item in a) {
    final match = unpaired.indexWhere((other) => matches(item, other));
    if (match < 0) {
      return false;
    }
    unpaired.removeAt(match);
  }

  return true;
}

bool _referenceScalar(Object? a, Object? b) {
  if (a is num && b is num) {
    return _referenceNumber(a, b);
  }

  if (_isCollection(a) || _isCollection(b)) {
    return identical(a, b);
  }

  if (a is DateTime && b is DateTime) {
    return a.isAtSameMomentAs(b);
  }

  return a == b;
}

bool _referenceNumber(num a, num b) {
  if (a.isNaN || b.isNaN) {
    return a.isNaN && b.isNaN;
  }

  if (!a.isFinite || !b.isFinite) {
    return a == b;
  }

  final bothWhole = a == a.truncateToDouble() && b == b.truncateToDouble();
  return bothWhole ? BigInt.from(a) == BigInt.from(b) : a == b;
}

/// What a generated collection is made of: the [random] it draws from, the [depth] it may nest to, and its [length].
final class _Draw {
  final Random random;
  final int depth;
  final int length;

  _Draw(
    this.random,
    this.depth,
    this.length,
  );

  /// An item of the collection, one level less deep.
  Object? item() => _value(random, depth - 1);
}

/// Whether a copy still has a part to replace with another value.
final class _Replacement {
  bool pending;

  _Replacement({
    required this.pending,
  });
}

/// A value with an equality of its own, as a generated model has.
final class _Model {
  final int id;

  _Model(
    this.id,
  );

  @override
  bool operator ==(Object other) => other is _Model && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '_Model($id)';
}
