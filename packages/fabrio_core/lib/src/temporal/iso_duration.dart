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

  // ASCII code units used during parsing.
  static const _hyphen = 0x2D; // '-'
  static const _dot = 0x2E; // '.'
  static const _zero = 0x30; // '0'
  static const _upperD = 0x44; // 'D'
  static const _upperH = 0x48; // 'H'
  static const _upperM = 0x4D; // 'M'
  static const _upperP = 0x50; // 'P'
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
    var whole = seconds + carry;
    var nanos = nanosecond - carry * _nanosPerSecond;
    if (whole > 0 && nanos < 0) {
      whole--;
      nanos += _nanosPerSecond;
    } else if (whole < 0 && nanos > 0) {
      whole++;
      nanos -= _nanosPerSecond;
    }

    if (!_fits(whole.abs(), nanos.abs())) {
      throw ArgumentError('Beyond ±9223372036.854775807 s: ${whole}s ${nanos}ns');
    }

    return IsoDuration._(whole, nanos);
  }

  /// The amount of [duration], to the microsecond.
  factory IsoDuration.fromDuration(Duration duration) {
    final micros = duration.inMicroseconds;
    final seconds = micros ~/ Duration.microsecondsPerSecond;
    return IsoDuration.ofSeconds(seconds, (micros - seconds * Duration.microsecondsPerSecond) * 1000);
  }

  /// Parses `PnDTnHnMnS`, each part optional but one, in this order, the seconds with a fraction of one to nine
  /// digits; with `-` in front of the whole, or of each part instead (K2.13). Null for other text, also for parts of
  /// both signs, years, months and weeks (K2.5), and an amount beyond ±9 223 372 036.854775807 s (K2.14).
  static IsoDuration? tryParse(String source) {
    final length = source.length;
    var i = 0;
    final negative = length > 0 && source.codeUnitAt(0) == _hyphen;
    if (negative) {
      i++;
    }

    if (i >= length || source.codeUnitAt(i) != _upperP) {
      return null;
    }

    i++;
    var total = 0;
    var nanos = 0;
    // The designators seen so far, 1 for D, 2 for T, 3 for H, 4 for M, 5 for S: each comes once, in this order.
    var last = 0;
    var parts = 0;
    // Whether a part has a `-`: then each has one, and the whole none.
    bool? partsNegative;
    while (i < length) {
      if (source.codeUnitAt(i) == _upperT) {
        if (last >= 2) {
          return null;
        }

        last = 2;
        i++;
        continue;
      }

      final minus = source.codeUnitAt(i) == _hyphen;
      if (minus) {
        i++;
      }

      if ((minus && negative) || (partsNegative != null && partsNegative != minus)) {
        return null;
      }

      partsNegative = minus;
      final start = i;
      var value = 0;
      while (i < length && _digit(source.codeUnitAt(i)) >= 0) {
        value = value * 10 + _digit(source.codeUnitAt(i));
        if (value > _maxSeconds) {
          return null;
        }

        i++;
      }

      if (i == start || i == length) {
        return null;
      }

      var fraction = -1;
      if (source.codeUnitAt(i) == _dot) {
        final point = i++;
        fraction = 0;
        var scale = _nanosPerSecond;
        while (i < length && _digit(source.codeUnitAt(i)) >= 0) {
          if (i - point > 9) {
            return null;
          }

          scale ~/= 10;
          fraction += _digit(source.codeUnitAt(i)) * scale;
          i++;
        }

        if (i == point + 1 || i == length) {
          return null;
        }
      }

      final (rank, unit) = switch (source.codeUnitAt(i)) {
        _upperD when last < 2 => (1, 86400),
        _upperH when last == 2 => (3, 3600),
        _upperM when last >= 2 => (4, 60),
        _upperS when last >= 2 => (5, 1),
        _ => (0, 0),
      };
      if (rank <= last || (fraction >= 0 && rank != 5)) {
        return null;
      }

      last = rank;
      parts++;
      if (value > (_maxSeconds - total) ~/ unit) {
        return null;
      }

      total += value * unit;
      if (fraction > 0) {
        nanos = fraction;
      }

      i++;
    }

    // A T is followed by a part.
    if (parts == 0 || last == 2 || !_fits(total, nanos)) {
      return null;
    }

    return negative || partsNegative == true ? IsoDuration._(-total, -nanos) : IsoDuration._(total, nanos);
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
  int get hashCode => seconds.hashCode ^ nanosecond;

  /// `PnDTnHnMnS` without the parts that are zero, the fraction without trailing zeros, `PT0S` for zero, and a
  /// negative amount as `-P…` (K2.13).
  @override
  String toString() {
    final whole = seconds.abs();
    final nanos = nanosecond.abs();
    final days = whole ~/ 86400;
    final hours = whole ~/ 3600 % 24;
    final minutes = whole ~/ 60 % 60;
    final rest = whole % 60;
    final buffer = StringBuffer(isNegative ? '-P' : 'P');
    if (days > 0) {
      buffer
        ..write(days)
        ..write('D');
    }

    if (hours == 0 && minutes == 0 && rest == 0 && nanos == 0) {
      if (days == 0) {
        buffer.write('T0S');
      }

      return buffer.toString();
    }

    buffer.write('T');
    if (hours > 0) {
      buffer
        ..write(hours)
        ..write('H');
    }

    if (minutes > 0) {
      buffer
        ..write(minutes)
        ..write('M');
    }

    if (rest > 0 || nanos > 0) {
      buffer.write(rest);
      if (nanos > 0) {
        var digits = nanos.toString().padLeft(9, '0');
        var end = digits.length;
        while (digits.codeUnitAt(end - 1) == _zero) {
          end--;
        }

        digits = digits.substring(0, end);
        buffer
          ..write('.')
          ..write(digits);
      }

      buffer.write('S');
    }

    return buffer.toString();
  }

  static bool _fits(int seconds, int nanos) =>
      seconds < _maxSeconds || (seconds == _maxSeconds && nanos <= _maxNanosecond);

  @pragma('vm:prefer-inline')
  static int _digit(int codeUnit) {
    final value = codeUnit - _zero;
    return value >= 0 && value <= 9 ? value : -1;
  }
}
