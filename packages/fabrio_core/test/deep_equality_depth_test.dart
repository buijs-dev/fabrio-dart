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

import 'package:fabrio_core/src/equality.dart';
import 'package:test/test.dart';

import 'deep_equality_matchers.dart';

// Values deeper than the call stack, and collections that contain themselves: what the worklist does. Their values
// are left out of a reason: they are too deep to write.
void main() {
  group('DeepEquality depth', () {
    test('values nested deeper than the call stack goes compare and hash', () {
      const depth = 100000;
      for (final (maps, both) in [(false, false), (true, false), (false, true)]) {
        final value = _nested(depth, 1, maps: maps, both: both);
        expectDeepEqualities([
          (value, _nested(depth, 1.0, maps: maps, both: both), true),
          (value, _nested(depth, 2, maps: maps, both: both), false),
          (value, _nested(depth + 1, 1, maps: maps, both: both), false),
        ], describe: false);
      }
    });

    test('deep maps in another key order and deep sets compare, also on the web, where the call stack is shallow', () {
      const depth = 1000;
      Object? reordered(Object? bottom) {
        var value = bottom;
        for (var i = 0; i < depth; i++) {
          value = <String, Object?>{'b': i, 'a': value};
        }

        return value;
      }

      Object? sets(Object? bottom) {
        var value = bottom;
        for (var i = 0; i < depth; i++) {
          value = <Object?>{i, value};
        }

        return value;
      }

      expectDeepEqualities([
        (_nested(depth, 1, maps: true), reordered(1.0), true),
        (_nested(depth, 1, maps: true), reordered(2), false),
        (sets(1), sets(1.0), true),
        (sets(1), sets(2), false),
      ], describe: false);
    });

    test('a collection that contains itself equals a value that unfolds to the same, however deep one looks', () {
      final a = <Object?>[];
      a.add(a);
      final b = <Object?>[];
      b.add(b);
      final c = <Object?>[];
      c.add([c]);
      final d = <Object?>[];
      final e = <Object?>[d];
      d.add(e);
      final one = <Object?>[1];
      one.add(one);
      final two = <Object?>[1];
      two.add(two);
      final other = <Object?>[2];
      other.add(other);

      expectDeepEqualities([
        (a, a, true),
        (a, b, true),
        (a, c, true),
        (a, d, true),
        (one, two, true),
        (one, other, false),
        (one, a, false),
      ], describe: false);
    });

    test('maps and sets that contain themselves end too, in any order', () {
      final m = <String, Object?>{'x': 1};
      m['self'] = m;
      final n = <String, Object?>{};
      n['self'] = n;
      n['x'] = 1;
      final o = <String, Object?>{};
      o['self'] = o;
      o['x'] = 2;

      final s = <Object?>{1};
      s.add(s);
      final t = <Object?>{};
      t.add(t);
      t.add(1);
      final u = <Object?>{2};
      u.add(u);

      final mixed = <String, Object?>{};
      mixed['list'] = [
        <Object?>{mixed},
      ];
      final mixedToo = <String, Object?>{};
      mixedToo['list'] = [
        <Object?>{mixedToo},
      ];

      expectDeepEqualities([
        (m, n, true),
        (m, o, false),
        (s, t, true),
        (s, u, false),
        (mixed, mixedToo, true),
      ], describe: false);
    });

    test('a hash set finds a value that contains itself', () {
      final a = <Object?>[];
      a.add(a);
      final b = <Object?>[];
      b.add([b]);
      final set = HashSet<Object?>(equals: DeepEquality.equals, hashCode: DeepEquality.hash)..add(a);
      expect(set.contains(b), isTrue);
    });
  });
}

/// [bottom] in [depth] lists, or in maps when [maps], or in both by turns when [both].
Object? _nested(int depth, Object? bottom, {bool maps = false, bool both = false}) {
  var value = bottom;
  for (var i = 0; i < depth; i++) {
    value = (both ? i.isEven : maps) ? <String, Object?>{'a': value, 'b': i} : <Object?>[i, value];
  }

  return value;
}
