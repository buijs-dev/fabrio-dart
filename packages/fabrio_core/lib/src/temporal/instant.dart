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

/// A point in time, the Dart type of the contract scalar `instant`, to the nanosecond (K2.14): `2026-10-31T08:30:00Z`.
///
/// A [DateTime] keeps microseconds on the VM and milliseconds on the web, less than a server sends; this keeps the
/// seconds since 1970-01-01T00:00:00Z and the nanosecond within that second, exact on the web too. It reads any
/// offset, and the point in time it names, and writes UTC with `Z` (K2.3).
@immutable
final class Instant implements Comparable<Instant> {
  /// The seconds since 1970-01-01T00:00:00Z, within the years 0001..9999 in UTC.
  final int epochSecond;

  /// The nanoseconds within the second: 0 up to 999 999 999.
  final int nanosecond;

  const Instant._(
    this.epochSecond,
    this.nanosecond,
  );

  /// Throws an [ArgumentError] for a nanosecond beyond the second, and for a moment outside the years 0001..9999 in
  /// UTC (K2.14).
  factory Instant.fromEpochSecond(
    int epochSecond, [
    int nanosecond = 0,
  ]) {
    if (nanosecond < 0 || nanosecond >= Temporal.nanosPerSecond) {
      throw ArgumentError.value(nanosecond, 'nanosecond', 'Not within one second');
    }

    if (epochSecond < Temporal.minEpochSecond || epochSecond > Temporal.maxEpochSecond) {
      throw ArgumentError.value(epochSecond, 'epochSecond', 'Not within the years 0001..9999');
    }

    return Instant._(epochSecond, nanosecond);
  }

  /// The moment of [dateTime], to the microsecond. Throws an [ArgumentError] for a moment outside the years 0001..9999
  /// in UTC.
  factory Instant.fromDateTime(DateTime dateTime) {
    final millis = dateTime.millisecondsSinceEpoch;
    var seconds = millis ~/ 1000;
    var millisOfSecond = millis - seconds * 1000;
    if (millisOfSecond < 0) {
      seconds--;
      millisOfSecond += 1000;
    }

    return Instant.fromEpochSecond(seconds, millisOfSecond * 1000000 + dateTime.microsecond * 1000);
  }

  /// Now, to the microsecond the clock of the platform gives.
  factory Instant.now() => Instant.fromDateTime(DateTime.now());

  /// Parses RFC 3339 with any offset, `Z` or `±HH:MM`, and the forms of K2.13; null for other text, also for text
  /// without an offset (K2.4), an offset with seconds or beyond ±14:00, and a moment outside the years 0001..9999 in UTC
  /// (K2.14).
  static Instant? tryParse(String source) {
    final end = Temporal.dateTimeEnd(source);
    if (end < 0) {
      return null;
    }

    final offset = Temporal.offsetAt(source, end);
    if (offset == Temporal.noOffset || end + Temporal.offsetLength(source, end) != source.length) {
      return null;
    }

    final date = Temporal.dateAt(source, 0);
    final time = date < 0 ? -1 : Temporal.timeOfDayAt(source, 11, end);
    if (time < 0) {
      return null;
    }

    final seconds = Temporal.epochSecond(date, time, offset);
    if (seconds < Temporal.minEpochSecond || seconds > Temporal.maxEpochSecond) {
      return null;
    }

    return Instant._(seconds, time % Temporal.nanosPerSecond);
  }

  /// Throws a [FormatException] for text that [tryParse] does not read.
  static Instant parse(String source) =>
      tryParse(source) ?? (throw FormatException('Invalid instant, expected RFC 3339 with an offset', source));

  /// The moment as a [DateTime] in UTC: to the microsecond on the VM, to the millisecond on the web.
  DateTime toDateTime() =>
      DateTime.utc(1970, 1, 1, 0, 0, epochSecond, nanosecond ~/ 1000000, nanosecond ~/ 1000 % 1000);

  bool isBefore(Instant other) => compareTo(other) < 0;

  bool isAfter(Instant other) => compareTo(other) > 0;

  @override
  int compareTo(Instant other) => epochSecond != other.epochSecond
      ? epochSecond.compareTo(other.epochSecond)
      : nanosecond.compareTo(other.nanosecond);

  @override
  bool operator ==(Object other) =>
      other is Instant && other.epochSecond == epochSecond && other.nanosecond == nanosecond;

  @override
  int get hashCode => Object.hash(epochSecond, nanosecond);

  /// RFC 3339 in UTC with `Z`, the fraction without trailing zeros, as it is sent (K2.3, K2.13).
  @override
  String toString() {
    var day = epochSecond ~/ Temporal.secondsPerDay;
    var secondOfDay = epochSecond - day * Temporal.secondsPerDay;
    if (secondOfDay < 0) {
      day--;
      secondOfDay += Temporal.secondsPerDay;
    }

    return TemporalWriter.formatDateTime(
      Temporal.dateOfEpochDay(day),
      secondOfDay * Temporal.nanosPerSecond + nanosecond,
      0,
    );
  }
}
