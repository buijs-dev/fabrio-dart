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

import 'package:fabrio_core/fabrio_core.dart';
import 'package:test/test.dart';

import 'temporal_matchers.dart';

/// The dimensions of the dates and times, each as a table that runs through its values (K2.13, K2.14). The expected
/// values come from arithmetic of their own or from [DateTime.utc], which is exact for these years, never from the
/// parsers under test.
void main() {
  group('the matrix of the dates and times', () {
    test('years: 0001..9999, with four digits and no sign', () {
      for (final year in [1, 4, 99, 100, 400, 1582, 1899, 1900, 1969, 1970, 1999, 2000, 2024, 2100, 9998, 9999]) {
        final text = '${_pad(year, 4)}-03-01';
        expect(LocalDate.parse(text), LocalDate(year, 3, 1), reason: text);
        expect('${LocalDate.parse(text)}', text);
        expect(Instant.parse('${text}T00:00:00Z').epochSecond, _epochSecond(year, 3, 1), reason: text);
      }

      _rejectedByAll([
        '0000-03-01',
        '10000-03-01',
        '+2026-03-01',
        '-2026-03-01',
        '+002026-03-01',
        '226-03-01',
        '02026-03-01',
      ], (date) => [date, '${date}T09:30:00', '${date}T09:30:00Z', '${date}T09:30:00+01:00[Europe/Amsterdam]']);
    });

    test('calendar: the length of each month, also in leap years and in years that are none', () {
      for (final year in [1, 4, 100, 400, 1900, 2000, 2023, 2024, 2100, 9999]) {
        for (var month = 1; month <= 12; month++) {
          // Day 0 of the next month is the last day of this one.
          final last = DateTime.utc(year, month + 1, 0).day;
          final prefix = '${_pad(year, 4)}-${_pad(month, 2)}-';
          expect(LocalDate.parse('$prefix${_pad(last, 2)}'), LocalDate(year, month, last));
          expect(LocalDate.tryParse('$prefix${_pad(last + 1, 2)}'), isNull, reason: '$prefix${last + 1}');
          expect(LocalDate.tryParse('${prefix}00'), isNull);
          expect(() => LocalDate(year, month, last + 1), throwsArgumentError);
        }

        for (final month in ['00', '13']) {
          expect(LocalDate.tryParse('${_pad(year, 4)}-$month-01'), isNull);
        }
      }
    });

    test('clock: hours 00..23, minutes and seconds 00..59, and HH:MM without seconds', () {
      for (final (:hour, :minute, :second) in _clocks) {
        final clock = '${_pad(hour, 2)}:${_pad(minute, 2)}:${_pad(second, 2)}';
        final expected = ((hour * 60 + minute) * 60 + second) * 1000000000;
        for (final (:type, :wrap, :clockOf) in _withClock) {
          expect(clockOf(wrap(clock)).nanosecondOfDay, expected, reason: '$type $clock');
        }
      }

      for (final (:type, :wrap, :clockOf) in _withClock) {
        expect(clockOf(wrap('09:30')), LocalTime(9, 30), reason: type);
      }

      _rejectedByAll([
        '24:00:00',
        '23:60:00',
        '23:59:60',
        '9:30:00',
        '09:3:00',
        '09:30:0',
        '093000',
        '09-30-00',
        '09.30.00',
        '09h30',
        '09',
        '09:30:00:00',
      ], (clock) => [for (final clocked in _withClock) clocked.wrap(clock), '2026-10-31T${clock}Z']);
    });

    test('fraction: one to nine digits after the seconds, written without trailing zeros', () {
      for (final fraction in ['5', '50', '05', '123', '123000', '1', '000000001', '999999999', '100000000', '000']) {
        final nanos = int.parse(fraction.padRight(9, '0'));
        final kept = fraction.replaceFirst(RegExp(r'0+$'), '');
        final written = kept.isEmpty ? '09:30:05' : '09:30:05.$kept';
        for (final (:type, :wrap, :clockOf) in _withClock) {
          final text = wrap('09:30:05.$fraction');
          expect(clockOf(text).nanosecond, nanos, reason: '$type $text');
          expect(_parsers[type]!(text).toString(), wrap(written), reason: '$type $text');
        }

        expect(Instant.parse('2026-10-31T09:30:05.${fraction}Z').nanosecond, nanos);
      }

      _rejectedByAll([
        '09:30:05.0123456789',
        '09:30:05.',
        '09:30:05,5',
        '09:30.5',
        '09:30:05.5.5',
        '09:30:05.a',
        '09:30:05. 5',
      ], (clock) => [for (final clocked in _withClock) clocked.wrap(clock), '2026-10-31T${clock}Z']);
    });

    test('separators: T or t between date and time, - in the date, : in the time and the offset', () {
      for (final separator in ['T', 't']) {
        expect(LocalDateTime.parse('2026-10-31${separator}09:30:00'), LocalDateTime(2026, 10, 31, 9, 30));
        expect(Instant.parse('2026-10-31${separator}08:30:00Z'), Instant.parse('2026-10-31T08:30:00Z'));
      }

      _rejectedByAll([
        ' ',
        '_',
        '',
        'TT',
        'T ',
        '/',
      ], (separator) => ['2026-10-31${separator}09:30:00', '2026-10-31${separator}09:30:00Z']);
      _rejectedByAll([
        '2026/10/31',
        '2026.10.31',
        '20261031',
        '2026-1031',
        '2026_10_31',
      ], (date) => [date, '${date}T09:30:00', '${date}T09:30:00Z']);
    });

    test('UTC: Z, z, +00:00 and -00:00 are one value, also in hashCode and order, and written as Z', () {
      for (final (type, parse) in [
        ('offsetDateTime', OffsetDateTime.parse),
        ('instant', Instant.parse),
        ('zonedDateTime', ZonedDateTime.parse),
      ]) {
        final values = [
          for (final utc in ['Z', 'z', '+00:00', '-00:00']) parse('2026-10-31T08:30:00$utc'),
        ];
        for (final value in values) {
          expect(value, values.first, reason: type);
          expect(value.hashCode, values.first.hashCode, reason: type);
          expect((value as Comparable<Object>).compareTo(values.first), 0, reason: type);
          expect('$value', startsWith('2026-10-31T08:30:00Z'), reason: type);
        }
      }

      _rejectedByAll([
        '+00:00:00',
        '-00:00:00',
        '+00',
        '+0000',
        'UTC',
        'GMT',
        ' Z',
        'ZZ',
      ], (utc) => ['2026-10-31T08:30:00$utc', '2026-10-31T08:30:00$utc[UTC]']);
    });

    test('offsets: whole minutes within ±14:00', () {
      final noon = _epochSecond(2026, 10, 31, 12);
      for (final minutes in [
        for (var quarter = -14 * 4; quarter <= 14 * 4; quarter++) quarter * 15,
        -1,
        1,
        -14 * 60 + 1,
        14 * 60 - 1,
      ]) {
        final offset = _offset(minutes);
        final text = '2026-10-31T12:00:00$offset';
        final value = OffsetDateTime.parse(text);
        expect(value.offsetSeconds, minutes * 60, reason: text);
        expect('$value', minutes == 0 ? '2026-10-31T12:00:00Z' : text);
        expect(Instant.parse(text).epochSecond, noon - minutes * 60, reason: text);
        expect(ZonedDateTime.parse('$text[$offset]').offsetSeconds, minutes * 60, reason: text);
      }

      _rejectedByAll([
        _offset(14 * 60 + 1),
        _offset(-14 * 60 - 1),
        '+15:00',
        '+24:00',
        '+99:00',
        '+01:60',
        '+1:00',
        '+01:0',
        '+01',
        '+0100',
        '+01:00:00',
        '+01:00:30',
        '${String.fromCharCode(0x2212)}01:00',
        '01:00',
      ], (offset) => ['2026-10-31T12:00:00$offset', '2026-10-31T12:00:00$offset[Europe/Amsterdam]']);
    });

    test('zones: names and fixed offsets of RFC 9557, kept as written', () {
      for (final zone in [
        'Europe/Amsterdam',
        'UTC',
        'Etc/GMT+10',
        'Etc/GMT-1',
        'EST5EDT',
        'America/Argentina/Buenos_Aires',
        'America/Port-au-Prince',
        'America/Indiana/Indianapolis',
        '_a',
        '.a',
        'a.b',
        'a-b+c',
        'Abcdefghijklmnopqrstu',
      ]) {
        final text = '2026-10-31T09:30:00+01:00[$zone]';
        expect(ZonedDateTime.parse(text).zone, zone);
        expect('${ZonedDateTime.parse(text)}', text);
      }

      for (final (zone, written) in [
        ('+01:00', '+01:00'),
        ('!+01:00', '+01:00'),
        ('UTC+01:00', '+01:00'),
        ('GMT+01:00', '+01:00'),
        ('UT+01:00', '+01:00'),
      ]) {
        expect('${ZonedDateTime.parse('2026-10-31T09:30:00+01:00[$zone]')}', '2026-10-31T09:30:00+01:00[$written]');
      }

      _rejectedByAll([
        '',
        '.',
        '..',
        'Europe/.',
        'Europe/..',
        '/Europe',
        'Europe/',
        'Europe//Amsterdam',
        '1a',
        '-a',
        '+a',
        'a b',
        'Europe/Amsterdam ',
        'Europe/${String.fromCharCode(0xC9)}',
        '+02:00',
        'UTC+02:00',
        '+01:00:00',
        'utc+01:00',
        '!!Europe/Amsterdam',
      ], (zone) => ['2026-10-31T09:30:00+01:00[$zone]']);
      _rejectedByAll([
        '2026-10-31T09:30:00+01:00[Europe/Amsterdam',
        '2026-10-31T09:30:00+01:00Europe/Amsterdam]',
        '2026-10-31T09:30:00+01:00[Europe/Amsterdam][',
        '2026-10-31T09:30:00+01:00 [Europe/Amsterdam]',
      ], (text) => [text]);
    });

    test('annotations: after a zone, u-ca=iso8601 and elective tags are read and left out', () {
      for (final zone in ['Europe/Amsterdam', '+01:00']) {
        for (final tags in [
          '[u-ca=iso8601]',
          '[!u-ca=iso8601]',
          '[x-note=a]',
          '[x-a=1][x-b=2]',
          '[u-ca=iso8601][x-note=a]',
          '[x-note=a][u-ca=iso8601]',
          '[u-ca=iso8601][u-ca=iso8601]',
          '[x-note=a-b-c]',
        ]) {
          final text = '2026-10-31T09:30:00+01:00[$zone]$tags';
          expect('${ZonedDateTime.parse(text)}', '2026-10-31T09:30:00+01:00[$zone]', reason: text);
        }

        _rejectedByAll([
          '[u-ca=japanese]',
          '[u-ca=ISO8601]',
          '[U-CA=iso8601]',
          '[!x-note=a]',
          '[u-ca=iso8601][u-ca=japanese]',
          '[x-note=]',
          '[=a]',
          '[x-note]',
          '[u-ca=iso8601',
        ], (tags) => ['2026-10-31T09:30:00+01:00[$zone]$tags']);
      }

      _rejectedByAll([
        '[u-ca=iso8601]',
        '[x-note=a]',
        '[u-ca=iso8601][Europe/Amsterdam]',
      ], (tags) => ['2026-10-31T09:30:00+01:00$tags']);
    });

    test('other formats: RFC 5322, RFC 9110, RFC 5545 and lookalikes are no type', () {
      _rejectedByAll([
        'Sat, 31 Oct 2026 09:30:00 +0100',
        'Sat, 31 Oct 2026 08:30:00 GMT',
        'Saturday, 31-Oct-26 08:30:00 GMT',
        'Sat Oct 31 08:30:00 2026',
        '20261031T093000Z',
        '20261031T093000',
        '2026-10-31T09:30:00+0100',
        '2026-10-31T09:30:00,123Z',
        '2026-10-31 09:30:00Z',
        ' 2026-10-31T09:30:00Z',
        '2026-10-31T09:30:00Z ',
        '2026-10-31T09:30:00Z\n',
        '2026-W44-6',
        '2026-304',
        '1793446200',
        '31-10-2026',
        '10/31/2026',
        '${String.fromCharCode(0xFF12)}026-10-31',
        '${String.fromCharCode(0x0662)}026-10-31T09:30:00Z',
      ], (text) => [text]);
    });

    test('conversion: the moment of a clock and an offset, across a day, a month, a year and a leap day', () {
      for (final (year, month, day, hour, minute, minutes) in [
        (2026, 10, 31, 23, 30, -60),
        (2026, 12, 31, 23, 59, -14 * 60),
        (2027, 1, 1, 0, 0, 14 * 60),
        (2024, 2, 29, 23, 0, -120),
        (2024, 3, 1, 0, 30, 60),
        (2100, 3, 1, 0, 0, 1),
        (1969, 12, 31, 23, 59, -1),
        (1970, 1, 1, 0, 0, 0),
        (1, 1, 1, 23, 59, 14 * 60),
        (9999, 12, 31, 0, 0, -14 * 60),
      ]) {
        final clock = '${_pad(year, 4)}-${_pad(month, 2)}-${_pad(day, 2)}T${_pad(hour, 2)}:${_pad(minute, 2)}:00';
        final text = '$clock${_offset(minutes)}';
        final utc = DateTime.utc(year, month, day, hour, minute - minutes);
        final value = OffsetDateTime.parse(text);
        expect(value.toInstant().epochSecond, utc.millisecondsSinceEpoch ~/ 1000, reason: text);
        expect(value.toDateTime(), utc, reason: text);
        expect(Instant.parse(text), value.toInstant(), reason: text);
        expect(Instant.parse(text), Instant.fromDateTime(utc), reason: text);
        expect(ZonedDateTime.parse(text).toInstant(), value.toInstant(), reason: text);
      }
    });

    test('duration: days and time parts, any size, one sign, and written normalised', () {
      _durations.forEach(_checkDuration);
    });

    test('period: years, months, weeks and days, one sign, weeks written as days', () {
      _periods.forEach(_checkPeriod);
    });
  });
}

