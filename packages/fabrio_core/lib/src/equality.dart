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

/// Structural equality of the values that generated models hold: lists, sets, JSON objects and what is in them.
/// Generated `==` and `hashCode` call it.
///
/// A [List] equals a list with equal items in the same order, a [Set] a set with equal items in any order, and a
/// [Map] a map with equal entries in any order; their classes and type arguments do not count. Any other value uses
/// its own `==` and `hashCode`, with three exceptions that keep the equality reflexive and transitive, and [hash] in
/// agreement with it:
///
/// - NaN equals NaN, so a value that holds one equals its copy, as it equals itself;
/// - an `int` equals a `double` only when they are exactly the same number: beyond 2^53 the `==` of the VM rounds
///   the int first;
/// - a [DateTime] equals a [DateTime] of the same moment, in UTC or not.
///
/// Map keys compare as such values, not recursively, whatever key comparison a map has of its own. Records compare
/// with their own `==`. The values inside must have a lawful `==` and `hashCode`, and nothing may change during a
/// comparison. Values nested deeper than the call stack goes, and collections that contain themselves, are
/// supported: two such values are equal when no difference can be found in them, however deep one looks.
abstract final class DeepEquality {
  /// Whether an int is a double, as in JavaScript: there `==` of the two is exact.
  static const _intsAreDoubles = identical(0, 0.0);

  /// 2^63, which `toInt` turns into the largest int: one less.
  static const _twoTo63 = 9223372036854775808.0;

  /// The hash of every NaN: the VM hashes a NaN by its bits, and those differ.
  static const _nanHash = 0x7ff80000;

  /// Where the hash of a list, a map and a set start, so that empty ones and null differ.
  static const _listSeed = 0x2f1b;
  static const _mapSeed = 0x51ed;
  static const _setSeed = 0x3a97;

  /// Keeps a hash a small integer, on the web too.
  static const _hashMask = 0x1fffffff;

  /// How many collections deep a comparison goes on the call stack. Deeper, a worklist takes over, which does not
  /// overflow the stack and does not go round a collection that contains itself.
  static const _stackDepth = 256;

  /// How many collections deep the hash looks. Deeper, a collection adds only its kind: values that are equal are so
  /// at every depth, so their hashes still agree, and the hash ends, also of a collection that contains itself.
  static const _hashDepth = 64;

  // A const Object() would be identical to a caller's const Object() map value.
  static final _nullValue = Object();

  /// Whether [a] and [b] are structurally equal, matching [hash] for use in hash-based collections.
  static bool equals(Object? a, Object? b) => _equals(a, b, 0, null);

  /// A structural hash code for [value] that agrees with [equals].
  static int hash(Object? value) => _hash(value, 0);

  /// [depth] counts the collections on the call stack. [matching] holds, once the worklist has taken over, the pairs
  /// of maps and sets whose items are being matched further up: met again, they are taken as equal.
  static bool _equals(Object? a, Object? b, int depth, Set<_Pair>? matching) {
    // Sound because the equality is reflexive, NaN included.
    if (identical(a, b)) {
      return true;
    }

    // A list, a set and a map are told apart from a scalar in two checks, as a list and a map were before sets.
    if (a is Iterable<Object?>) {
      if (a is List<Object?>) {
        if (b is! List<Object?>) {
          return false;
        }

        return depth < _stackDepth ? _lists(a, b, depth + 1, matching) : _worklist(a, b, matching);
      }

      if (a is Set<Object?>) {
        if (b is! Set<Object?>) {
          return false;
        }

        return depth < _stackDepth ? _sets(a, b, depth + 1, matching) : _worklist(a, b, matching);
      }
    } else if (a is Map<Object?, Object?>) {
      if (b is! Map<Object?, Object?>) {
        return false;
      }

      return depth < _stackDepth ? _maps(a, b, depth + 1, matching) : _worklist(a, b, matching);
    }

    return _scalars(a, b);
  }

