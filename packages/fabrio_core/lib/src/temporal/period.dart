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

import 'dart:math';

import 'package:meta/meta.dart';

import 'temporal_amount_reader.dart';

/// A calendar amount of years, months and days, the Dart type of the contract scalar `period`: `P1Y2M10D`, an ISO
/// 8601 duration without a time (K2.5).
///
/// Its parts stay as they are written: `P1Y` and `P12M` differ, and so do `P1M` and `P30D`, which is why a period
/// has no order. Weeks are read as seven days each, and all parts have one sign (K2.14).
@immutable
final class Period {
  /// No time: `P0D`.
  static const zero = Period._(0, 0, 0);

  // The largest part: 2^31 - 1, which a 32-bit integer holds.
  static const _maxPart = 0x7FFFFFFF;

  // ASCII code units used during parsing.
  static const _upperD = 0x44; // 'D'
  static const _upperM = 0x4D; // 'M'
  static const _upperW = 0x57; // 'W'
  static const _upperY = 0x59; // 'Y'

  final int years;
  final int months;
  final int days;

  const Period._(
    this.years,
    this.months,
    this.days,
  );

  /// Throws an [ArgumentError] for parts of both signs, and for a part beyond 2^31 - 1 (K2.14).
  factory Period({
    int years = 0,
    int months = 0,
    int days = 0,
  }) {
    final lowest = min(years, min(months, days));
    final highest = max(years, max(months, days));
    if (lowest < 0 && highest > 0) {
      throw ArgumentError('Parts of both signs: ${years}Y ${months}M ${days}D');
    }

    // Not abs(): the smallest int has no positive counterpart, and its abs() is itself.
    if (lowest < -_maxPart || highest > _maxPart) {
      throw ArgumentError('A part beyond 2^31 - 1: ${years}Y ${months}M ${days}D');
    }

    return Period._(years, months, days);
  }

  /// Parses `PnYnMnWnD`, each part optional but one, in this order, weeks being seven days each; with `-` in front of
  /// the whole, or of each part instead (K2.13). Null for other text, also for parts of both signs and a time (K2.5),
  /// and for a part beyond 2^31 - 1, weeks and days together too (K2.14).
  static Period? tryParse(String source) {
    final reader = TemporalAmountReader.start(source, _maxPart);
    final years = reader.take(_upperY);
    final months = reader.take(_upperM);
    final days = reader.take(_upperW) * 7 + reader.take(_upperD);
    if (!reader.finish() || days > _maxPart) {
      return null;
    }

    return Period._(reader.signed(years), reader.signed(months), reader.signed(days));
  }

  /// Throws a [FormatException] for text that [tryParse] does not read.
  static Period parse(String source) =>
      tryParse(source) ?? (throw FormatException('Invalid period, expected PnYnMnD', source));

  @override
  bool operator ==(Object other) =>
      other is Period && other.years == years && other.months == months && other.days == days;

  @override
  int get hashCode => Object.hash(years, months, days);

  /// `PnYnMnD` without the parts that are zero, `P0D` for none, and a negative amount as `-P…` (K2.13).
  @override
  String toString() {
    // The parts have one sign, so their sum has it too, and is zero only when each part is.
    final sign = years + months + days;
    if (sign == 0) {
      return 'P0D';
    }

    final negative = sign < 0;
    final y = negative ? -years : years;
    final m = negative ? -months : months;
    final d = negative ? -days : days;
    return '${negative ? '-' : ''}P${y == 0 ? '' : '${y}Y'}${m == 0 ? '' : '${m}M'}${d == 0 ? '' : '${d}D'}';
  }
}