/// The types with a clock: each wraps `HH:MM:SS` in a text of the type, and gives the clock of the value read back.
final _withClock = <({String type, String Function(String clock) wrap, LocalTime Function(String text) clockOf})>[
  (type: 'localTime', wrap: (clock) => clock, clockOf: LocalTime.parse),
  (
    type: 'localDateTime',
    wrap: (clock) => '2026-10-31T$clock',
    clockOf: (text) => LocalDateTime.parse(text).time,
  ),
  (
    type: 'offsetDateTime',
    wrap: (clock) => '2026-10-31T$clock+01:00',
    clockOf: (text) => OffsetDateTime.parse(text).dateTime.time,
  ),
  (
    type: 'zonedDateTime',
    wrap: (clock) => '2026-10-31T$clock+01:00[Europe/Amsterdam]',
    clockOf: (text) => ZonedDateTime.parse(text).dateTime.time,
  ),
];

/// The `tryParse` of each of the eight types.
final _parsers = <String, Object? Function(String text)>{
  'date': LocalDate.tryParse,
  'localTime': LocalTime.tryParse,
  'localDateTime': LocalDateTime.tryParse,
  'instant': Instant.tryParse,
  'offsetDateTime': OffsetDateTime.tryParse,
  'zonedDateTime': ZonedDateTime.tryParse,
  'duration': IsoDuration.tryParse,
  'period': Period.tryParse,
};

