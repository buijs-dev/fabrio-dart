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
import 'offset_date_time.dart';
import 'temporal.dart';

/// A point in time in a time zone, the Dart type of the contract scalar `zonedDateTime`:
/// `2026-10-31T09:30:00+01:00[Europe/Amsterdam]`, RFC 3339 with the time zone of RFC 9557. The zone is kept (K2.3).
///
/// The zone is a name of the IANA time zone database, or a fixed offset. A client has no time zone database: the offset
/// is the one sent, and the server decides whether it fits a named zone. Equal when the clock, the offset and the zone
/// are; [isAtSameMomentAs], [isBefore] and [isAfter] compare the moment, and so does [compareTo] first.
@immutable
final class ZonedDateTime implements Comparable<ZonedDateTime> {
  /// The date and the time on the clock at [offsetSeconds].
  final LocalDateTime dateTime;

  /// The offset from UTC in seconds, within ±18:00: 3600 for `+01:00`.
  final int offsetSeconds;

  /// The zone as it is written: a name, such as `Europe/Amsterdam`, or a fixed offset, such as `+01:00`.
  final String zone;

  /// The seconds since 1970-01-01T00:00:00Z, worked out the first time the moment is needed.
  late final int _epochSecond = Temporal.epochSecond(dateTime.packedDate, dateTime.nanosecondOfDay, offsetSeconds);

  ZonedDateTime._(
    this.dateTime,
    this.offsetSeconds,
    this.zone,
  );

  /// Without a [zone], the zone is the fixed offset. A zone that is an offset is written as `±HH:MM`, so `UTC+01:00`
  /// becomes `+01:00`. Throws an [ArgumentError] for an offset beyond ±18:00, for a zone that RFC 9557 does not
  /// allow, and for a fixed zone other than the offset.
  factory ZonedDateTime(
    LocalDateTime dateTime,
    int offsetSeconds, [
    String? zone,
  ]) {
    // Not abs(): the smallest int has no positive counterpart, and its abs() is itself.
    if (offsetSeconds < -Temporal.maxOffsetSeconds || offsetSeconds > Temporal.maxOffsetSeconds) {
      throw ArgumentError.value(offsetSeconds, 'offsetSeconds', 'Not within ±18:00');
    }

    if (zone == null) {
      return ZonedDateTime._(dateTime, offsetSeconds, Temporal.formatZoneOffset(offsetSeconds));
    }

    final read = Temporal.zoneAt(zone, 0, zone.length);
    if (read == null) {
      throw ArgumentError.value(zone, 'zone', 'No time zone of RFC 9557');
    }

    if (read.offset != Temporal.noOffset && read.offset != offsetSeconds) {
      throw ArgumentError.value(zone, 'zone', 'A fixed zone other than the offset');
    }

    return ZonedDateTime._(dateTime, offsetSeconds, read.text);
  }

  /// Parses RFC 3339 with an offset, and the zone in brackets (RFC 9557), with the forms of K2.13: no zone when it is
  /// the fixed offset, `UTC+01:00`, a critical flag `!`, and the suffix tags that are ignored. Null for other text, also
  /// for a tag of another calendar or a critical tag of another key, and for a date or time that does not exist.
  static ZonedDateTime? tryParse(String source) {
    final end = Temporal.dateTimeEnd(source);
    if (end < 0) {
      return null;
    }

    final offset = Temporal.offsetAt(source, end);
    if (offset == Temporal.noOffset) {
      return null;
    }

    final zone = Temporal.zoneSuffixAt(source, end + Temporal.offsetLength(source, end), offset);
    if (zone == null) {
      return null;
    }

    final dateTime = LocalDateTime.readAt(source, end);
    return dateTime == null ? null : ZonedDateTime._(dateTime, offset, zone);
  }

  /// Throws a [FormatException] for text that [tryParse] does not read.
  static ZonedDateTime parse(String source) =>
      tryParse(source) ?? (throw FormatException('Invalid zoned date-time, expected RFC 9557', source));

  Duration get offset => Duration(seconds: offsetSeconds);

  /// The clock and the offset, without the zone.
  OffsetDateTime get offsetDateTime => OffsetDateTime(dateTime, offsetSeconds);

  /// The moment, without the offset and the zone. Throws an [ArgumentError] when its year in UTC is beyond 0..9999.
  Instant toInstant() => Instant.fromEpochSecond(_epochSecond, dateTime.nanosecond);

  /// The moment as a [DateTime] in UTC: the offset and the zone are left out, and so are the nanoseconds within the
  /// microsecond.
  DateTime toDateTime() => Temporal.toDateTimeUtc(dateTime.packedDate, dateTime.nanosecondOfDay, offsetSeconds);

  bool isAtSameMomentAs(ZonedDateTime other) => _compareMoment(other) == 0;

  bool isBefore(ZonedDateTime other) => _compareMoment(other) < 0;

  bool isAfter(ZonedDateTime other) => _compareMoment(other) > 0;

  /// By the moment, then by the clock, then by the zone, so that only equal values compare as zero.
  @override
  int compareTo(ZonedDateTime other) {
    final moment = _compareMoment(other);
    if (moment != 0) {
      return moment;
    }

    final clock = dateTime.compareTo(other.dateTime);
    return clock != 0 ? clock : zone.compareTo(other.zone);
  }

  /// At one offset the clocks decide, without a calendar; else the seconds since the epoch, then the nanoseconds.
  int _compareMoment(ZonedDateTime other) {
    if (offsetSeconds == other.offsetSeconds) {
      return dateTime.compareTo(other.dateTime);
    }

    final seconds = _epochSecond.compareTo(other._epochSecond);
    return seconds != 0 ? seconds : dateTime.nanosecond.compareTo(other.dateTime.nanosecond);
  }

  @override
  bool operator ==(Object other) =>
      other is ZonedDateTime &&
      other.offsetSeconds == offsetSeconds &&
      other.dateTime == dateTime &&
      other.zone == zone;

  @override
  int get hashCode => dateTime.hashCode ^ (offsetSeconds << 17) ^ zone.hashCode;

  /// RFC 3339 with the offset, `Z` for UTC, and the zone always in brackets, as it is sent (K2.13).
  @override
  String toString() => Temporal.formatDateTime(dateTime.packedDate, dateTime.nanosecondOfDay, offsetSeconds, zone);
}
