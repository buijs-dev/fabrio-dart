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

import 'local_date.dart';
import 'local_time.dart';
import 'temporal.dart';
import 'temporal_writer.dart';

/// A date and a time of day without offset or zone, the Dart type of the contract scalar `localDateTime`:
/// `2026-10-31T09:30:00`. It is no point in time: it becomes one only with a time zone (K2.4).
///
/// It is two numbers, the packed date and the nanosecond of the day, so it is compared and hashed without a calendar.
@immutable
final class LocalDateTime implements Comparable<LocalDateTime> {
  /// The date as `Temporal` packs it, in the order of the calendar.
  final int _date;

  /// The nanoseconds since midnight.
  final int nanosecondOfDay;

  const LocalDateTime._(
    this._date,
    this.nanosecondOfDay,
  );

  /// Throws an [ArgumentError] for a date or a time that does not exist, as [LocalDate] and [LocalTime] do.
  factory LocalDateTime(
    int year,
    int month,
    int day, [
    int hour = 0,
    int minute = 0,
    int second = 0,
    int nanosecond = 0,
  ]) => LocalDateTime.of(LocalDate(year, month, day), LocalTime(hour, minute, second, nanosecond));

  factory LocalDateTime.of(
    LocalDate date,
    LocalTime time,
  ) => LocalDateTime._(Temporal.packDate(date.year, date.month, date.day), time.nanosecondOfDay);

  /// The date and the time on the clock of [dateTime], local or UTC as it is, to the microsecond; its offset is left
  /// out. Throws an [ArgumentError] for a year beyond 0001..9999.
  factory LocalDateTime.fromDateTime(DateTime dateTime) => LocalDateTime(
    dateTime.year,
    dateTime.month,
    dateTime.day,
    dateTime.hour,
    dateTime.minute,
    dateTime.second,
    dateTime.millisecond * 1000000 + dateTime.microsecond * 1000,
  );

  /// Parses `YYYY-MM-DDTHH:MM:SS` with a fraction of one to nine digits, if any (ISO 8601), also with `t` and without
  /// seconds that are zero (K2.13); null for other text, also for text with an offset, and for a date or a time that
  /// does not exist.
  static LocalDateTime? tryParse(String source) {
    final end = Temporal.dateTimeEnd(source);
    return end == source.length ? readAt(source, end) : null;
  }

  /// Throws a [FormatException] for text that [tryParse] does not read.
  static LocalDateTime parse(String source) =>
      tryParse(source) ?? (throw FormatException('Invalid local date-time, expected YYYY-MM-DDTHH:MM:SS', source));

  /// The date and time at the start of [source], up to [end], which `Temporal.dateTimeEnd` found; null when they do not
  /// exist. For the types that add an offset or a zone after it.
  @internal
  static LocalDateTime? readAt(String source, int end) {
    final date = Temporal.dateAt(source, 0);
    if (date < 0) {
      return null;
    }

    final time = Temporal.timeOfDayAt(source, 11, end);
    return time < 0 ? null : LocalDateTime._(date, time);
  }

  /// The date as `Temporal` packs it, for the types that add an offset or a zone.
  @internal
  int get packedDate => _date;

  int get year => Temporal.yearOf(_date);

  int get month => Temporal.monthOf(_date);

  int get day => Temporal.dayOf(_date);

  int get hour => nanosecondOfDay ~/ Temporal.nanosPerHour;

  int get minute => nanosecondOfDay ~/ Temporal.nanosPerMinute % 60;

  int get second => nanosecondOfDay ~/ Temporal.nanosPerSecond % 60;

  /// The nanoseconds within the second.
  int get nanosecond => nanosecondOfDay % Temporal.nanosPerSecond;

  LocalDate get date => LocalDate(year, month, day);

  LocalTime get time => LocalTime.fromNanosecondOfDay(nanosecondOfDay);

  @override
  int compareTo(LocalDateTime other) =>
      _date != other._date ? _date.compareTo(other._date) : nanosecondOfDay.compareTo(other.nanosecondOfDay);

  @override
  bool operator ==(Object other) =>
      other is LocalDateTime && other._date == _date && other.nanosecondOfDay == nanosecondOfDay;

  @override
  int get hashCode => Object.hash(_date, nanosecondOfDay);

  /// `YYYY-MM-DDTHH:MM:SS`, with the fraction of the second when there is one, as it is sent.
  @override
  String toString() => TemporalWriter.formatDateTime(_date, nanosecondOfDay);
}