/// The `parse` of each of the eight types.
final _strictParsers = <String, Object Function(String text)>{
  'date': LocalDate.parse,
  'localTime': LocalTime.parse,
  'localDateTime': LocalDateTime.parse,
  'instant': Instant.parse,
  'offsetDateTime': OffsetDateTime.parse,
  'zonedDateTime': ZonedDateTime.parse,
  'duration': IsoDuration.parse,
  'period': Period.parse,
};

/// Each text that [texts] makes of each of [parts] is no value of any of the eight types.
void _rejectedByAll(List<String> parts, List<String> Function(String part) texts) {
  for (final part in parts) {
    for (final text in texts(part)) {
      for (final MapEntry(key: type, value: tryParse) in _parsers.entries) {
        expect(tryParse(text), isNull, reason: '$type "$text"');
        expect(() => _strictParsers[type]!(text), failsWith(text), reason: '$type "$text"');
      }
    }
  }
}

/// Where a duration or a period has its sign: none, one before the whole, or one before each part.
enum _Sign { none, whole, parts }

/// The clocks of each hour, at some minutes and seconds.
final _clocks = [
  for (var hour = 0; hour < 24; hour++)
    for (final minute in [0, 1, 30, 59])
      for (final second in [0, 1, 59]) (hour: hour, minute: minute, second: second),
];

