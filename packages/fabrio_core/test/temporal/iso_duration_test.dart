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

void main() {
  group('IsoDuration (K2.5)', () {
    test('reads days, hours, minutes and seconds to the nanosecond, and writes them back', () {
      for (final (text, written) in [
        ('P1DT2H30M', 'P1DT2H30M'),
        ('PT26H', 'P1DT2H'),
        ('PT0S', 'PT0S'),
        ('P0D', 'PT0S'),
        ('PT0.000000001S', 'PT0.000000001S'),
        ('PT0.120S', 'PT0.12S'),
        ('-PT1M30S', '-PT1M30S'),
        ('PT-1M-30S', '-PT1M30S'),
        ('PT-0.5S', '-PT0.5S'),
        ('P1D', 'P1D'),
        ('PT90M', 'PT1H30M'),
        ('PT9223372036.854775807S', 'P106751DT23H47M16.854775807S'),
        ('-P106751DT23H47M16.854775807S', '-P106751DT23H47M16.854775807S'),
      ]) {
        expect('${IsoDuration.parse(text)}', written, reason: text);
      }

      final half = IsoDuration.parse('-PT1.5S');
      expect([half.seconds, half.nanosecond], [-1, -500000000]);
      expect(half.isNegative, isTrue);
      expect(half.toDuration(), const Duration(milliseconds: -1500));
      expect(IsoDuration.fromDuration(const Duration(microseconds: -1500001)), IsoDuration.ofSeconds(-1, -500001000));
      expect(IsoDuration.ofSeconds(-2, 500000000), half);
      expect(IsoDuration.ofSeconds(1, -1), IsoDuration.parse('PT0.999999999S'));
      expect(IsoDuration.parse('PT1H').compareTo(IsoDuration.parse('PT59M60S')), 0);
      expect(IsoDuration.parse('-PT1S').compareTo(IsoDuration.parse('PT0.1S')), isNegative);
    });

    test('rejects other text, years, months, weeks, parts of two signs, and beyond 64 bits of nanoseconds', () {
      for (final text in [
        '',
        'P',
        '-P',
        'PT',
        'P1DT',
        'PT.5S',
        'PT1.S',
        'PT0.0000000001S',
        'PT1.5M',
        'P1Y',
        'P1M',
        'P1W',
        'PT1M-30S',
        '-PT-1S',
        'P1H',
        'PT1D',
        'PT1S1M',
        'P1DT1H1H',
        'pt1s',
        'PT+1S',
        ' PT1S',
        'PT9223372036.854775808S',
        'P106752D',
        'PT2562048H',
        'P999999999999999999999999D',
        'PT1${'0' * 310}S',
      ]) {
        expect(IsoDuration.tryParse(text), isNull, reason: text);
        expect(() => IsoDuration.parse(text), failsWith(text), reason: text);
      }

      expect(() => IsoDuration.ofSeconds(9223372036, 854775808), throwsArgumentError);
      expect(IsoDuration.ofSeconds(9223372037, -145224193), IsoDuration.ofSeconds(9223372036, 854775807));
    });

    test('rejects the ints at the ends of 64 bits, where abs() and a carry wrap around', () {
      // Not literals: on the web they cannot be written.
      final smallest = int.parse('-9223372036854775808');
      final largest = int.parse('9223372036854775807');
      expect(() => IsoDuration.ofSeconds(smallest), throwsArgumentError);
      expect(() => IsoDuration.ofSeconds(largest, 1000000000), throwsArgumentError);
      expect(() => IsoDuration.ofSeconds(0, smallest), throwsArgumentError);
    }, testOn: 'vm');

    test('reads a negative amount whose seconds or nanoseconds are zero without -0, also on the web', () {
      for (final (text, value) in [
        ('-PT1S', IsoDuration.ofSeconds(-1)),
        ('-PT0.5S', IsoDuration.ofSeconds(0, -500000000)),
        ('PT-0S', IsoDuration.zero),
        ('-P1D', IsoDuration.ofSeconds(-86400)),
      ]) {
        final parsed = IsoDuration.parse(text);
        expect(parsed, value, reason: text);
        expect([parsed.compareTo(value), value.compareTo(parsed)], [0, 0], reason: text);
        expect(parsed.hashCode, value.hashCode, reason: text);
      }

      expect(IsoDuration.parse('-PT1S').nanosecond.isNegative, isFalse);
      expect(IsoDuration.parse('-PT0.5S').seconds.isNegative, isFalse);
    });

    test('comes from a Duration within ±9 223 372 036.854775807 s only', () {
      expect(() => IsoDuration.fromDuration(const Duration(days: 106752)), throwsArgumentError);
      expect(() => IsoDuration.fromDuration(const Duration(days: -106752)), throwsArgumentError);
      expect(IsoDuration.fromDuration(const Duration(days: 106751)), IsoDuration.parse('P106751D'));
    });
  });
}
