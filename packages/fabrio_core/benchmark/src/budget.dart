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

/// Runs [cases], writes a line with the times of each, and checks each against its budget.
///
/// Each case is measured twice on the same values: with the code of `fabrio_core` and with the yardstick. A time says
/// more about the machine than about the code, so what is checked is the speed: the time of the yardstick divided by
/// that of the code, 2.00 for twice as fast. A case below its budget is measured again, twice, and counts as below
/// only when it is below every time.
///
/// Below its budget a case gives a warning, which on GitHub is an annotation of the run: the build goes on, as the
/// speed differs between machines and runs. Below half its budget it is no noise but slower code, and fails the build.
/// Whoever made it slower then chooses: make it as fast as it was, or lower the budget of the case and say in the
/// commit what the change brings that is worth the time.
///
/// A budget is the speed on the slowest runner of CI (Linux, macOS and Windows), divided by 1.5 for what differs
/// between runs; raise it when a change makes a case faster, or the next change can spend the gain unseen.
///
/// The budgets hold for compiled code, as an app runs it (`tool/ci.sh`): started with `dart run` this only reports.
/// [file] names the benchmark in the messages; [subject] and [yardstick] head the columns of the times.
void runBudgets({
  required String file,
  required String subject,
  required String yardstick,
  required List<BudgetCase> cases,
}) {
  final width = cases.map((c) => c.name.length).reduce(max);
  stdout.writeln('${'case'.padRight(width)}  ${yardstick.padLeft(9)}  ${subject.padLeft(12)}  speed  budget');
  final below = <String>[];
  final failed = <String>[];
  for (final c in cases) {
    final measured = _measureAgain(c);
    final verdict = measured.speed < c.budget / 2
        ? '  SLOWER'
        : measured.speed < c.budget
        ? '  below budget'
        : '';
    if (verdict.isNotEmpty) {
      (measured.speed < c.budget / 2 ? failed : below).add(c.name);
    }

    stdout.writeln(
      '${c.name.padRight(width)}  '
      '${'${measured.yardstick.round()} ns'.padLeft(9)}  '
      '${'${measured.subject.round()} ns'.padLeft(12)}  '
      '${measured.speed.toStringAsFixed(2).padLeft(5)}  '
      '${c.budget.toStringAsFixed(2).padLeft(6)}$verdict',
    );
  }

  if (_sink == 0) {
    throw StateError('Nothing was measured');
  }

  _report(file, below, failed);
}

/// Whether this runs as compiled code, which the budgets are for.
const _compiled = bool.fromEnvironment('dart.vm.product');

/// Whether this runs in GitHub Actions, which shows a line starting with `::warning` or `::error` as an annotation.
final _github = Platform.environment['GITHUB_ACTIONS'] == 'true';

/// The calls that answered true: counting them keeps the calls from being compiled away.
var _sink = 0;

/// The warnings for the cases [below] their budget, and the failure for those that [failed], below half of it.
void _report(String file, List<String> below, List<String> failed) {
  if (below.isEmpty && failed.isEmpty) {
    return;
  }

  if (!_compiled) {
    stdout.writeln('Not compiled, so the budgets do not hold: run tool/ci.sh to check them.');
    return;
  }

  if (below.isNotEmpty) {
    _annotate('warning', file, 'Below its budget, likely noise of the machine: ${below.join('; ')}.');
  }

  if (failed.isNotEmpty) {
    _annotate(
      'error',
      file,
      'Below half its budget: ${failed.join('; ')}. Make it as fast as it was, or lower its budget in $file and say in '
          'the commit what the change brings that is worth the time.',
    );
    exitCode = 1;
  }
}

/// Writes [message] to stderr, and on GitHub as an annotation of [level] on [file].
void _annotate(String level, String file, String message) {
  stderr.writeln(_github ? '::$level file=packages/fabrio_core/$file,title=Benchmark::$message' : message);
}

/// The measurement of [c], and when it is below its budget the best of it and two more.
_Measured _measureAgain(BudgetCase c) {
  var measured = _measure(c);
  for (var again = 0; again < 2 && measured.speed < c.budget; again++) {
    final next = _measure(c);
    if (next.speed > measured.speed) {
      measured = next;
    }
  }

  return measured;
}

/// The fastest of six times of each, taken in turns so that what the machine does besides weighs on both alike.
_Measured _measure(BudgetCase c) {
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

/// One thing to measure, with `fabrio_core` and with the yardstick. A case that has more than one value to measure
/// takes the next with each call, from [i], so that no call can be compiled into a constant.
final class BudgetCase {
  final String name;

  /// The least that the speed of [subject] may be: the time of [yardstick] divided by that of [subject].
  final double budget;
  final bool Function(int i) subject;
  final bool Function(int i) yardstick;

  BudgetCase({
    required this.name,
    required this.budget,
    required this.subject,
    required this.yardstick,
  });
}

/// The times of one case, in nanoseconds per call.
final class _Measured {
  final double subject;
  final double yardstick;

  _Measured({
    required this.subject,
    required this.yardstick,
  });

  /// How many times as fast as the yardstick the subject is.
  double get speed => yardstick / subject;
}