/// The parts of a duration, each there or not; a fraction only with seconds.
typedef _DurationParts = ({int? days, int? hours, int? minutes, int? seconds, String fraction, _Sign sign});

/// Durations of each combination of parts, of each size and with each sign.
final _durations = <_DurationParts>[
  for (final days in [null, 0, 1, 2])
    for (final hours in [null, 0, 1, 23, 25])
      for (final minutes in [null, 0, 1, 59, 61])
        for (final (seconds, fraction) in _secondsWithFraction)
          for (final sign in _Sign.values)
            (days: days, hours: hours, minutes: minutes, seconds: seconds, fraction: fraction, sign: sign),
];

/// The seconds of a duration, each there or not, with a fraction only when they are there.
final _secondsWithFraction = <(int?, String)>[
  (null, ''),
  for (final seconds in [0, 1, 59, 61])
    for (final fraction in ['', '.5', '.000000001', '.120']) (seconds, fraction),
];

/// The parts of a period, each there or not.
typedef _PeriodParts = ({int? years, int? months, int? weeks, int? days, _Sign sign});

/// Periods of each combination of parts, of each size and with each sign.
final _periods = <_PeriodParts>[
  for (final years in [null, 0, 1, 12])
    for (final months in [null, 0, 1, 12, 13])
      for (final weeks in [null, 0, 1, 2])
        for (final days in [null, 0, 1, 31])
          for (final sign in _Sign.values) (years: years, months: months, weeks: weeks, days: days, sign: sign),
];