  static int _hash(Object? value, int depth) {
    if (value is Iterable<Object?>) {
      if (value is List<Object?>) {
        if (depth >= _hashDepth) {
          return _listSeed;
        }

        // In order, as list equality is.
        var result = _listSeed;
        final length = value.length;
        for (var i = 0; i < length; i++) {
          result = _combine(result, _hash(value[i], depth + 1));
        }

        return _finish(result);
      }

      if (value is Set<Object?>) {
        if (depth >= _hashDepth) {
          return _setSeed;
        }

        // Without order, as set equality is.
        var sum = 0;
        for (final item in value) {
          sum = _hashMask & (sum + _finish(_combine(_setSeed, _hash(item, depth + 1))));
        }

        return _finish(_combine(_setSeed, sum));
      }
    } else if (value is Map<Object?, Object?>) {
      if (depth >= _hashDepth) {
        return _mapSeed;
      }

      if (value.isEmpty) {
        return _finish(_combine(_mapSeed, 0));
      }

      // Without order, as map equality is: a sum of the hashes of the entries.
      var sum = 0;
      final keys = value.keys.iterator;
      final values = value.values.iterator;
      while (keys.moveNext() && values.moveNext()) {
        final entry = _combine(_combine(_mapSeed, _scalarHash(keys.current)), _hash(values.current, depth + 1));
        sum = _hashMask & (sum + _finish(entry));
      }

      return _finish(_combine(_mapSeed, sum));
    }

    return _scalarHash(value);
  }

  /// The equality of two values that are no collections of the same kind, and of two map keys.
  static bool _scalars(Object? a, Object? b) {
    // What only applies to equal numbers comes after ==, so that it costs other values nothing.
    if (a == b) {
      if (_intsAreDoubles || a is! num) {
        return true;
      }

      if (a is int) {
        return b is! double || _exact(a, b);
      }

      return b is! int || _exact(b, a.toDouble());
    }

    // What makes unequal values equal comes after == as well.
    if (a is double) {
      return b is double && a.isNaN && b.isNaN;
    }

    return a is DateTime && b is DateTime && a.isAtSameMomentAs(b);
  }

  /// Whether [i] is exactly [d], given that they are `==`: that rounds the int to a double first.
  static bool _exact(int i, double d) => d != _twoTo63 && d.toInt() == i;

  /// The hash that agrees with [_scalars].
  static int _scalarHash(Object? value) {
    if (value is double) {
      return value.isNaN ? _nanHash : value.hashCode;
    }

    return value is DateTime ? value.microsecondsSinceEpoch.hashCode : value.hashCode;
  }

