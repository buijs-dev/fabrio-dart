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

import 'dart:typed_data';

import 'package:meta/meta.dart';

import 'temporal_writer.dart';
import 'temporal_zone.dart';

/// What the types of dates and times share: reading their text code unit by code unit, the calendar, and writing their
/// text into one buffer of code units. Not exported: the types are the API. The zone of a `zonedDateTime` is read by
/// [TemporalZone], and the text is written by [TemporalWriter]; this is where the types find both.
///
/// It reads leniently and writes strictly (K2.13): it reads each form of "Dates and times on the wire" of the contract
/// format, and writes the one written form. A date is packed into one `int` as `year << 9 | month << 5 | day`: 23 bits,
/// in the order of the calendar, so that two packed dates compare and hash as one number.
@internal
abstract final class Temporal {
  static const nanosPerSecond = 1000000000;
  static const nanosPerMinute = 60 * nanosPerSecond;
  static const nanosPerHour = 60 * nanosPerMinute;
  static const nanosPerDay = 24 * nanosPerHour;
  static const secondsPerDay = 86400;

  /// The most an offset is, either way, in seconds: ±18:00 (K2.14).
  static const maxOffsetSeconds = 18 * 3600;

  /// What [offsetAt] gives for text that is no offset; no offset is that far from UTC.
  static const noOffset = -0x40000000;

  /// The seconds since 1970-01-01T00:00:00Z of 0000-01-01T00:00:00Z and of 9999-12-31T23:59:59Z: the instants whose
  /// year in UTC is one that `YYYY` writes (K2.14).
  static const minEpochSecond = -62167219200;
  static const maxEpochSecond = 253402300799;

  // ASCII code units used during parsing.
  static const _plus = 0x2B; // '+'
  static const _hyphen = 0x2D; // '-'
  static const _dot = 0x2E; // '.'
  static const _zero = 0x30; // '0'
  static const _colon = 0x3A; // ':'
  static const _upperT = 0x54; // 'T'
  static const _upperZ = 0x5A; // 'Z'
  static const _lowerT = 0x74; // 't'
  static const _lowerZ = 0x7A; // 'z'

  /// The days from 0000-03-01 to 1970-01-01, which [epochDay] counts from.
  static const _epochOffset = 719468;

  /// The digit of an ASCII [codeUnit] (`'0'`–`'9'`), or `-1` for any other.
  @pragma('vm:prefer-inline')
  static int digit(int codeUnit) {
    final value = codeUnit - _zero;
    return value >= 0 && value <= 9 ? value : -1;
  }

  /// The two ASCII digits from [offset], or `-1` when either is no digit.
  @pragma('vm:prefer-inline')
  static int twoDigits(String source, int offset) {
    final d0 = digit(source.codeUnitAt(offset));
    final d1 = digit(source.codeUnitAt(offset + 1));
    return d0 < 0 || d1 < 0 ? -1 : d0 * 10 + d1;
  }

  /// The four ASCII digits from [offset], or `-1` when any is no digit.
  @pragma('vm:prefer-inline')
  static int fourDigits(String source, int offset) {
    final d0 = digit(source.codeUnitAt(offset));
    final d1 = digit(source.codeUnitAt(offset + 1));
    final d2 = digit(source.codeUnitAt(offset + 2));
    final d3 = digit(source.codeUnitAt(offset + 3));
    return d0 < 0 || d1 < 0 || d2 < 0 || d3 < 0 ? -1 : d0 * 1000 + d1 * 100 + d2 * 10 + d3;
  }

  /// Whether [year] is one that `YYYY` writes.
  @pragma('vm:prefer-inline')
  static bool isValidYear(int year) => year >= 0 && year <= 9999;

  /// Whether [month] and [day] form a date in [year] (proleptic Gregorian calendar).
  @pragma('vm:prefer-inline')
  static bool isValidMonthDay(int year, int month, int day) =>
      month >= 1 && month <= 12 && day >= 1 && day <= _daysInMonth(year, month);

  @pragma('vm:prefer-inline')
  static int packDate(int year, int month, int day) => (year << 9) | (month << 5) | day;

  @pragma('vm:prefer-inline')
  static int yearOf(int date) => date >> 9;

