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

/// What the types of dates and times share: reading their text code unit by code unit, the calendar, and writing their
/// text into one buffer of code units. Not exported: the types are the API.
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
  static const _slash = 0x2F; // '/'
  static const _zero = 0x30; // '0'
  static const _colon = 0x3A; // ':'
  static const _upperG = 0x47; // 'G'
  static const _upperM = 0x4D; // 'M'
  static const _upperT = 0x54; // 'T'
  static const _upperU = 0x55; // 'U'
  static const _upperZ = 0x5A; // 'Z'
  static const _open = 0x5B; // '['
  static const _close = 0x5D; // ']'
  static const _underscore = 0x5F; // '_'
  static const _lowerT = 0x74; // 't'
  static const _lowerZ = 0x7A; // 'z'
  static const _bang = 0x21; // '!'

  /// Per ASCII code unit: 1 when it may start a part of a zone name (a letter, `.`, `_`), 2 when it may follow (also
  /// a digit, `-`, `+`), else 0.
  static const _zoneClass = <int>[
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    2,
    0,
    2,
    1,
    0,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    0,
    0,
    0,
    0,
    0,
  ];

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

    final year = fourDigits(source, offset);
    final month = twoDigits(source, offset + 5);
    final day = twoDigits(source, offset + 8);
    if (year < 0 || month < 0 || day < 0 || !isValidMonthDay(year, month, day)) {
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

    // One to nine digits: nanoseconds (K2.14).
    final limit = seconds + 10 < length ? seconds + 10 : length;
    var i = seconds + 1;
    while (i < limit && digit(source.codeUnitAt(i)) >= 0) {
      i++;
    }

    return i == seconds + 1 || (i < length && digit(source.codeUnitAt(i)) >= 0) ? -1 : i;
  }

  /// The nanosecond of the day of `HH:MM` from [offset], with the seconds and the fraction up to [end] that [timeEnd]
  /// found; `-1` for a time that does not exist, such as 24:00 or a second 60 (K2.14).
  static int timeOfDayAt(String source, int offset, int end) {
    if (source.codeUnitAt(offset + 2) != _colon) {
      return -1;
    }

    final hour = twoDigits(source, offset);
    final minute = twoDigits(source, offset + 3);
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      return -1;
    }

    final nanos = hour * nanosPerHour + minute * nanosPerMinute;
    if (end == offset + 5) {
      return nanos;
    }

    final second = twoDigits(source, offset + 6);
    if (second < 0 || second > 59) {
      return -1;
    }

    // The digits of the fraction were checked by timeEnd.
    var fraction = 0;
    var scale = nanosPerSecond;
    for (var i = offset + 9; i < end; i++) {
      scale ~/= 10;
      fraction += digit(source.codeUnitAt(i)) * scale;
    }

    return nanos + second * nanosPerSecond + fraction;
  }

  /// The offset from [offset] in seconds: `Z` (or `z`), `±HH:MM` or `±HH:MM:SS` within ±18:00; [noOffset] for other
  /// text. `-00:00` is UTC. [offsetLength] tells its length.
  static int offsetAt(String source, int offset) {
    final length = source.length;
    if (offset >= length) {
      return noOffset;
    }

    final sign = source.codeUnitAt(offset);
    if (sign == _upperZ || sign == _lowerZ) {
      return 0;
    }

    if ((sign != _plus && sign != _hyphen) || length < offset + 6 || source.codeUnitAt(offset + 3) != _colon) {
      return noOffset;
    }

    final hours = twoDigits(source, offset + 1);
    final minutes = twoDigits(source, offset + 4);
    if (hours < 0 || minutes < 0 || minutes > 59) {
      return noOffset;
    }

    var total = hours * 3600 + minutes * 60;
    if (length >= offset + 9 && source.codeUnitAt(offset + 6) == _colon) {
      final seconds = twoDigits(source, offset + 7);
      if (seconds < 0 || seconds > 59) {
        return noOffset;
      }

      total += seconds;
    }

    if (total > maxOffsetSeconds) {
      return noOffset;
    }

    return sign == _hyphen ? -total : total;
  }

  /// The length of the offset from [offset] that [offsetAt] read: one for `Z`, nine with seconds, else six.
  @pragma('vm:prefer-inline')
  static int offsetLength(String source, int offset) {
    final sign = source.codeUnitAt(offset);
    if (sign == _upperZ || sign == _lowerZ) {
      return 1;
    }

    return source.length >= offset + 9 && source.codeUnitAt(offset + 6) == _colon ? 9 : 6;
  }

  /// Reads what may follow the offset of a `zonedDateTime`, from [start] to the end of [source]: nothing, when the
  /// zone is the fixed [offsetSeconds]; or the zone in brackets, after a critical flag `!` if any, and the suffix tags
  /// of RFC 9557. The zone as it is written, or null for text that is no zone, for a fixed offset other than
  /// [offsetSeconds], and for a tag that must be rejected: another calendar, or a critical tag of another key.
  @pragma('vm:prefer-inline')
  static String? zoneSuffixAt(String source, int start, int offsetSeconds) {
    final length = source.length;
    if (start == length) {
      return formatZoneOffset(offsetSeconds);
    }

    if (source.codeUnitAt(start) != _open) {
      return null;
    }

    var nameStart = start + 1;
    if (nameStart < length && source.codeUnitAt(nameStart) == _bang) {
      nameStart++;
    }

    // A name, the most common zone, in one pass up to the bracket; else a fixed offset, or no zone.
    var close = _zoneNameEnd(source, nameStart);
    final named = close > 0;
    if (!named) {
      close = source.indexOf(']', nameStart);
      if (close < 0) {
        return null;
      }
    }

    if (close + 1 != length && !_tagsAt(source, close + 1)) {
      return null;
    }

    if (named) {
      return source.substring(nameStart, close);
    }

    final zone = zoneAt(source, nameStart, close);
    return zone == null || (zone.offset != noOffset && zone.offset != offsetSeconds) ? null : zone.text;
  }

  /// The zone that [source] holds from [start] to [end], as it is written, with the offset it is fixed at, or
  /// [noOffset] for a name: a name of the IANA time zone database, such as `Europe/Amsterdam`, an offset `±HH:MM` or
  /// `±HH:MM:SS`, or `UTC`, `GMT` or `UT` directly followed by one, which is that offset; else a name, such as
  /// `GMT+0`. Null for other text.
  /// Whether a name exists is for the server, which knows the database.
  static ({String text, int offset})? zoneAt(String source, int start, int end) {
    if (start >= end) {
      return null;
    }

    final first = source.codeUnitAt(start);
    if (first == _plus || first == _hyphen) {
      return _fixedZone(source, start, end);
    }

    // UTC, GMT or UT, and an offset: at least eight code units.
    if ((first == _upperU || first == _upperG) && end - start >= 8) {
      final sign = _prefixEnd(source, start);
      if (sign > 0) {
        final next = source.codeUnitAt(sign);
        final fixed = next == _plus || next == _hyphen ? _fixedZone(source, sign, end) : null;
        if (fixed != null) {
          return fixed;
        }
      }
    }

    return _isZoneName(source, start, end) ? (text: source.substring(start, end), offset: noOffset) : null;
  }

  /// Whether [source] holds a name of the IANA time zone database from [start] to [end], by the grammar of RFC 9557:
  /// parts separated by `/`. A fixed offset never fits it, as it has a `:`.
  static bool _isZoneName(String source, int start, int end) {
    var part = start;
    for (var i = start; i < end; i++) {
      if (source.codeUnitAt(i) == _slash) {
        if (!_isZonePart(source, part, i)) {
          return false;
        }

        part = i + 1;
      }
    }

    return _isZonePart(source, part, end);
  }

  /// The index of the `]` that ends the name of a zone from [start], or `-1` when no name of [_isZoneName] is there.
  @pragma('vm:prefer-inline')
  static int _zoneNameEnd(String source, int start) {
    final length = source.length;
    var part = start;
    for (var i = start; i < length; i++) {
      final codeUnit = source.codeUnitAt(i);
      if (codeUnit == _close || codeUnit == _slash) {
        if (!_isZonePart(source, part, i)) {
          return -1;
        }

        if (codeUnit == _close) {
          return i;
        }

        part = i + 1;
      } else if (codeUnit >= 0x80 || _zoneClass[codeUnit] == 0) {
        return -1;
      }
    }

    return -1;
  }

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
  static String formatDate(int date) {
    final buffer = Uint8List(10);
    return String.fromCharCodes(buffer, 0, writeDate(buffer, 0, date));
  }

  /// `HH:MM:SS`, and the fraction without trailing zeros when there is one.
  static String formatTime(int nanosecondOfDay) {
    final buffer = Uint8List(18);
    return String.fromCharCodes(buffer, 0, writeTime(buffer, 0, nanosecondOfDay));
  }

  /// A fixed offset as the zone of a `zonedDateTime` writes it: `±HH:MM`, `±HH:MM:SS` when its seconds are not zero,
  /// and `+00:00` for UTC, as RFC 9557 has no `Z` for a zone.
  static String formatZoneOffset(int offsetSeconds) {
    final buffer = Uint8List(9);
    return String.fromCharCodes(buffer, 0, _writeNumericOffset(buffer, 0, offsetSeconds));
  }

  /// `YYYY-MM-DDTHH:MM:SS` and the fraction, followed by the offset unless it is [noOffset], and the zone in brackets
  /// unless it is null; one string, written once (K2.13).
  static String formatDateTime(int date, int nanosecondOfDay, [int offsetSeconds = noOffset, String? zone]) {
    final buffer = Uint8List(38 + (zone == null ? 0 : zone.length + 2));
    var end = writeDate(buffer, 0, date);
    buffer[end++] = _upperT;
    end = writeTime(buffer, end, nanosecondOfDay);
    if (offsetSeconds != noOffset) {
      if (offsetSeconds == 0) {
        buffer[end++] = _upperZ;
      } else {
        end = _writeNumericOffset(buffer, end, offsetSeconds);
      }
    }

    if (zone != null) {
      // A zone is ASCII: the zone of a value is checked when it is made.
      buffer[end++] = _open;
      for (var i = 0; i < zone.length; i++) {
        buffer[end++] = zone.codeUnitAt(i);
      }
      buffer[end++] = _close;
    }

    return String.fromCharCodes(buffer, 0, end);
  }

  /// Writes `YYYY-MM-DD` of a packed date into [buffer] from [offset]; the end.
  static int writeDate(Uint8List buffer, int offset, int date) {
    final year = yearOf(date);
    final century = _div100(year);
    _write2(buffer, offset, century);
    _write2(buffer, offset + 2, year - century * 100);
    buffer[offset + 4] = _hyphen;
    _write2(buffer, offset + 5, monthOf(date));
    buffer[offset + 7] = _hyphen;
    _write2(buffer, offset + 8, dayOf(date));
    return offset + 10;
  }

  /// Writes `HH:MM:SS` into [buffer] from [offset], and the fraction without trailing zeros; the end.
  static int writeTime(Uint8List buffer, int offset, int nanosecondOfDay) {
    final seconds = nanosecondOfDay ~/ nanosPerSecond;
    _writeClock(buffer, offset, seconds);
    return writeFraction(buffer, offset + 8, nanosecondOfDay - seconds * nanosPerSecond);
  }

  /// Writes `.` and the digits of [nanos] without trailing zeros into [buffer] from [offset], or nothing for zero; the
  /// end.
  static int writeFraction(Uint8List buffer, int offset, int nanos) {
    if (nanos == 0) {
      return offset;
    }

    buffer[offset] = _dot;
    // Divisions, not _div: their products would not fit in the 32 bits of the shifts on the web.
    final millis = nanos ~/ 1000000;
    final rest = nanos - millis * 1000000;
    final micros = rest ~/ 1000;
    _write3(buffer, offset + 1, millis);
    _write3(buffer, offset + 4, micros);
    _write3(buffer, offset + 7, rest - micros * 1000);
    // Not zero, so a digit that is not zero stops this before the dot.
    var end = offset + 10;
    while (buffer[end - 1] == _zero) {
      end--;
    }

    return end;
  }

  /// `±HH:MM`, and `:SS` when the seconds are not zero.
  static int _writeNumericOffset(Uint8List buffer, int offset, int seconds) {
    buffer[offset] = seconds < 0 ? _hyphen : _plus;
    // Within ±18:00, so within a day, as _writeClock needs.
    if (_writeClock(buffer, offset + 1, seconds.abs()) == 0) {
      return offset + 6;
    }

    return offset + 9;
  }

  /// Writes `HH:MM:SS` of [seconds] within a day into [buffer] from [offset]; the seconds within the minute.
  static int _writeClock(Uint8List buffer, int offset, int seconds) {
    final hours = _div3600(seconds);
    final rest = seconds - hours * 3600;
    final minutes = _div60(rest);
    final second = rest - minutes * 60;
    _write2(buffer, offset, hours);
    buffer[offset + 2] = _colon;
    _write2(buffer, offset + 3, minutes);
    buffer[offset + 5] = _colon;
    _write2(buffer, offset + 6, second);
    return second;
  }

  /// Writes 0..999 as three ASCII digits.
  @pragma('vm:prefer-inline')
  static void _write3(Uint8List buffer, int offset, int value) {
    final hundreds = (value * 41) >> 12;
    buffer[offset] = _zero + hundreds;
    _write2(buffer, offset + 1, value - hundreds * 100);
  }

  /// Writes 0..99 as two ASCII digits.
  @pragma('vm:prefer-inline')
  static void _write2(Uint8List buffer, int offset, int value) {
    final tens = (value * 103) >> 10;
    buffer[offset] = _zero + tens;
    buffer[offset + 1] = _zero + value - tens * 10;
  }

  // The quotients of the writers, as a multiplication and a shift: a division by a constant is a division on the
  // VM, and one of 64 bits is slow on x64. Each holds for every value of its range, and its product fits in 32 bits,
  // within which the shifts of the web work.

  /// `value ~/ 100` for 0..9999.
  @pragma('vm:prefer-inline')
  static int _div100(int value) => (value * 5243) >> 19;

  /// `value ~/ 60` for 0..3599.
  @pragma('vm:prefer-inline')
  static int _div60(int value) => (value * 2185) >> 17;

  /// `value ~/ 3600` for 0..86399.
  @pragma('vm:prefer-inline')
  static int _div3600(int value) => (value * 37283) >> 27;

  /// The end of `UTC`, `GMT` or `UT` at [start], or `-1`.
  static int _prefixEnd(String source, int start) {
    final first = source.codeUnitAt(start);
    final second = source.codeUnitAt(start + 1);
    if (first == _upperU && second == _upperT) {
      return source.codeUnitAt(start + 2) == 0x43 ? start + 3 : start + 2; // 'C'
    }

    return first == _upperG && second == _upperM && source.codeUnitAt(start + 2) == _upperT ? start + 3 : -1;
  }

  /// A zone that is a fixed offset, written as [formatZoneOffset] writes it.
  static ({String text, int offset})? _fixedZone(String source, int start, int end) {
    final length = end - start;
    if (length != 6 && length != 9) {
      return null;
    }

    // offsetAt reads up to nine code units from start, which may run into the bracket: the length decides.
    final offset = offsetAt(source, start);
    if (offset == noOffset || offsetLength(source, start) != length) {
      return null;
    }

    return (text: formatZoneOffset(offset), offset: offset);
  }

  /// Whether the suffix tags of RFC 9557 from [start] to the end of [source] may be read: `[key=value]`, each with a
  /// critical flag `!` or not. `u-ca=iso8601` and an elective tag of another key are ignored; another calendar, and a
  /// critical tag of another key, are not.
  static bool _tagsAt(String source, int start) {
    final length = source.length;
    var i = start;
    while (i < length) {
      if (source.codeUnitAt(i) != _open) {
        return false;
      }

      i++;
      final critical = i < length && source.codeUnitAt(i) == _bang;
      if (critical) {
        i++;
      }

      final close = source.indexOf(']', i);
      final equals = close < 0 ? -1 : source.indexOf('=', i);
      if (equals < 0 || equals > close || !_isTagKey(source, i, equals) || !_isTagValue(source, equals + 1, close)) {
        return false;
      }

      final calendar = equals - i == 4 && source.startsWith('u-ca', i);
      if (calendar) {
        if (close - equals - 1 != 7 || !source.startsWith('iso8601', equals + 1)) {
          return false;
        }
      } else if (critical) {
        return false;
      }

      i = close + 1;
    }

    return true;
  }

  /// `[a-z_][a-z0-9_-]*`, the key of a suffix tag.
  static bool _isTagKey(String source, int start, int end) {
    if (start >= end) {
      return false;
    }

    for (var i = start; i < end; i++) {
      final c = source.codeUnitAt(i);
      final lower = c >= 0x61 && c <= 0x7A;
      final ok = i == start ? lower || c == _underscore : lower || c == _underscore || c == _hyphen || digit(c) >= 0;
      if (!ok) {
        return false;
      }
    }

    return true;
  }

  /// `1*alphanum *("-" 1*alphanum)`, the value of a suffix tag.
  static bool _isTagValue(String source, int start, int end) {
    if (start >= end || source.codeUnitAt(start) == _hyphen || source.codeUnitAt(end - 1) == _hyphen) {
      return false;
    }

    for (var i = start; i < end; i++) {
      final c = source.codeUnitAt(i);
      if (c == _hyphen) {
        if (source.codeUnitAt(i - 1) == _hyphen) {
          return false;
        }
      } else if (!_isLetter(c) && digit(c) < 0) {
        return false;
      }
    }

    return true;
  }

  /// A part of a zone name: one to fourteen characters, starting with a letter, `.` or `_`, then also digits, `-` and
  /// `+`; never `.` or `..`.
  @pragma('vm:prefer-inline')
  static bool _isZonePart(String source, int start, int end) {
    final length = end - start;
    if (length < 1 || length > 14) {
      return false;
    }

    final first = source.codeUnitAt(start);
    if (first >= 0x80 || _zoneClass[first] != 1) {
      return false;
    }

    if (first == _dot && (length == 1 || (length == 2 && source.codeUnitAt(start + 1) == _dot))) {
      return false;
    }

    for (var i = start + 1; i < end; i++) {
      final codeUnit = source.codeUnitAt(i);
      if (codeUnit >= 0x80 || _zoneClass[codeUnit] == 0) {
        return false;
      }
    }

    return true;
  }

  @pragma('vm:prefer-inline')
  static bool _isLetter(int codeUnit) {
    final lower = codeUnit | 0x20; // ASCII lower case
    return lower >= 0x61 && lower <= 0x7A;
  }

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
