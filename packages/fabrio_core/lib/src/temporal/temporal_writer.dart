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

import 'temporal.dart';

/// Writing the text of dates and times into one buffer of code units: strictly, in the one written form of the contract
/// format (K2.13). Not exported: [Temporal] is how the types write.
///
/// It is free of divisions where it can be: a quotient by a constant is a multiplication and a shift, whose product fits
/// in 32 bits, within which the shifts of the web work.
@internal
abstract final class TemporalWriter {
  // ASCII code units used during writing.
  static const _plus = 0x2B; // '+'
  static const _hyphen = 0x2D; // '-'
  static const _dot = 0x2E; // '.'
  static const _zero = 0x30; // '0'
  static const _colon = 0x3A; // ':'
  static const _upperT = 0x54; // 'T'
  static const _upperZ = 0x5A; // 'Z'
  static const _open = 0x5B; // '['
  static const _close = 0x5D; // ']'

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

  /// `YYYY-MM-DDTHH:MM:SS` and the fraction, followed by the offset unless it is [Temporal.noOffset], and the zone in
  /// brackets unless it is null; one string, written once (K2.13).
  static String formatDateTime(int date, int nanosecondOfDay, [int offsetSeconds = Temporal.noOffset, String? zone]) {
    final buffer = Uint8List(38 + (zone == null ? 0 : zone.length + 2));
    var end = writeDate(buffer, 0, date);
    buffer[end++] = _upperT;
    end = writeTime(buffer, end, nanosecondOfDay);
    end = _writeOffset(buffer, end, offsetSeconds);
    if (zone != null) {
      end = _writeZone(buffer, end, zone);
    }

    return String.fromCharCodes(buffer, 0, end);
  }

  /// Writes `YYYY-MM-DD` of a packed date into [buffer] from [offset]; the end.
  static int writeDate(Uint8List buffer, int offset, int date) {
    final year = Temporal.yearOf(date);
    final century = _div100(year);
    _write2(buffer, offset, century);
    _write2(buffer, offset + 2, year - century * 100);
    buffer[offset + 4] = _hyphen;
    _write2(buffer, offset + 5, Temporal.monthOf(date));
    buffer[offset + 7] = _hyphen;
    _write2(buffer, offset + 8, Temporal.dayOf(date));
    return offset + 10;
  }

  /// Writes `HH:MM:SS` into [buffer] from [offset], and the fraction without trailing zeros; the end.
  static int writeTime(Uint8List buffer, int offset, int nanosecondOfDay) {
    final seconds = nanosecondOfDay ~/ Temporal.nanosPerSecond;
    _writeClock(buffer, offset, seconds);
    return writeFraction(buffer, offset + 8, nanosecondOfDay - seconds * Temporal.nanosPerSecond);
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

  /// Writes the offset of a date-time into [buffer] from [offset]: `Z` for UTC, else `±HH:MM` and `:SS` when the
  /// seconds are not zero, or nothing for [Temporal.noOffset]; the end.
  @pragma('vm:prefer-inline')
  static int _writeOffset(Uint8List buffer, int offset, int offsetSeconds) {
    if (offsetSeconds == Temporal.noOffset) {
      return offset;
    }

    if (offsetSeconds == 0) {
      buffer[offset] = _upperZ;
      return offset + 1;
    }

    return _writeNumericOffset(buffer, offset, offsetSeconds);
  }

  /// Writes [zone] in brackets into [buffer] from [offset]; the end. A zone is ASCII: the zone of a value is checked
  /// when it is made.
  @pragma('vm:prefer-inline')
  static int _writeZone(Uint8List buffer, int offset, String zone) {
    var end = offset;
    buffer[end++] = _open;
    for (var i = 0; i < zone.length; i++) {
      buffer[end++] = zone.codeUnitAt(i);
    }

    buffer[end++] = _close;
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
}
