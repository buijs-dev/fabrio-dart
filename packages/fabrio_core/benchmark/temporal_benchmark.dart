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

import 'package:fabrio_core/fabrio_core.dart';

/// The speed of the types of dates and times, and the check that a change did not make them slower.
///
/// Each case is measured twice on the same text: with the type of `fabrio_core` and with [DateTime] of the SDK, the
/// yardstick, reading or writing the closest text it has. Their ratio is compared with the budget of the case. A case
/// over its budget is measured again, twice, and fails only when it is over every time.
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
  stdout.writeln('${'case'.padRight(width)}  DateTime  fabrio_core  ratio  budget');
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
      '${'${measured.yardstick.round()} ns'.padLeft(8)}  '
      '${'${measured.subject.round()} ns'.padLeft(11)}  '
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
    ..writeln('Make it as fast as it was, or raise its budget in benchmark/temporal_benchmark.dart and say in the')
    ..writeln('commit what the change brings that is worth the time.');
  exitCode = 1;
}

/// Whether this runs as compiled code, which the budgets are for.
const _compiled = bool.fromEnvironment('dart.vm.product');

/// The calls that answered true: counting them keeps the calls from being compiled away.
var _sink = 0;

/// The texts that the cases read, four of each.
const _dates = ['2026-10-31', '1999-02-28', '2024-02-29', '0812-03-04'];
const _times = ['09:30:00', '23:59:59.999999999', '00:00:00.5', '12:15:30.123'];
const _offsets = ['+01:00', 'Z', '-05:30', '+13:45'];
const _zones = ['Europe/Amsterdam', 'UTC', 'Asia/Kolkata', 'Pacific/Chatham'];

List<_Case> _cases() {
  final local = [for (var i = 0; i < 4; i++) '${_dates[i]}T${_times[i]}'];
  final offset = [for (var i = 0; i < 4; i++) '${local[i]}${_offsets[i]}'];
  return [
    ..._readCases(local, offset),
    ..._valueCases(offset),
  ];
}

/// The cases that read text: the [local] and [offset] date-times are built from the texts above.
List<_Case> _readCases(List<String> local, List<String> offset) {
  final zoned = [for (var i = 0; i < 4; i++) '${offset[i]}[${_zones[i]}]'];
  final midnight = [for (final time in _times) '1970-01-01T$time'];
  return [
    _Case.read(
      name: 'read a date',
      budget: 0.02,
      texts: _dates,
      subject: (text) => LocalDate.tryParse(text) != null,
      yardstick: (text) => DateTime.tryParse(text) != null,
    ),
    _Case.read(
      name: 'read a time',
      budget: 0.03,
      texts: _times,
      subject: (text) => LocalTime.tryParse(text) != null,
      yardstick: (text) => DateTime.tryParse(text) != null,
      yardstickTexts: midnight,
    ),
    _Case.read(
      name: 'read a local date-time',
      budget: 0.03,
      texts: local,
      subject: (text) => LocalDateTime.tryParse(text) != null,
      yardstick: (text) => DateTime.tryParse(text) != null,
    ),
    _Case.read(
      name: 'read an offset date-time',
      budget: 0.06,
      texts: offset,
      subject: (text) => OffsetDateTime.tryParse(text) != null,
      yardstick: (text) => DateTime.tryParse(text) != null,
    ),
    _Case.read(
      name: 'read a zoned date-time',
      budget: 0.10,
      texts: zoned,
      subject: (text) => ZonedDateTime.tryParse(text) != null,
      yardstick: (text) => DateTime.tryParse(text) != null,
      yardstickTexts: offset,
    ),
    _Case.read(
      name: 'read a period',
      budget: 0.03,
      texts: const ['P1Y2M10D', 'P3M', '-P1Y', 'P-1Y-2M-3D'],
      subject: (text) => Period.tryParse(text) != null,
      yardstick: (text) => DateTime.tryParse(text) != null,
      yardstickTexts: _dates,
    ),
    _Case.read(
      name: 'reject a date-time that is no offset date-time',
      budget: 0.02,
      texts: local,
      subject: (text) => OffsetDateTime.tryParse(text) == null,
      yardstick: (text) => DateTime.tryParse(text) != null,
    ),
  ];
}

/// The cases that write or compare the values of the [offset] date-times.
List<_Case> _valueCases(List<String> offset) {
  final parsedOffsets = [for (final text in offset) OffsetDateTime.parse(text)];
  final parsedDateTimes = [for (final text in offset) DateTime.parse(text)];
  return [
    _Case.of(
      name: 'write an offset date-time',
      budget: 0.17,
      values: parsedOffsets,
      subject: (value) => value.toString().isNotEmpty,
      yardstick: parsedDateTimes,
      measure: (value) => value.toIso8601String().isNotEmpty,
    ),
    _Case.of(
      name: 'compare offset date-times',
      budget: 2.35,
      values: parsedOffsets,
      subject: (value) => value.compareTo(parsedOffsets[0]) <= 0,
      yardstick: parsedDateTimes,
      measure: (value) => value.compareTo(parsedDateTimes[0]) <= 0,
    ),
  ];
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
double _nanoseconds(bool Function(int i) run) {
  final watch = Stopwatch()..start();
  var calls = 0;
  while (watch.elapsedMilliseconds < 80) {
    for (var i = 0; i < 200; i++) {
      if (run(i)) {
        _sink++;
      }
    }
    calls += 200;
  }

  return watch.elapsedMicroseconds * 1000 / calls;
}

/// One thing to measure, with `fabrio_core` and with the yardstick. Each call takes the next of four values, so that
/// no call can be compiled into a constant.
final class _Case {
  final String name;

  /// The most that the time of [subject] may be, as a multiple of the time of [yardstick].
  final double budget;
  final bool Function(int i) subject;
  final bool Function(int i) yardstick;

  _Case({
    required this.name,
    required this.budget,
    required this.subject,
    required this.yardstick,
  });

  /// Reads [texts] with [subject], and [yardstickTexts], or else [texts], with [yardstick].
  factory _Case.read({
    required String name,
    required double budget,
    required List<String> texts,
    required bool Function(String text) subject,
    required bool Function(String text) yardstick,
    List<String>? yardstickTexts,
  }) {
    final other = yardstickTexts ?? texts;
    return _Case(
      name: name,
      budget: budget,
      subject: (i) => subject(texts[i & 3]),
      yardstick: (i) => yardstick(other[i & 3]),
    );
  }

  /// Runs [subject] on [values], and [measure] on the [DateTime]s of [yardstick].
  static _Case of<T>({
    required String name,
    required double budget,
    required List<T> values,
    required bool Function(T value) subject,
    required List<DateTime> yardstick,
    required bool Function(DateTime value) measure,
  }) => _Case(
    name: name,
    budget: budget,
    subject: (i) => subject(values[i & 3]),
    yardstick: (i) => measure(yardstick[i & 3]),
  );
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