  @pragma('vm:prefer-inline')
  static int monthOf(int date) => (date >> 5) & 0xF;

  @pragma('vm:prefer-inline')
  static int dayOf(int date) => date & 0x1F;

  /// The packed date of `YYYY-MM-DD` from [offset], or `-1` for text that is no date. [source] holds ten code units
  /// from there.
  static int dateAt(String source, int offset) {
    if (source.codeUnitAt(offset + 4) != _hyphen || source.codeUnitAt(offset + 7) != _hyphen) {
      return -1;
    }

    // A month or a day that is no digits is -1, which isValidMonthDay rejects.
    final year = fourDigits(source, offset);
    final month = twoDigits(source, offset + 5);
    final day = twoDigits(source, offset + 8);
    if (year < 0 || !isValidMonthDay(year, month, day)) {
      return -1;
    }

    return packDate(year, month, day);
  }

  /// The end of `YYYY-MM-DDTHH:MM`, its seconds and their fraction at the start of [source], or `-1` when it has no
  /// `T` (or `t`) there, or a fraction of no digits or more than nine. [dateAt] and [timeOfDayAt] read the date and
  /// the time; what may follow is for the caller.
  static int dateTimeEnd(String source) {
    if (source.length < 16) {
      return -1;
    }

    final t = source.codeUnitAt(10);
    return t == _upperT || t == _lowerT ? timeEnd(source, 11) : -1;
  }

  /// The end of `HH:MM` from [offset], with `:SS` and its fraction when they follow: `-1` for a fraction of no digits
  /// or more than nine. [source] holds five code units from [offset].
  static int timeEnd(String source, int offset) {
    final length = source.length;
    final minutes = offset + 5;
    if (minutes == length || source.codeUnitAt(minutes) != _colon) {
      return minutes;
    }

    final seconds = minutes + 3;
    if (seconds > length) {
      return -1;
    }

    if (seconds == length || source.codeUnitAt(seconds) != _dot) {
      return seconds;
    }

    return _fractionEnd(source, seconds + 1);
  }

  /// The nanosecond of the day of `HH:MM` from [offset], with the seconds and the fraction up to [end] that [timeEnd]
  /// found; `-1` for a time that does not exist, such as 24:00 or a second 60 (K2.14).
  static int timeOfDayAt(String source, int offset, int end) {
    if (source.codeUnitAt(offset + 2) != _colon) {
      return -1;
    }

    final hour = _atMost(twoDigits(source, offset), 23);
    final minute = _atMost(twoDigits(source, offset + 3), 59);
    if (hour < 0 || minute < 0) {
      return -1;
    }

    final nanos = hour * nanosPerHour + minute * nanosPerMinute;
    if (end == offset + 5) {
      return nanos;
    }

    final second = _atMost(twoDigits(source, offset + 6), 59);
    if (second < 0) {
      return -1;
    }

    return nanos + second * nanosPerSecond + _fractionAt(source, offset + 9, end);
  }

  /// The offset from [offset] in seconds: `Z` (or `z`), `±HH:MM` or `±HH:MM:SS` within ±18:00; [noOffset] for other
  /// text. `-00:00` is UTC. [offsetLength] tells its length.
  static int offsetAt(String source, int offset) {
    if (offset >= source.length) {
      return noOffset;
    }

    final sign = source.codeUnitAt(offset);
    if (_isZ(sign)) {
      return 0;
    }

    final seconds = sign == _plus || sign == _hyphen ? _offsetSecondsAt(source, offset) : -1;
    if (seconds < 0) {
      return noOffset;
    }

    return sign == _hyphen ? -seconds : seconds;
  }

  /// The length of the offset from [offset] that [offsetAt] read: one for `Z`, nine with seconds, else six.
  @pragma('vm:prefer-inline')
  static int offsetLength(String source, int offset) {
    if (_isZ(source.codeUnitAt(offset))) {
      return 1;
    }

    return _hasOffsetSeconds(source, offset) ? 9 : 6;
  }

