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
  static const _hyphen = 0x2D; // '-'
  static const _zero = 0x30; // '0'
  static const _upperD = 0x44; // 'D'
  static const _upperM = 0x4D; // 'M'
  static const _upperP = 0x50; // 'P'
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
    if ((years < 0 || months < 0 || days < 0) && (years > 0 || months > 0 || days > 0)) {
      throw ArgumentError('Parts of both signs: ${years}Y ${months}M ${days}D');
    }

    // Not abs(): the smallest int has no positive counterpart, and its abs() is itself.
    if (_beyond(years) || _beyond(months) || _beyond(days)) {
      throw ArgumentError('A part beyond 2^31 - 1: ${years}Y ${months}M ${days}D');
    }

    return Period._(years, months, days);
  }

  /// Parses `PnYnMnWnD`, each part optional but one, in this order, weeks being seven days each; with `-` in front of
  /// the whole, or of each part instead (K2.13). Null for other text, also for parts of both signs and a time (K2.5),
  /// and for a part beyond 2^31 - 1, weeks and days together too (K2.14).
  static Period? tryParse(String source) {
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
    var years = 0;
    var months = 0;
    var days = 0;
    // The designators seen so far, 1 for Y, 2 for M, 3 for W, 4 for D: each comes once, in this order.
    var last = 0;
    // Whether a part has a `-`: then each has one, and the whole none.
    bool? partsNegative;
    while (i < length) {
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
      while (i < length) {
        final digit = source.codeUnitAt(i) - _zero;
        if (digit < 0 || digit > 9) {
          break;
        }

        value = value * 10 + digit;
        if (value > _maxPart) {
          return null;
        }

        i++;
      }

      if (i == start || i == length) {
        return null;
      }

      final rank = switch (source.codeUnitAt(i)) {
        _upperY => 1,
        _upperM => 2,
        _upperW => 3,
        _upperD => 4,
        _ => 0,
      };
      if (rank <= last) {
        return null;
      }

      last = rank;
      switch (rank) {
        case 1:
          years = value;
        case 2:
          months = value;
        case 3:
          days = value * 7;
        default:
          days += value;
      }

      if (days > _maxPart) {
        return null;
      }

      i++;
    }

    if (last == 0) {
      return null;
    }

    return negative || partsNegative == true ? Period._(-years, -months, -days) : Period._(years, months, days);
  }

  /// Throws a [FormatException] for text that [tryParse] does not read.
  static Period parse(String source) =>
      tryParse(source) ?? (throw FormatException('Invalid period, expected PnYnMnD', source));

  @override
  bool operator ==(Object other) =>
      other is Period && other.years == years && other.months == months && other.days == days;

  @override
  int get hashCode => years ^ (months << 11) ^ (days << 22);

  /// `PnYnMnD` without the parts that are zero, `P0D` for none, and a negative amount as `-P…` (K2.13).
  @override
  String toString() {
    if (years == 0 && months == 0 && days == 0) {
      return 'P0D';
    }

    final negative = years <= 0 && months <= 0 && days <= 0;
    final y = negative ? -years : years;
    final m = negative ? -months : months;
    final d = negative ? -days : days;
    return '${negative ? '-' : ''}P${y == 0 ? '' : '${y}Y'}${m == 0 ? '' : '${m}M'}${d == 0 ? '' : '${d}D'}';
  }

  static bool _beyond(int part) => part < -_maxPart || part > _maxPart;
}
