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

/// Every value of the finite ranges of the dates and times, each read, written back and checked against arithmetic of
/// its own (K2.13, K2.14). A failure is collected rather than expected one by one, so that the millions of checks stay
/// fast; the first ones are shown.
void main() {
  group('every value of', () {
    test('the dates 0001-01-01..9999-12-31, with the day count of DateTime.utc', () {
      final failures = <String>[];
      // The days since 1970-01-01 of 0001-01-01, counted on by one each day.
      var epochDay = DateTime.utc(1).millisecondsSinceEpoch ~/ _millisPerDay;
      for (var year = 1; year <= 9999; year++) {
        for (var month = 1; month <= 12; month++) {
          epochDay = _checkMonth(year, month, epochDay, failures);
        }
      }

      expect(epochDay, DateTime.utc(10000).millisecondsSinceEpoch ~/ _millisPerDay);
      expect(failures.take(10), isEmpty, reason: '${failures.length} failures');
    });

    test('the 86 400 seconds of a day, as a time and as a moment in UTC', () {
      final failures = <String>[];
      final midnight = DateTime.utc(2026, 10, 31).millisecondsSinceEpoch ~/ 1000;
      for (var secondOfDay = 0; secondOfDay < 86400; secondOfDay++) {
        final clock = '${_pad(secondOfDay ~/ 3600, 2)}:${_pad(secondOfDay ~/ 60 % 60, 2)}:${_pad(secondOfDay % 60, 2)}';
        final time = LocalTime.tryParse(clock);
        _checkRead(clock, (time?.nanosecondOfDay, '$time'), (secondOfDay * 1000000000, clock), failures);
        final text = '2026-10-31T${clock}Z';
        final instant = Instant.tryParse(text);
        _checkRead(text, (instant?.epochSecond, '$instant'), (midnight + secondOfDay, text), failures);
      }

      expect(failures.take(10), isEmpty, reason: '${failures.length} failures');
    });

    test('the texts ±00:00..±99:99, of which the whole minutes within ±14:00 are offsets', () {
      final failures = <String>[];
      var offsets = 0;
      for (final sign in ['+', '-']) {
        for (var hours = 0; hours < 100; hours++) {
          for (var minutes = 0; minutes < 100; minutes++) {
            final offset = (sign: sign, hours: hours, minutes: minutes);
            offsets += _checkOffset(offset, failures) ? 1 : 0;
          }
        }
      }

      // Each minute from -14:00 to +14:00, with +00:00 and -00:00 both.
      expect(offsets, 2 * (14 * 60 + 1));
      expect(failures.take(10), isEmpty, reason: '${failures.length} failures');
    });
  });
}

const _millisPerDay = 86400000;

/// The days of each month in a year that is no leap year.
const _monthLengths = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

/// The noon of 2026-10-31 in UTC, in seconds since 1970-01-01T00:00:00Z.
final _noon = DateTime.utc(2026, 10, 31, 12).millisecondsSinceEpoch ~/ 1000;

/// Checks each day of [month] of [year], of which the first is [epochDay] days since 1970-01-01, and the day after its
/// last, and gives the day count of the first day of the next month.
int _checkMonth(int year, int month, int epochDay, List<String> failures) {
  if (DateTime.utc(year, month).millisecondsSinceEpoch ~/ _millisPerDay != epochDay) {
    failures.add('the day count of $year-$month');
  }

  final length = month == 2 && _isLeap(year) ? 29 : _monthLengths[month - 1];
  for (var day = 1; day <= length; day++) {
    final text = '${_pad(year, 4)}-${_pad(month, 2)}-${_pad(day, 2)}';
    final date = LocalDate.tryParse(text);
    _checkRead(text, (date?.year, date?.month, date?.day, '$date'), (year, month, day, text), failures);
    final instant = Instant.tryParse('${text}T00:00:00Z');
    _checkRead('${text}T00:00:00Z', instant?.epochSecond, (epochDay + day - 1) * 86400, failures);
  }

  if (LocalDate.tryParse('${_pad(year, 4)}-${_pad(month, 2)}-${_pad(length + 1, 2)}') != null) {
    failures.add('day ${length + 1} of $year-$month');
  }

  return epochDay + length;
}

/// Whether [year] has a February 29: each fourth year, but not each hundredth, but each four hundredth.
bool _isLeap(int year) => year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);

/// Adds [text] to [failures] when what was [read] of it is not what was [expected].
void _checkRead(String text, Object? read, Object expected, List<String> failures) {
  if (read != expected) {
    failures.add(text);
  }
}

/// Checks a clock at the offset `±HH:MM` of [offset], also when it is none, and gives whether it is one.
bool _checkOffset(({String sign, int hours, int minutes}) offset, List<String> failures) {
  final (:sign, :hours, :minutes) = offset;
  final suffix = '$sign${_pad(hours, 2)}:${_pad(minutes, 2)}';
  final text = '2026-10-31T12:00:00$suffix';
  if (minutes >= 60 || hours * 60 + minutes > 14 * 60) {
    final accepted = (OffsetDateTime.tryParse(text), Instant.tryParse(text));
    _checkRead('accepted $text', accepted, (null, null), failures);
    return false;
  }

  final seconds = (sign == '-' ? -1 : 1) * (hours * 3600 + minutes * 60);
  final written = seconds == 0 ? '2026-10-31T12:00:00Z' : text;
  final value = OffsetDateTime.tryParse(text);
  _checkRead(text, (value?.offsetSeconds, '$value'), (seconds, written), failures);
  _checkRead('the moment of $text', Instant.tryParse(text)?.epochSecond, _noon - seconds, failures);
  final zoned = ZonedDateTime.tryParse('$text[$suffix]');
  final zone = seconds == 0 ? '+00:00' : suffix;
  _checkRead('$text[$suffix]', (zoned?.offsetSeconds, '$zoned'), (seconds, '$written[$zone]'), failures);
  return true;
}

String _pad(int value, int width) => '$value'.padLeft(width, '0');
