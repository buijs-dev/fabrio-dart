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

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:fabrio_core/fabrio_core.dart';

import 'src/lookup_equality.dart';

/// The speed of [DeepEquality], and the check that a change did not make it slower.
///
/// A time says more about the machine than about the code, so each case is measured twice on the same values: with
/// [DeepEquality] and with [LookupEquality], the yardstick. Their ratio is compared with the budget of the case. A
/// case over its budget is measured again, twice, and fails only when it is over every time.
///
/// `tool/ci.sh` compiles and runs this file, so a case over its budget fails the build. Whoever made it slower then
/// chooses: make it as fast as it was, or raise the budget of the case here and say in the commit what the change
/// brings that is worth the time. A budget is the ratio that was measured, with a quarter on top for what differs
/// between machines and runs; lower it when a change makes a case faster, or the next change can spend the gain
/// unseen.
///
/// The budgets hold for compiled code, as an app runs it: started with `dart run` this only reports.
void main() {
  final cases = _cases();
  final width = cases.map((c) => c.name.length).reduce(max);
  stdout.writeln('${'case'.padRight(width)}  yardstick  DeepEquality  ratio  budget');
  final slower = <String>[];
  for (final c in cases) {
    var measured = _measure(c);
    for (var again = 0; again < 2 && measured.ratio > c.budget; again++) {
      final next = _measure(c);
      if (next.ratio < measured.ratio) {
        measured = next;
      }
    }

    final over = measured.ratio > c.budget;
    if (over) {
      slower.add(c.name);
    }
    stdout.writeln(
      '${c.name.padRight(width)}  '
      '${'${measured.yardstick.round()} ns'.padLeft(9)}  '
      '${'${measured.subject.round()} ns'.padLeft(12)}  '
      '${measured.ratio.toStringAsFixed(2).padLeft(5)}  '
      '${c.budget.toStringAsFixed(2).padLeft(6)}${over ? '  SLOWER' : ''}',
    );
  }

  if (_sink == 0) {
    throw StateError('Nothing was measured');
  }

  if (slower.isEmpty) {
    return;
  }

  if (!_compiled) {
    stdout.writeln('Not compiled, so the budgets do not hold: run tool/ci.sh to check them.');
    return;
  }

  stderr
    ..writeln('Slower than its budget: ${slower.join('; ')}.')
    ..writeln('Make it as fast as it was, or raise its budget in benchmark/equality_benchmark.dart and say in the')
    ..writeln('commit what the change brings that is worth the time.');
  exitCode = 1;
}

/// Whether this runs as compiled code, which the budgets are for.
const _compiled = bool.fromEnvironment('dart.vm.product');

/// The calls that answered true: counting them keeps the calls from being compiled away.
var _sink = 0;

List<_Case> _cases() {
  final object = _object(1);
  final ints = List<int>.generate(1000, (i) => i);
  final bytes = Uint8List.fromList(List.generate(1000, (i) => i & 255));
  final objects = [for (var i = 0; i < 50; i++) _object(i)];
  return [
    _Case.equals(name: 'object, equal, same key order', budget: 1.25, a: object, b: _object(1)),
    _Case.equals(name: 'object, equal, other key order', budget: 2.30, a: object, b: _object(1, reversed: true)),
    _Case.equals(
      name: 'object, last value differs',
      budget: 1.25,
      a: object,
      b: _object(1, createdAt: '2026-01-02T00:00:00Z'),
    ),
    _Case.equals(name: 'object, first value differs', budget: 4.50, a: object, b: _object(2)),
    _Case.equals(
      name: 'list of 50 objects, equal',
      budget: 1.25,
      a: objects,
      b: [for (var i = 0; i < 50; i++) _object(i)],
    ),
    _Case.equals(name: 'List<int> of 1000, equal', budget: 1.00, a: ints, b: List<int>.of(ints)),
    _Case.equals(name: 'Uint8List of 1000, equal', budget: 1.00, a: bytes, b: Uint8List.fromList(bytes)),
    _Case.equals(
      name: 'List<String> of 200, equal',
      budget: 1.25,
      a: List<String>.generate(200, (i) => 's$i'),
      b: List<String>.generate(200, (i) => 's$i'),
    ),
    _Case.hash(name: 'hash of the list of 50 objects', budget: 1.05, value: objects),
    _Case.hash(name: 'hash of the object', budget: 1.05, value: object),
    _Case.hash(name: 'hash of the List<int> of 1000', budget: 0.70, value: ints),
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

/// The fastest of six times of each, taken in turns so that what the machine does besides weighs on both alike.
_Measured _measure(_Case c) {
  var subject = double.infinity;
  var yardstick = double.infinity;
  for (var round = 0; round < 6; round++) {
    yardstick = min(yardstick, _nanoseconds(c.yardstick));
    subject = min(subject, _nanoseconds(c.subject));
  }

  return _Measured(
    subject: subject,
    yardstick: yardstick,
  );
}

/// The time of one call of [run], over the calls that fit in 80 milliseconds.
double _nanoseconds(bool Function() run) {
  final watch = Stopwatch()..start();
  var calls = 0;
  while (watch.elapsedMilliseconds < 80) {
    for (var i = 0; i < 200; i++) {
      if (run()) {
        _sink++;
      }
    }
    calls += 200;
  }

  return watch.elapsedMicroseconds * 1000 / calls;
}

/// One thing to measure, with [DeepEquality] and with the yardstick.
final class _Case {
  final String name;

  /// The most that the time of [subject] may be, as a multiple of the time of [yardstick].
  final double budget;
  final bool Function() subject;
  final bool Function() yardstick;

  _Case({
    required this.name,
    required this.budget,
    required this.subject,
    required this.yardstick,
  });

  /// Compares [a] with [b], with each.
  factory _Case.equals({
    required String name,
    required double budget,
    required Object? a,
    required Object? b,
  }) => _Case(
    name: name,
    budget: budget,
    subject: () => DeepEquality.equals(a, b),
    yardstick: () => LookupEquality.equals(a, b),
  );

  /// Hashes [value], with each.
  factory _Case.hash({
    required String name,
    required double budget,
    required Object? value,
  }) {
    bool subject() => DeepEquality.hash(value).isEven;
    bool yardstick() => LookupEquality.hash(value).isEven;
    return _Case(
      name: name,
      budget: budget,
      subject: subject,
      yardstick: yardstick,
    );
  }
}

/// The times of one case, in nanoseconds per call.
final class _Measured {
  final double subject;
  final double yardstick;

  _Measured({
    required this.subject,
    required this.yardstick,
  });

  double get ratio => subject / yardstick;
}
