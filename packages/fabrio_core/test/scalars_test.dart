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
  group('Decimal (K2.1, K2.2)', () {
    test('is canonical, so equal numbers are equal values', () {
      expect(Decimal.parse('1.50'), Decimal.parse('1.5'));
      expect(Decimal.parse('007.250').value, '7.25');
      expect(Decimal.parse('-0.0').value, '0');
      expect(Decimal.parse('-1.5').value, '-1.5');
      expect(Decimal.parse(' +2 ').value, '2');
      expect(Decimal.parse('1.25e2').value, '125');
      expect(Decimal.parse('125e-4').value, '0.0125');
      expect(Decimal.parse('1e3').value, '1000');
      expect(Decimal.tryParse('1,5'), isNull);
      // The exponent is at most ±1000: a few bytes never become a string of any length.
      expect(Decimal.parse('1e1000').value, '1${'0' * 1000}');
      expect(Decimal.parse('1e-1000').value, '0.${'0' * 999}1');
      for (final text in ['1e1001', '1e-1001', '1e99999999999999999999', '1e1000000000']) {
        expect(Decimal.tryParse(text), isNull, reason: text);
      }
      expect(() => Decimal.parse('NaN'), throwsFormatException);
    });

    test('a JSON number keeps its value: 0.1 stays 0.1', () {
      expect(Decimal.fromNum(0.1).value, '0.1');
      expect(Decimal.fromNum(12).value, '12');
      expect(() => Decimal.fromNum(double.infinity), throwsFormatException);
      expect(Decimal.parse('12.5').toNum(), 12.5);
    });

    test('fits decimal(p,s): at most s digits after the point, and p - s before it', () {
      expect(Decimal.parse('12.345').fits(8, 3), isTrue);
      expect(Decimal.parse('12.3456').fits(8, 3), isFalse);
      expect(Decimal.parse('123456.7').fits(8, 3), isFalse);
      expect(Decimal.parse('-0.001').fits(8, 3), isTrue);
      expect(Decimal.parse('0').fits(2, 2), isTrue);
      expect(Decimal.parse('1.5').fits(2, 2), isFalse);
    });

    test('compares by value, exactly', () {
      int compare(String a, String b) => Decimal.parse(a).compareTo(Decimal.parse(b)).sign;
      expect(compare('1.5', '1.50'), 0);
      expect(compare('0', '-0'), 0);
      expect(compare('2', '10'), -1);
      expect(compare('10', '9.99'), 1);
      expect(compare('0.1', '0.09'), 1);
      expect(compare('0.1', '0.10000000000000000001'), -1);
      expect(compare('-1', '0'), -1);
      expect(compare('0', '-0.001'), 1);
      expect(compare('-2', '-10'), 1);
      expect(compare('-0.5', '-0.25'), -1);
      expect(compare('123456789012345678901234567890.5', '123456789012345678901234567890.4'), 1);
    });
  });

  group('IsoDuration (K2.5)', () {
    test('days, hours, minutes and seconds only', () {
      expect(IsoDuration.tryParse('P1DT2H30M'), const Duration(days: 1, hours: 2, minutes: 30));
      expect(IsoDuration.tryParse('PT0.5S'), const Duration(milliseconds: 500));
      expect(IsoDuration.tryParse('-PT1H'), const Duration(hours: -1));
      // java.time.Duration writes nanoseconds; they round to microseconds.
      expect(IsoDuration.tryParse('PT0.123456789S'), const Duration(microseconds: 123457));
      expect(IsoDuration.tryParse('PT0.0000005S'), const Duration(microseconds: 1));
      expect(IsoDuration.tryParse('PT0.9999995S'), const Duration(seconds: 1));
      expect(IsoDuration.tryParse('-PT0.0000015S'), const Duration(microseconds: -2));
      for (final text in ['P1Y', 'P1M', 'P', '-P', 'PT', 'P1DT', 'PT.5S', 'PT1.S']) {
        expect(IsoDuration.tryParse(text), isNull, reason: text);
      }
    });

    test('at most 2^53 µs, some 285 years, on the VM and on the web alike', () {
      const max = 9007199254740992;
      expect(IsoDuration.tryParse('PT9007199254.740992S'), const Duration(microseconds: max));
      expect(IsoDuration.tryParse('-PT9007199254.740992S'), const Duration(microseconds: -max));
      expect(IsoDuration.tryParse('P104249DT23H47M34.740992S'), const Duration(microseconds: max));
      expect(IsoDuration.tryParse('PT2501999H'), const Duration(hours: 2501999));
      for (final text in [
        'PT9007199254.740993S',
        'PT9007199254.7409925S',
        'PT9007199255S',
        'P104250D',
        'PT2502000H',
        'P104249DT23H47M34.740993S',
        'PT150119988M',
        'P104249DT24H',
        'P999999999999999999999999D',
        'PT1${'0' * 310}S',
      ]) {
        expect(IsoDuration.tryParse(text), isNull, reason: text);
      }
    });

    test('formats each part that is not zero', () {
      expect(IsoDuration.format(const Duration(days: 1, hours: 2, minutes: 30)), 'P1DT2H30M');
      expect(IsoDuration.format(const Duration(milliseconds: 1500)), 'PT1.5S');
      expect(IsoDuration.format(const Duration(seconds: 7)), 'PT7S');
      expect(IsoDuration.format(const Duration(minutes: -5)), '-PT5M');
      expect(IsoDuration.format(Duration.zero), 'PT0S');
    });
  });

  group('LocalDate', () {
    test('exists, and reads and writes YYYY-MM-DD', () {
      expect(LocalDate.parse('2026-01-09'), LocalDate(2026, 1, 9));
      expect('${LocalDate(812, 3, 4)}', '0812-03-04');
      expect(() => LocalDate(2026, 2, 30), throwsArgumentError);
      // Only a year that YYYY-MM-DD can write: each comes back from its text.
      for (final date in [LocalDate(0, 1, 1), LocalDate(9999, 12, 31)]) {
        expect(LocalDate.parse('$date'), date);
      }
      expect(() => LocalDate(-1, 1, 1), throwsArgumentError);
      expect(() => LocalDate(10000, 1, 1), throwsArgumentError);
      expect(LocalDate.tryParse('2026-1-9'), isNull);
      expect(() => LocalDate.parse('2026-02-30'), throwsFormatException);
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
