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

import 'instant.dart';
import 'local_date_time.dart';
import 'temporal.dart';
import 'temporal_writer.dart';

/// A point in time with the offset from UTC at which it was written, the Dart type of the contract scalar
/// `offsetDateTime`: `2026-10-31T09:30:00+01:00`, RFC 3339 `date-time`. The offset is kept (K2.3), which a [DateTime]
/// cannot do: whole minutes within ±14:00 (K2.14).
///
/// Equal when the clock and the offset are: 09:30+01:00 and 08:30Z are one moment, but not equal.
/// [isAtSameMomentAs], [isBefore] and [isAfter] compare the moment, and so does [compareTo] first.
@immutable
final class OffsetDateTime implements Comparable<OffsetDateTime> {
  /// The date and the time on the clock at [offsetSeconds].
  final LocalDateTime dateTime;

  /// The offset from UTC in seconds, whole minutes within ±14:00: 3600 for `+01:00`.
  final int offsetSeconds;

  /// The seconds since 1970-01-01T00:00:00Z, worked out the first time the moment is needed.
  late final int _epochSecond = Temporal.epochSecond(dateTime.packedDate, dateTime.nanosecondOfDay, offsetSeconds);

  OffsetDateTime._(
    this.dateTime,
    this.offsetSeconds,
  );

  /// Throws an [ArgumentError] for an offset that is no whole number of minutes or beyond ±14:00, and for a moment
  /// beyond the years 0001..9999 in UTC (K2.14).
  factory OffsetDateTime(
    LocalDateTime dateTime,
    int offsetSeconds,
  ) {
    Temporal.checkOffsetSeconds(offsetSeconds);
    Temporal.checkYearsInUtc(dateTime.packedDate, dateTime.nanosecondOfDay, offsetSeconds);
    return OffsetDateTime._(dateTime, offsetSeconds);
  }

  /// The clock and the offset of [dateTime]: of its time zone when it is local, else UTC. Throws an [ArgumentError] for
  /// a year beyond 0001..9999, and for an offset with seconds, which the time zone of the platform gives a local
  /// [DateTime] of before standard time, such as `+00:19:32` in Amsterdam before 1937 (K2.14).
  factory OffsetDateTime.fromDateTime(DateTime dateTime) =>
      OffsetDateTime(LocalDateTime.fromDateTime(dateTime), dateTime.timeZoneOffset.inSeconds);

  /// Parses RFC 3339 with `Z` or `±HH:MM`, and the forms of K2.13; null for other text, also for text without an
  /// offset or with a zone, an offset with seconds or beyond ±14:00, a date or time that does not exist, and a moment
  /// beyond the years 0001..9999 in UTC (K2.14).
  static OffsetDateTime? tryParse(String source) {
    final end = Temporal.dateTimeEnd(source);
    if (end < 0) {
      return null;
    }

    final offset = Temporal.offsetAt(source, end);
    if (offset == Temporal.noOffset || end + Temporal.offsetLength(source, end) != source.length) {
      return null;
    }

    final dateTime = LocalDateTime.readAt(source, end);
    if (dateTime == null || !Temporal.isWithinYearsInUtc(dateTime.packedDate, dateTime.nanosecondOfDay, offset)) {
      return null;
    }

    return OffsetDateTime._(dateTime, offset);
  }

  /// Throws a [FormatException] for text that [tryParse] does not read.
  static OffsetDateTime parse(String source) =>
      tryParse(source) ?? (throw FormatException('Invalid date-time with offset, expected RFC 3339', source));

  Duration get offset => Duration(seconds: offsetSeconds);

  /// The moment, without the offset.
  Instant toInstant() => Instant.fromEpochSecond(_epochSecond, dateTime.nanosecond);

  /// The moment as a [DateTime] in UTC: the offset is left out, and so are the nanoseconds within the microsecond.
  DateTime toDateTime() => Temporal.toDateTimeUtc(dateTime.packedDate, dateTime.nanosecondOfDay, offsetSeconds);

  bool isAtSameMomentAs(OffsetDateTime other) => _compareMoment(other) == 0;

  bool isBefore(OffsetDateTime other) => _compareMoment(other) < 0;

  bool isAfter(OffsetDateTime other) => _compareMoment(other) > 0;

  /// By the moment, then by the clock, so that only equal values compare as zero.
  @override
  int compareTo(OffsetDateTime other) {
    final moment = _compareMoment(other);
    return moment != 0 ? moment : dateTime.compareTo(other.dateTime);
  }

  /// At one offset the clocks decide, without a calendar; else the seconds since the epoch, then the nanoseconds.
  int _compareMoment(OffsetDateTime other) {
    if (offsetSeconds == other.offsetSeconds) {
      return dateTime.compareTo(other.dateTime);
    }

    final seconds = _epochSecond.compareTo(other._epochSecond);
    return seconds != 0 ? seconds : dateTime.nanosecond.compareTo(other.dateTime.nanosecond);
  }

  @override
  bool operator ==(Object other) =>
      other is OffsetDateTime && other.offsetSeconds == offsetSeconds && other.dateTime == dateTime;

  @override
  int get hashCode => Object.hash(dateTime, offsetSeconds);

  /// RFC 3339 with the offset it has, `Z` for UTC, as it is sent (K2.13).
  @override
  String toString() => TemporalWriter.formatDateTime(dateTime.packedDate, dateTime.nanosecondOfDay, offsetSeconds);
}
