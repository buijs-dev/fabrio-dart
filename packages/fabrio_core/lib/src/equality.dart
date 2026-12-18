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

/// Structural equality of the values that generated models hold: lists, JSON objects and what is in them. Generated
/// `==` and `hashCode` call it.
///
/// A [List] equals a list with equal items in the same order, and a [Map] equals a map with equal entries in any
/// order; their classes and type arguments do not count. Any other value, a [Set] among them, uses its own `==` and
/// `hashCode`, with two exceptions that keep the equality reflexive and transitive, and [hash] in agreement with it:
///
/// - NaN equals NaN, so a value that holds one equals its copy, as it equals itself;
/// - an `int` equals a `double` only when they are exactly the same number: beyond 2^53 the `==` of the VM rounds
///   the int first.
///
/// Map keys compare as such values, not recursively, whatever key comparison a map has of its own. The values inside
/// must have a lawful `==` and `hashCode`, and nothing may change during a comparison. Collections that contain
/// themselves are not supported: they overflow the stack.
abstract final class DeepEquality {
  /// Whether an int is a double, as in JavaScript: there `==` of the two is exact.
  static const _intsAreDoubles = identical(0, 0.0);

  /// 2^63, which `toInt` turns into the largest int: one less.
  static const _twoTo63 = 9223372036854775808.0;

  /// The hash of every NaN: the VM hashes a NaN by its bits, and those differ.
  static const _nanHash = 0x7ff80000;

  /// Where the hash of a list and of a map start, so that an empty list, an empty map and null differ.
  static const _listSeed = 0x2f1b;
  static const _mapSeed = 0x51ed;

  /// Keeps a hash a small integer, on the web too.
  static const _hashMask = 0x1fffffff;

  // A const Object() would be identical to a caller's const Object() map value.
  static final _nullValue = Object();

  /// Whether [a] and [b] are structurally equal, matching [hash] for use in hash-based collections.
  static bool equals(Object? a, Object? b) {
    // Sound because the equality is reflexive, NaN included.
    if (identical(a, b)) {
      return true;
    }

    if (a is List<Object?>) {
      return b is List<Object?> && _lists(a, b);
    }

    if (a is Map<Object?, Object?>) {
      return b is Map<Object?, Object?> && _maps(a, b);
    }

    return _scalars(a, b);
  }

  /// A structural hash code for [value] that agrees with [equals].
  static int hash(Object? value) {
    if (value is List<Object?>) {
      // In order, as list equality is.
      var result = _listSeed;
      final length = value.length;
      for (var i = 0; i < length; i++) {
        result = _combine(result, hash(value[i]));
      }

      return _finish(result);
    }

    if (value is Map<Object?, Object?>) {
      if (value.isEmpty) {
        return _finish(_combine(_mapSeed, 0));
      }

      // Without order, as map equality is: a sum of the hashes of the entries.
      var sum = 0;
      final keys = value.keys.iterator;
      final values = value.values.iterator;
      while (keys.moveNext() && values.moveNext()) {
        final entry = _combine(_combine(_mapSeed, _scalarHash(keys.current)), hash(values.current));
        sum = _hashMask & (sum + _finish(entry));
      }

      return _finish(_combine(_mapSeed, sum));
    }

    return _scalarHash(value);
  }

  /// The equality of two values that are not both lists or both maps, and of two map keys.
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

    return a is double && b is double && a.isNaN && b.isNaN;
  }

  /// Whether [i] is exactly [d], given that they are `==`: that rounds the int to a double first.
  static bool _exact(int i, double d) => d != _twoTo63 && d.toInt() == i;

  /// The hash that agrees with [_scalars].
  static int _scalarHash(Object? value) => value is double && value.isNaN ? _nanHash : value.hashCode;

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

  static bool _lists(List<Object?> a, List<Object?> b) {
    final length = a.length;
    if (length != b.length) {
      return false;
    }

    for (var i = 0; i < length; i++) {
      if (!equals(a[i], b[i])) {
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
  static bool _maps(Map<Object?, Object?> a, Map<Object?, Object?> b) {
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
        return _indexed(keysA, valuesA, keysB, valuesB);
      }

      if (!equals(valuesA.current, valuesB.current)) {
        // The entry of b can only pair with a later entry of a that has an equal key. A map with unique keys has
        // none; a map with a key comparison of its own, such as an identity map, may.
        while (keysA.moveNext()) {
          if (_scalars(keysA.current, keyB)) {
            return _indexed(
              a.keys.iterator..moveNext(),
              a.values.iterator..moveNext(),
              b.keys.iterator..moveNext(),
              b.values.iterator..moveNext(),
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
        if (!match.removeMatch(valuesA.current)) {
          return false;
        }

        if (match.values.isNotEmpty) {
          index[key] = match;
        }
      } else if (!equals(valuesA.current, identical(match, _nullValue) ? null : match)) {
        return false;
      }
    } while (keysA.moveNext() && valuesA.moveNext());

    return true;
  }
}

/// The values of the keys of one map that are equal to each other.
final class _Bucket {
  final List<Object?> values;

  _Bucket(this.values);

  bool removeMatch(Object? target) {
    for (var i = 0; i < values.length; i++) {
      if (DeepEquality.equals(target, values[i])) {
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
