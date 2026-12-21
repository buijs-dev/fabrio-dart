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

/// A time of day without date or zone, the Dart type of the contract scalar `localTime`: `09:30:00`, RFC 3339
/// `partial-time`, to the nanosecond (K2.14).
///
/// It is one number, the nanosecond of the day: within 2^53, so exact on the web too, and compared and hashed as that.
@immutable
final class LocalTime implements Comparable<LocalTime> {
  /// Midnight, the first time of a day.
  static const midnight = LocalTime._(0);

  // Shortest form, `HH:MM`: 4 digits + 1 colon = 5 characters.
  static const _minLength = 5;

  /// The nanoseconds since midnight: 0 up to 86 400 000 000 000.
  final int nanosecondOfDay;

  const LocalTime._(this.nanosecondOfDay);

  /// Throws an [ArgumentError] for a time that does not exist, such as 24:00 or a second 60 (K2.14).
  factory LocalTime(
    int hour,
    int minute, [
    int second = 0,
    int nanosecond = 0,
  ]) {
    final clock = _isBelow(hour, 24) && _isBelow(minute, 60);
    final seconds = _isBelow(second, 60) && _isBelow(nanosecond, Temporal.nanosPerSecond);
    if (!clock || !seconds) {
      throw ArgumentError('Invalid time: $hour:$minute:$second.$nanosecond');
    }

    return LocalTime._(
      hour * Temporal.nanosPerHour + minute * Temporal.nanosPerMinute + second * Temporal.nanosPerSecond + nanosecond,
    );
  }

  /// Throws an [ArgumentError] beyond the nanoseconds of one day.
  factory LocalTime.fromNanosecondOfDay(int nanosecondOfDay) {
    if (nanosecondOfDay < 0 || nanosecondOfDay >= Temporal.nanosPerDay) {
      throw ArgumentError.value(nanosecondOfDay, 'nanosecondOfDay', 'Not within one day');
    }

    return LocalTime._(nanosecondOfDay);
  }

  /// Parses `HH:MM:SS` with a fraction of one to nine digits, if any, and `HH:MM` for a time whose seconds are zero
  /// (K2.13); null for other text, also for text with an offset, and for a time that does not exist.
  static LocalTime? tryParse(String source) {
    if (source.length < _minLength || Temporal.timeEnd(source, 0) != source.length) {
      return null;
    }

    final nanos = Temporal.timeOfDayAt(source, 0, source.length);
    return nanos < 0 ? null : LocalTime._(nanos);
  }

  /// Throws a [FormatException] for text that [tryParse] does not read.
  static LocalTime parse(String source) =>
      tryParse(source) ?? (throw FormatException('Invalid time, expected HH:MM:SS', source));

  int get hour => nanosecondOfDay ~/ Temporal.nanosPerHour;

  int get minute => nanosecondOfDay ~/ Temporal.nanosPerMinute % 60;

  int get second => nanosecondOfDay ~/ Temporal.nanosPerSecond % 60;

  /// The nanoseconds within the second.
  int get nanosecond => nanosecondOfDay % Temporal.nanosPerSecond;

  @override
  int compareTo(LocalTime other) => nanosecondOfDay.compareTo(other.nanosecondOfDay);

  @override
  bool operator ==(Object other) => other is LocalTime && other.nanosecondOfDay == nanosecondOfDay;

  @override
  int get hashCode => nanosecondOfDay.hashCode;

  /// `HH:MM:SS`, with the fraction of the second when there is one, as it is sent.
  @override
  String toString() => TemporalWriter.formatTime(nanosecondOfDay);

  /// Whether [value] is 0 or more, and less than [bound].
  static bool _isBelow(int value, int bound) => value >= 0 && value < bound;
}