  /// Reads what may follow the offset of a `zonedDateTime`, from [start] to the end of [source]: the zone as it is
  /// written, or null (see [TemporalZone.suffixAt]).
  @pragma('vm:prefer-inline')
  static String? zoneSuffixAt(String source, int start, int offsetSeconds) =>
      TemporalZone.suffixAt(source, start, offsetSeconds);

  /// The zone that [source] holds from [start] to [end], as it is written, with the offset it is fixed at, or
  /// [noOffset] for a name; null for text that is no zone (see [TemporalZone.zoneAt]).
  @pragma('vm:prefer-inline')
  static TemporalZoneText? zoneAt(String source, int start, int end) => TemporalZone.zoneAt(source, start, end);

  /// The days since 1970-01-01 of a date (H. Hinnant, `days_from_civil`): integer steps only, no [DateTime].
  static int epochDay(int year, int month, int day) {
    final y = month <= 2 ? year - 1 : year;
    final era = (y >= 0 ? y : y - 399) ~/ 400;
    final yearOfEra = y - era * 400;
    final dayOfYear = (153 * (month > 2 ? month - 3 : month + 9) + 2) ~/ 5 + day - 1;
    final dayOfEra = yearOfEra * 365 + yearOfEra ~/ 4 - yearOfEra ~/ 100 + dayOfYear;
    return era * 146097 + dayOfEra - _epochOffset;
  }

