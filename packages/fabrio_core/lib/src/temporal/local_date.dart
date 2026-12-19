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

import 'temporal.dart';
import 'temporal_writer.dart';

/// A calendar date without time or zone, the Dart type of the contract scalar `date`.
@immutable
final class LocalDate implements Comparable<LocalDate> {
  // Canonical `YYYY-MM-DD` format: 8 digits + 2 hyphens = 10 characters.
  static const _length = 10;

  final int year;
  final int month;
  final int day;

  const LocalDate._(
    this.year,
    this.month,
    this.day,
  );

  /// Throws an [ArgumentError] for a date that does not exist, such as 2026-02-30, and for a year beyond 0001..9999
  /// (K2.14).
  factory LocalDate(
    int year,
    int month,
    int day,
  ) {
    if (!Temporal.isValidYear(year)) {
      throw ArgumentError('Invalid date: the year $year is not within 0001..9999');
    }

    if (!Temporal.isValidMonthDay(year, month, day)) {
      throw ArgumentError('Invalid date: $year-$month-$day');
    }

    return LocalDate._(year, month, day);
  }

  /// Parses `YYYY-MM-DD` (RFC 3339 full-date); null for other text, or for a date that does not exist.
  static LocalDate? tryParse(String source) {
    if (source.length != _length) {
      return null;
    }

    final date = Temporal.dateAt(source, 0);
    return date < 0 ? null : LocalDate._(Temporal.yearOf(date), Temporal.monthOf(date), Temporal.dayOf(date));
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

  // Packs year (1..9999, 14 bits), month (1..12, 4 bits), and day (1..31, 5 bits) into a collision-free 23-bit int.
  @override
  int get hashCode => Temporal.packDate(year, month, day);

  /// `YYYY-MM-DD`, as it is sent.
  @override
  String toString() => TemporalWriter.formatDate(Temporal.packDate(year, month, day));
}
