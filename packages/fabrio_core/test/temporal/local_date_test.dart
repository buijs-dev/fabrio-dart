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

void main() {
  group('LocalDate', () {
    test('exists, and reads and writes YYYY-MM-DD', () {
      expect(LocalDate.parse('2026-01-09'), LocalDate(2026, 1, 9));
      expect('${LocalDate(812, 3, 4)}', '0812-03-04');
      expect(() => LocalDate(2026, 2, 30), throwsArgumentError);
      // Only a year within 0001..9999 (K2.14): each comes back from its text.
      for (final date in [LocalDate(1, 1, 1), LocalDate(9999, 12, 31)]) {
        expect(LocalDate.parse('$date'), date);
      }
      expect(() => LocalDate(0, 1, 1), throwsArgumentError);
      expect(() => LocalDate(-1, 1, 1), throwsArgumentError);
      expect(LocalDate.tryParse('0000-01-01'), isNull);
      expect(() => LocalDate(10000, 1, 1), throwsArgumentError);
      expect(LocalDate.tryParse('2026-1-9'), isNull);
      expect(() => LocalDate.parse('2026-02-30'), throwsFormatException);
    });

    test('validates leap years and month lengths', () {
      for (final text in [
        '0004-02-29',
        '2000-02-29',
        '2024-02-29',
        '2026-01-31',
        '2026-04-30',
        '2026-06-30',
        '2026-09-30',
        '2026-11-30',
        '2026-12-31',
      ]) {
        final date = LocalDate.parse(text);
        expect('$date', text);
      }

      for (final (year, month, day) in [
        (1900, 2, 29),
        (2100, 2, 29),
        (2025, 2, 29),
        (2026, 0, 1),
        (2026, 13, 1),
        (2026, 1, 0),
        (2026, 4, 31),
        (2026, 6, 31),
        (2026, 9, 31),
        (2026, 11, 31),
      ]) {
        expect(() => LocalDate(year, month, day), throwsArgumentError, reason: '$year-$month-$day');
      }
    });

    test('rejects malformed date text and preserves source on FormatException', () {
      for (final text in [
        '',
        '2026-1-9',
        ' 2026-01-09',
        '2026-01-09 ',
        '2026-01-09\n',
        '2026/01/09',
        '202a-01-09',
        '2026-0/-09',
        '2026-01-0:',
        '2026-01-09T00:00:00Z',
        '1900-02-29',
        '2026-00-01',
        '2026-13-01',
        '2026-01-00',
        '2026-04-31',
      ]) {
        expect(LocalDate.tryParse(text), isNull, reason: text);
        expect(
          () => LocalDate.parse(text),
          throwsA(isA<FormatException>().having((e) => e.source, 'source', text)),
          reason: text,
        );
      }
    });

    test('compares by day, and is midnight UTC as a moment', () {
      final dates = [LocalDate(2026, 3, 1), LocalDate(2025, 12, 31), LocalDate(2026, 2, 28)]..sort();
      expect(dates, [LocalDate(2025, 12, 31), LocalDate(2026, 2, 28), LocalDate(2026, 3, 1)]);
      expect(LocalDate(2026, 3, 1).compareTo(LocalDate(2026, 3, 1)), 0);
      // The year decides first, then the month, then the day.
      expect(LocalDate(2025, 12, 31).compareTo(LocalDate(2026, 1, 1)), isNegative);
      expect(LocalDate(2026, 2, 28).compareTo(LocalDate(2026, 1, 31)), isPositive);
      expect(LocalDate(2026, 1, 2).compareTo(LocalDate(2026, 1, 3)), isNegative);
      expect(LocalDate(2026, 3, 1).toDateTimeUtc(), DateTime.utc(2026, 3, 1));
      expect(LocalDate(2026, 3, 1).hashCode, LocalDate(2026, 3, 1).hashCode);
      expect(LocalDate(2026, 3, 1), isNot(LocalDate(2026, 3, 2)));
    });
  });
}
