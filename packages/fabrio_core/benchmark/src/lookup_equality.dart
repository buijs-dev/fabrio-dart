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

/// The yardstick of the benchmark: the first `DeepEquality`, which looks every key of one map up in the other.
///
/// It is as fast as comparing gets, and wrong where the equality of the runtime is right: for NaN, for an int and a
/// double beyond 2^53, and for maps with a key comparison of their own. A benchmark divides the time of the runtime by
/// the time of this code on the same values, which takes the speed of the machine out of the number.
///
/// Leave it as it is: a faster or slower yardstick moves every budget.
abstract final class LookupEquality {
  static bool equals(Object? a, Object? b) {
    if (identical(a, b)) {
      return true;
    }

    return switch ((a, b)) {
      (final List<Object?> x, final List<Object?> y) => _lists(x, y),
      (final Map<Object?, Object?> x, final Map<Object?, Object?> y) => _maps(x, y),
      _ => a == b,
    };
  }

  static int hash(Object? value) => switch (value) {
    final List<Object?> list => Object.hashAll(list.map(hash)),
    final Map<Object?, Object?> map => Object.hashAllUnordered(
      map.entries.map((entry) => Object.hash(entry.key, hash(entry.value))),
    ),
    _ => value.hashCode,
  };

  static bool _lists(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) {
      return false;
    }

    for (var i = 0; i < a.length; i++) {
      if (!equals(a[i], b[i])) {
        return false;
      }
    }

    return true;
  }

  static bool _maps(Map<Object?, Object?> a, Map<Object?, Object?> b) {
    if (a.length != b.length) {
      return false;
    }

    for (final key in a.keys) {
      if (!b.containsKey(key) || !equals(a[key], b[key])) {
        return false;
      }
    }

    return true;
  }
}
