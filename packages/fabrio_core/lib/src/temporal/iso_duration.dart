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

import 'package:meta/meta.dart';

import 'temporal_amount_reader.dart';
import 'temporal_writer.dart';

/// An exact amount of time, the Dart type of the contract scalar `duration`: `P1DT2H30M`, an ISO 8601 duration of
/// days, hours, minutes and seconds only, a day being 86 400 s (K2.5), to the nanosecond (K2.14).
///
/// A [Duration] keeps microseconds; this keeps the seconds and the nanoseconds within the second, both with the sign of
/// the amount, up to ±9 223 372 036.854775807 s, the most that 64 bits of nanoseconds hold: some 292 years.
@immutable
final class IsoDuration implements Comparable<IsoDuration> {
  /// No time: `PT0S`.
  static const zero = IsoDuration._(0, 0);

  static const _nanosPerSecond = 1000000000;
  static const _maxSeconds = 9223372036;
  static const _maxNanosecond = 854775807;
  static const _secondsPerDay = 86400;

  // ASCII code units used during parsing.
  static const _upperD = 0x44; // 'D'
  static const _upperH = 0x48; // 'H'
  static const _upperM = 0x4D; // 'M'
  static const _upperS = 0x53; // 'S'
  static const _upperT = 0x54; // 'T'

  /// The whole seconds, with the sign of the amount.
  final int seconds;

  /// The nanoseconds beyond [seconds], with the sign of the amount: within ±999 999 999.
  final int nanosecond;

  const IsoDuration._(
    this.seconds,
    this.nanosecond,
  );

  /// [seconds] and [nanosecond] added up, each of either sign. Throws an [ArgumentError] beyond
  /// ±9 223 372 036.854775807 s (K2.14).
  factory IsoDuration.ofSeconds(
    int seconds, [
    int nanosecond = 0,
  ]) {
    // The carry is at most ±9 223 372 037 s: beyond twice the bound no carry brings the sum back, and the sum below
    // can no longer wrap around 64 bits.
    if (seconds < -2 * _maxSeconds - 1 || seconds > 2 * _maxSeconds + 1) {
      throw ArgumentError('Beyond ±9223372036.854775807 s: ${seconds}s ${nanosecond}ns');
    }

    final carry = nanosecond ~/ _nanosPerSecond;
    final sum = seconds + carry;
    final rest = nanosecond - carry * _nanosPerSecond;
    // Of opposite signs, one second moves to the nanoseconds, so that both have the sign of the seconds.
    final borrow = sum.sign * rest.sign < 0 ? sum.sign : 0;
    final whole = sum - borrow;
    final nanos = rest + borrow * _nanosPerSecond;

    if (!_fits(whole.abs(), nanos.abs())) {
      throw ArgumentError('Beyond ±9223372036.854775807 s: ${whole}s ${nanos}ns');
    }

    return IsoDuration._(whole, nanos);
  }

  /// The amount of [duration], to the microsecond. Throws an [ArgumentError] beyond ±9 223 372 036.854775807 s, some
  /// 106 751 days, which a [Duration] can be.
  factory IsoDuration.fromDuration(Duration duration) {
    final micros = duration.inMicroseconds;
    final seconds = micros ~/ Duration.microsecondsPerSecond;
    return IsoDuration.ofSeconds(seconds, (micros - seconds * Duration.microsecondsPerSecond) * 1000);
  }

  /// Parses `PnDTnHnMnS`, each part optional but one, in this order, the seconds with a fraction of one to nine
  /// digits; with `-` in front of the whole, or of each part instead (K2.13). Null for other text, also for parts of
  /// both signs, years, months and weeks (K2.5), and an amount beyond ±9 223 372 036.854775807 s (K2.14).
  static IsoDuration? tryParse(String source) {
    final reader = TemporalAmountReader.start(source, _maxSeconds);
    final days = reader.take(_upperD);
    final time = reader.skip(_upperT) ? _readTime(reader) : 0;
    // Each number is at most 9 223 372 036, so the sum stays far below 2^53, also on the web.
    final total = days * _secondsPerDay + time;
    final nanos = reader.nanosecond;
    if (!reader.finish() || !_fits(total, nanos)) {
      return null;
    }

    return IsoDuration._(reader.signed(total), reader.signed(nanos));
  }

  /// Throws a [FormatException] for text that [tryParse] does not read.
  static IsoDuration parse(String source) =>
      tryParse(source) ?? (throw FormatException('Invalid duration, expected PnDTnHnMnS', source));

  bool get isNegative => seconds < 0 || nanosecond < 0;

  /// The amount as a [Duration]: the nanoseconds within the microsecond are left out.
  Duration toDuration() => Duration(seconds: seconds, microseconds: nanosecond ~/ 1000);

  /// By the amount: [seconds] and [nanosecond] have one sign.
  @override
  int compareTo(IsoDuration other) =>
      seconds != other.seconds ? seconds.compareTo(other.seconds) : nanosecond.compareTo(other.nanosecond);

  @override
  bool operator ==(Object other) => other is IsoDuration && other.seconds == seconds && other.nanosecond == nanosecond;

  @override
  int get hashCode => Object.hash(seconds, nanosecond);

  /// `PnDTnHnMnS` without the parts that are zero, the fraction without trailing zeros, `PT0S` for zero, and a
  /// negative amount as `-P…` (K2.13).
  @override
  String toString() => TemporalWriter.formatDuration(seconds.abs(), nanosecond.abs(), isNegative);

  /// The seconds of the hours, minutes and seconds after the `T`.
  static int _readTime(TemporalAmountReader reader) =>
      reader.take(_upperH) * 3600 + reader.take(_upperM) * 60 + reader.takeFractional(_upperS);

  static bool _fits(int seconds, int nanos) =>
      seconds < _maxSeconds || (seconds == _maxSeconds && nanos <= _maxNanosecond);
}