/// A text of the [dateParts] and the [timeParts], those not null, with [sign]; null when no part is there.
String? _amount(_Sign sign, List<(int?, String)> dateParts, [List<(int?, String)> timeParts = const []]) {
  final date = _partsText(dateParts, sign);
  final time = _partsText(timeParts, sign);
  if ('$date$time'.isEmpty) {
    return null;
  }

  return '${sign == _Sign.whole ? '-' : ''}P$date${time.isEmpty ? '' : 'T$time'}';
}

/// Each of [parts] that is not null, a value and its designator, with a sign of its own when [sign] says so.
String _partsText(List<(int?, String)> parts, _Sign sign) => [
  for (final (value, designator) in parts)
    if (value != null) '${sign == _Sign.parts ? '-' : ''}$value$designator',
].join();

void _checkDuration(_DurationParts duration) {
  final (:days, :hours, :minutes, :seconds, :fraction, :sign) = duration;
  final text = _amount(sign, [(days, 'D')], [(hours, 'H'), (minutes, 'M'), (seconds, '${fraction}S')]);
  if (text == null) {
    return;
  }

  final whole = (days ?? 0) * 86400 + (hours ?? 0) * 3600 + (minutes ?? 0) * 60 + (seconds ?? 0);
  final nanos = fraction.isEmpty ? 0 : int.parse(fraction.substring(1).padRight(9, '0'));
  final negative = sign != _Sign.none && whole + nanos != 0;
  final expected = IsoDuration.ofSeconds(negative ? -whole : whole, negative ? -nanos : nanos);
  final value = IsoDuration.parse(text);
  expect(value, expected, reason: text);
  expect('$value', _writtenDuration(whole, nanos, negative), reason: text);
}

/// The written form of a duration of [whole] seconds and [nanos]: days, hours, minutes and seconds normalised, `T`
/// only before a time part, and `PT0S` for zero.
String _writtenDuration(int whole, int nanos, bool negative) {
  if (whole == 0 && nanos == 0) {
    return 'PT0S';
  }

  final days = whole ~/ 86400;
  final hours = whole % 86400 ~/ 3600;
  final minutes = whole % 3600 ~/ 60;
  final seconds = whole % 60;
  final fraction = nanos == 0 ? '' : '.${_pad(nanos, 9).replaceFirst(RegExp(r'0+$'), '')}';
  final time = [
    if (hours > 0) '${hours}H',
    if (minutes > 0) '${minutes}M',
    if (seconds > 0 || nanos > 0) '$seconds${fraction}S',
  ].join();
  return '${negative ? '-' : ''}P${days > 0 ? '${days}D' : ''}${time.isEmpty ? '' : 'T$time'}';
}

void _checkPeriod(_PeriodParts period) {
  final (:years, :months, :weeks, :days, :sign) = period;
  final text = _amount(sign, [(years, 'Y'), (months, 'M'), (weeks, 'W'), (days, 'D')]);
  if (text == null) {
    return;
  }

  final allDays = (weeks ?? 0) * 7 + (days ?? 0);
  final factor = sign == _Sign.none ? 1 : -1;
  final value = Period.parse(text);
  expect(value, Period(years: factor * (years ?? 0), months: factor * (months ?? 0), days: factor * allDays));
  final parts = [
    if ((years ?? 0) != 0) '${years}Y',
    if ((months ?? 0) != 0) '${months}M',
    if (allDays != 0) '${allDays}D',
  ].join();
  final written = parts.isEmpty ? 'P0D' : '${sign == _Sign.none ? '' : '-'}P$parts';
  expect('$value', written, reason: text);
}

/// `±HH:MM` of [minutes].
String _offset(int minutes) =>
    '${minutes < 0 ? '-' : '+'}${_pad(minutes.abs() ~/ 60, 2)}:${_pad(minutes.abs() % 60, 2)}';

String _pad(int value, int width) => '$value'.padLeft(width, '0');

/// The seconds since 1970-01-01T00:00:00Z of a clock in UTC, from [DateTime.utc].
int _epochSecond(int year, int month, int day, [int hour = 0]) =>
    DateTime.utc(year, month, day, hour).millisecondsSinceEpoch ~/ 1000;