  /// Adds [value] to [hash]: the step of the hash of Bob Jenkins that `Object.hash` is made of. That one finishes
  /// at every call, which costs a list a quarter of its time.
  static int _combine(int hash, int value) {
    hash = _hashMask & (hash + value);
    hash = _hashMask & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  /// Ends what [_combine] started, spreading the last values over all the bits.
  static int _finish(int hash) {
    hash = _hashMask & (hash + ((0x03ffffff & hash) << 3));
    hash = hash ^ (hash >> 11);
    return _hashMask & (hash + ((0x00003fff & hash) << 15));
  }

  static bool _lists(List<Object?> a, List<Object?> b, int depth, Set<_Pair>? matching) {
    final length = a.length;
    if (length != b.length) {
      return false;
    }

    for (var i = 0; i < length; i++) {
      if (!_equals(a[i], b[i], depth, matching)) {
        return false;
      }
    }

    return true;
  }

  /// Two maps are equal when their entries pair off, one to one, with equal keys and equal values.
  ///
  /// The lookup of a map follows the key comparison of that map, so it is never used: the maps are walked side by
  /// side, which pairs off the entries of maps in the same order without hashing or allocating. A pair that is
  /// accepted is settled, whatever follows, so [_indexed] only gets the entries from the first that differ.
  static bool _maps(Map<Object?, Object?> a, Map<Object?, Object?> b, int depth, Set<_Pair>? matching) {
    final length = a.length;
    if (length != b.length) {
      return false;
    }

    if (length == 0) {
      return true;
    }

    final keysA = a.keys.iterator;
    final valuesA = a.values.iterator;
    final keysB = b.keys.iterator;
    final valuesB = b.values.iterator;
    while (keysA.moveNext() && valuesA.moveNext() && keysB.moveNext() && valuesB.moveNext()) {
      final keyB = keysB.current;
      if (!_scalars(keysA.current, keyB)) {
        // Another order, or other keys.
        return _indexed(keysA, valuesA, keysB, valuesB, depth, matching);
      }

      if (!_equals(valuesA.current, valuesB.current, depth, matching)) {
        // The entry of b can only pair with a later entry of a that has an equal key. A map with unique keys has
        // none; a map with a key comparison of its own, such as an identity map, may.
        while (keysA.moveNext()) {
          if (_scalars(keysA.current, keyB)) {
            return _indexed(
              a.keys.iterator..moveNext(),
              a.values.iterator..moveNext(),
              b.keys.iterator..moveNext(),
              b.values.iterator..moveNext(),
              depth,
              matching,
            );
          }
        }

        return false;
      }
    }

    return true;
  }

  /// Whether the entries from the current one of each iterator pair off, as many on both sides: those of b in an
  /// index by key, from which each entry of a takes one equal value.
  static bool _indexed(
    Iterator<Object?> keysA,
    Iterator<Object?> valuesA,
    Iterator<Object?> keysB,
    Iterator<Object?> valuesB,
    int depth,
    Set<_Pair>? matching,
  ) {
    // The key comparison of the side-by-side walk. A map with a comparison of its own may hold several keys that are
    // equal under it; their values share a bucket.
    final index = HashMap<Object?, Object>(equals: _scalars, hashCode: _scalarHash);
    do {
      final key = keysB.current;
      final value = valuesB.current;
      final existing = index[key];
      if (existing == null) {
        index[key] = value ?? _nullValue;
      } else if (existing is _Bucket) {
        existing.values.add(value);
      } else {
        index[key] = _Bucket([
          identical(existing, _nullValue) ? null : existing,
          value,
        ]);
      }
    } while (keysB.moveNext() && valuesB.moveNext());

    do {
      final key = keysA.current;
      final match = index.remove(key);
      if (match == null) {
        return false;
      }

      if (match is _Bucket) {
        if (!match.removeMatch(valuesA.current, depth, matching)) {
          return false;
        }

        if (match.values.isNotEmpty) {
          index[key] = match;
        }
      } else if (!_equals(valuesA.current, identical(match, _nullValue) ? null : match, depth, matching)) {
        return false;
      }
    } while (keysA.moveNext() && valuesA.moveNext());

    return true;
  }

  /// Two sets are equal when their items pair off, one to one. As with maps, the lookup of a set follows its own
  /// comparison, so it is never used: the sets are walked side by side, and [_counted] gets the items from the first
  /// that differ.
  static bool _sets(Set<Object?> a, Set<Object?> b, int depth, Set<_Pair>? matching) {
    if (a.length != b.length) {
      return false;
    }

    final itemsA = a.iterator;
    final itemsB = b.iterator;
    while (itemsA.moveNext() && itemsB.moveNext()) {
      if (!_equals(itemsA.current, itemsB.current, depth, matching)) {
        return _counted(itemsA, itemsB, depth, matching);
      }
    }

    return true;
  }

  /// Whether the items from the current one of each iterator pair off, as many on both sides: those of b counted in
  /// an index under this equality, from which each item of a takes one. Equal items can stand in for each other, so
  /// a count is enough.
  ///
  /// The two current items were found to differ, and are not compared again: in sets nested within each other, each
  /// level would compare everything below it twice, which doubles the work at every level.
  static bool _counted(Iterator<Object?> itemsA, Iterator<Object?> itemsB, int depth, Set<_Pair>? matching) {
    final differentA = itemsA.current;
    final differentB = itemsB.current;
    bool equal(Object? x, Object? y) {
      if ((identical(x, differentA) && identical(y, differentB)) ||
          (identical(x, differentB) && identical(y, differentA))) {
        return false;
      }

      return _equals(x, y, depth, matching);
    }

    // One lookup per item: a lookup compares the item with those of its hash, and in sets nested within each other a
    // second one would double the work at every level too.
    final counts = HashMap<Object?, _Count>(equals: equal, hashCode: hash);
    do {
      counts.putIfAbsent(itemsB.current, _Count.new).value++;
    } while (itemsB.moveNext());

    do {
      final count = counts[itemsA.current];
      if (count == null || count.value == 0) {
        return false;
      }

      count.value--;
    } while (itemsA.moveNext());

    return true;
  }

  /// The comparison of collections deeper than [_stackDepth], with the pairs still to compare on a list instead of
  /// the call stack. A pair of collections that the worklist met before is not compared again: it is equal unless
  /// another pair shows otherwise, and then the answer is false anyway. So a collection that contains itself ends.
  ///
  /// Lists, and maps whose keys are unique, add their items to the list, in any key order. Maps with keys that are
  /// equal to each other, such as identity maps, and sets are matched as above, with their pair in [matching] while
  /// they are, so that meeting it again within ends.
  static bool _worklist(Object a, Object b, Set<_Pair>? matching) {
    final within = matching ?? HashSet<_Pair>();
    final seen = HashSet<_Pair>();
    final pending = <Object?>[a, b];
    while (pending.isNotEmpty) {
      final y = pending.removeLast();
      final x = pending.removeLast();
      if (identical(x, y)) {
        continue;
      }

      if (x is List<Object?>) {
        if (y is! List<Object?> || x.length != y.length) {
          return false;
        }

        if (seen.add(_Pair(x, y))) {
          for (var i = x.length - 1; i >= 0; i--) {
            pending
              ..add(x[i])
              ..add(y[i]);
          }
        }
      } else if (x is Map<Object?, Object?>) {
        if (y is! Map<Object?, Object?> || x.length != y.length) {
          return false;
        }

        if (seen.add(_Pair(x, y)) && !(_paired(x, y, pending) ?? _matched(x, y, within))) {
          return false;
        }
      } else if (x is Set<Object?>) {
        if (y is! Set<Object?> || x.length != y.length) {
          return false;
        }

        if (seen.add(_Pair(x, y)) && !_matched(x, y, within)) {
          return false;
        }
      } else if (!_scalars(x, y)) {
        return false;
      }
    }

    return true;
  }

  /// Adds the values of [a] and [b] that pair off to [pending] when the keys of b are unique: each entry of a can then
  /// only pair with the one of b with an equal key. Null when they are not, and nothing is added: the entries must be
  /// matched. False when an entry of a has no such partner, so that the maps differ.
  ///
  /// Whatever the order of the keys, nothing here recurses, so maps nested deeper than the call stack goes do not
  /// overflow it, also on the web, where it is shallow.
  static bool? _paired(Map<Object?, Object?> a, Map<Object?, Object?> b, List<Object?> pending) {
    // Maps in the same order pair off without an index.
    final keysA = a.keys.iterator;
    final keysB = b.keys.iterator;
    var ordered = true;
    while (keysA.moveNext() && keysB.moveNext()) {
      if (!_scalars(keysA.current, keysB.current)) {
        ordered = false;
        break;
      }
    }

    final valuesA = a.values.toList(growable: false);
    final List<Object?> valuesB;
    if (ordered) {
      // Unique keys in a make those of b unique too, as they are equal one by one.
      final unique = HashSet<Object?>(equals: _scalars, hashCode: _scalarHash)..addAll(a.keys);
      if (unique.length != a.length) {
        return null;
      }

      valuesB = b.values.toList(growable: false);
    } else {
      final index = HashMap<Object?, Object?>(equals: _scalars, hashCode: _scalarHash);
      final keys = b.keys.iterator;
      final values = b.values.iterator;
      while (keys.moveNext() && values.moveNext()) {
        index[keys.current] = values.current;
      }

      if (index.length != b.length) {
        return null;
      }

      // Each key of b pairs once. Keys of a that are equal to each other cannot both pair with unique keys of b.
      valuesB = List<Object?>.filled(valuesA.length, null);
      var i = 0;
      for (final key in a.keys) {
        if (!index.containsKey(key)) {
          return false;
        }

        valuesB[i++] = index.remove(key);
      }
    }

    for (var i = valuesA.length - 1; i >= 0; i--) {
      pending
        ..add(valuesA[i])
        ..add(valuesB[i]);
    }

    return true;
  }

  /// Matches the entries of two maps or the items of two sets, with their pair in [within] while it does. A pair that
  /// is there already is being matched further up, and is taken as equal: if it is not, that match says so.
  static bool _matched(Object a, Object b, Set<_Pair> within) {
    final pair = _Pair(a, b);
    if (!within.add(pair)) {
      return true;
    }

    final result = a is Map<Object?, Object?>
        ? _maps(a, b as Map<Object?, Object?>, _stackDepth, within)
        : _sets(a as Set<Object?>, b as Set<Object?>, _stackDepth, within);
    within.remove(pair);
    return result;
  }
}

/// The values of the keys of one map that are equal to each other.
final class _Bucket {
  final List<Object?> values;

  _Bucket(this.values);

  bool removeMatch(Object? target, int depth, Set<_Pair>? matching) {
    for (var i = 0; i < values.length; i++) {
      if (DeepEquality._equals(target, values[i], depth, matching)) {
        final last = values.removeLast();
        if (i < values.length) {
          values[i] = last;
        }

        return true;
      }
    }

    return false;
  }
}

/// How many items of a set that are equal to each other are still unpaired.
final class _Count {
  int value = 0;
}

/// Two collections compared with each other, told apart from other pairs by identity.
final class _Pair {
  final Object a;
  final Object b;

  _Pair(
    this.a,
    this.b,
  );

  @override
  bool operator ==(Object other) => other is _Pair && identical(other.a, a) && identical(other.b, b);

  @override
  int get hashCode => Object.hash(identityHashCode(a), identityHashCode(b));
}
