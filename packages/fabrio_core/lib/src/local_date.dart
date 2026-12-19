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

/// A calendar date without time or zone, the Dart type of the contract scalar `date`.
@immutable
final class LocalDate implements Comparable<LocalDate> {
  static final _pattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  final int year;
  final int month;
  final int day;

  /// Throws an [ArgumentError] for a date that does not exist, such as 2026-02-30, and for a year beyond 0..9999,
  /// which `YYYY-MM-DD` cannot write.
  factory LocalDate(int year, int month, int day) {
    if (year < 0 || year > 9999) {
      throw ArgumentError('Invalid date: the year $year is not within 0..9999');
    }

    final utc = DateTime.utc(year, month, day);
    if (utc.year != year || utc.month != month || utc.day != day) {
      throw ArgumentError('Invalid date: $year-$month-$day');
    }

    return LocalDate._(year, month, day);
  }

  const LocalDate._(this.year, this.month, this.day);

  /// Parses `YYYY-MM-DD` (RFC 3339 full-date); null for other text, or for a date that does not exist.
  static LocalDate? tryParse(String source) {
    final match = _pattern.firstMatch(source);
    if (match == null) {
      return null;
    }

    try {
      return LocalDate(int.parse(match[1]!), int.parse(match[2]!), int.parse(match[3]!));
    } on ArgumentError {
      return null;
    }
  }

  /// Throws a [FormatException] for text that [tryParse] does not read.
  static LocalDate parse(String source) =>
      tryParse(source) ?? (throw FormatException('Invalid date, expected YYYY-MM-DD', source));

  @override
  int compareTo(LocalDate other) {
    if (year != other.year) {
      return year.compareTo(other.year);
    }

    if (month != other.month) {
      return month.compareTo(other.month);
    }

    return day.compareTo(other.day);
  }

  /// Midnight UTC of this date.
  DateTime toDateTimeUtc() => DateTime.utc(year, month, day);

  @override
  bool operator ==(Object other) =>
      other is LocalDate && other.year == year && other.month == month && other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  /// `YYYY-MM-DD`, as it is sent.
  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
}