  /// The packed date of [epochDay], the days since 1970-01-01 (H. Hinnant, `civil_from_days`).
  static int dateOfEpochDay(int epochDay) {
    final days = epochDay + _epochOffset;
    final era = (days >= 0 ? days : days - 146096) ~/ 146097;
    final dayOfEra = days - era * 146097;
    final yearOfEra = (dayOfEra - dayOfEra ~/ 1460 + dayOfEra ~/ 36524 - dayOfEra ~/ 146096) ~/ 365;
    final dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra ~/ 4 - yearOfEra ~/ 100);
    final mp = (5 * dayOfYear + 2) ~/ 153;
    final day = dayOfYear - (153 * mp + 2) ~/ 5 + 1;
    final month = mp < 10 ? mp + 3 : mp - 9;
    final year = yearOfEra + era * 400 + (month <= 2 ? 1 : 0);
    return packDate(year, month, day);
  }

  /// Seconds since 1970-01-01T00:00:00Z of a packed [date] and the nanosecond of its day at [offsetSeconds]. Within
  /// 2^53, so exact on the web too.
  @pragma('vm:prefer-inline')
  static int epochSecond(int date, int nanosecondOfDay, int offsetSeconds) =>
      epochDay(yearOf(date), monthOf(date), dayOf(date)) * secondsPerDay +
      nanosecondOfDay ~/ nanosPerSecond -
      offsetSeconds;

  /// The moment of the clock at [offsetSeconds] as a [DateTime] in UTC, to the microsecond; [DateTime] carries the
  /// seconds and the microseconds that go beyond their field over.
  static DateTime toDateTimeUtc(int date, int nanosecondOfDay, int offsetSeconds) => DateTime.utc(
    yearOf(date),
    monthOf(date),
    dayOf(date),
    0,
    0,
    -offsetSeconds,
    nanosecondOfDay ~/ 1000000,
    nanosecondOfDay ~/ 1000 % 1000,
  );

  /// `YYYY-MM-DD` of a packed date.
  @pragma('vm:prefer-inline')
  static String formatDate(int date) => TemporalWriter.formatDate(date);

  /// `HH:MM:SS`, and the fraction without trailing zeros when there is one.
  @pragma('vm:prefer-inline')
  static String formatTime(int nanosecondOfDay) => TemporalWriter.formatTime(nanosecondOfDay);

  /// A fixed offset as the zone of a `zonedDateTime` writes it: `±HH:MM`, `±HH:MM:SS` when its seconds are not zero,
  /// and `+00:00` for UTC, as RFC 9557 has no `Z` for a zone.
  @pragma('vm:prefer-inline')
  static String formatZoneOffset(int offsetSeconds) => TemporalWriter.formatZoneOffset(offsetSeconds);

  /// `YYYY-MM-DDTHH:MM:SS` and the fraction, followed by the offset unless it is [noOffset], and the zone in brackets
  /// unless it is null; one string, written once (K2.13).
  @pragma('vm:prefer-inline')
  static String formatDateTime(int date, int nanosecondOfDay, [int offsetSeconds = noOffset, String? zone]) =>
      TemporalWriter.formatDateTime(date, nanosecondOfDay, offsetSeconds, zone);

  /// Writes `YYYY-MM-DD` of a packed date into [buffer] from [offset]; the end.
  @pragma('vm:prefer-inline')
  static int writeDate(Uint8List buffer, int offset, int date) => TemporalWriter.writeDate(buffer, offset, date);

  /// Writes `HH:MM:SS` into [buffer] from [offset], and the fraction without trailing zeros; the end.
  @pragma('vm:prefer-inline')
  static int writeTime(Uint8List buffer, int offset, int nanosecondOfDay) =>
      TemporalWriter.writeTime(buffer, offset, nanosecondOfDay);

  /// Writes `.` and the digits of [nanos] without trailing zeros into [buffer] from [offset], or nothing for zero; the
  /// end.
  @pragma('vm:prefer-inline')
  static int writeFraction(Uint8List buffer, int offset, int nanos) =>
      TemporalWriter.writeFraction(buffer, offset, nanos);

  /// The end of the one to nine digits of a fraction from [start], or `-1` for no digits or more than nine: nanoseconds
  /// (K2.14).
  @pragma('vm:prefer-inline')
  static int _fractionEnd(String source, int start) {
    final length = source.length;
    final limit = start + 9 < length ? start + 9 : length;
    var i = start;
    while (i < limit && digit(source.codeUnitAt(i)) >= 0) {
      i++;
    }

    return i == start || _isDigitAt(source, i) ? -1 : i;
  }

  /// The nanoseconds of the digits of a fraction from [start] to [end], which [timeEnd] checked.
  @pragma('vm:prefer-inline')
  static int _fractionAt(String source, int start, int end) {
    var fraction = 0;
    var scale = nanosPerSecond;
    for (var i = start; i < end; i++) {
      scale ~/= 10;
      fraction += digit(source.codeUnitAt(i)) * scale;
    }

    return fraction;
  }

  /// The seconds of `HH:MM` or `HH:MM:SS` after the sign at [offset], within ±18:00, or `-1` for other text.
  @pragma('vm:prefer-inline')
  static int _offsetSecondsAt(String source, int offset) {
    if (source.length < offset + 6 || source.codeUnitAt(offset + 3) != _colon) {
      return -1;
    }

    final hours = twoDigits(source, offset + 1);
    final minutes = _atMost(twoDigits(source, offset + 4), 59);
    if (hours < 0 || minutes < 0) {
      return -1;
    }

    final seconds = _hasOffsetSeconds(source, offset) ? _atMost(twoDigits(source, offset + 7), 59) : 0;
    if (seconds < 0) {
      return -1;
    }

    final total = hours * 3600 + minutes * 60 + seconds;
    return total > maxOffsetSeconds ? -1 : total;
  }

  /// Whether the offset at [offset] has `:SS`.
  @pragma('vm:prefer-inline')
  static bool _hasOffsetSeconds(String source, int offset) =>
      source.length >= offset + 9 && source.codeUnitAt(offset + 6) == _colon;

  /// Whether [source] has a digit at [index].
  @pragma('vm:prefer-inline')
  static bool _isDigitAt(String source, int index) => index < source.length && digit(source.codeUnitAt(index)) >= 0;

  /// [value], or `-1` when it is more than [max].
  @pragma('vm:prefer-inline')
  static int _atMost(int value, int max) => value > max ? -1 : value;

  @pragma('vm:prefer-inline')
  static bool _isZ(int codeUnit) => codeUnit == _upperZ || codeUnit == _lowerZ;

  @pragma('vm:prefer-inline')
  static int _daysInMonth(int year, int month) => switch (month) {
    2 => _isLeapYear(year) ? 29 : 28,
    4 || 6 || 9 || 11 => 30,
    _ => 31,
  };

  /// Divisible by 4, except centuries not divisible by 400.
  @pragma('vm:prefer-inline')
  static bool _isLeapYear(int year) => (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;
}
