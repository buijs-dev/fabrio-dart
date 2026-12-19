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
  group('Instant (K2.3)', () {
    test('reads any offset, and writes the point in time in UTC with Z', () {
      for (final (text, written) in [
        ('2026-10-31T08:30:00Z', '2026-10-31T08:30:00Z'),
        ('2026-10-31T09:30:00+01:00', '2026-10-31T08:30:00Z'),
        ('2026-10-31T08:30:00.500Z', '2026-10-31T08:30:00.5Z'),
        ('2026-10-31T08:30z', '2026-10-31T08:30:00Z'),
        ('2026-10-31T08:30:00-00:00', '2026-10-31T08:30:00Z'),
        ('2026-01-01T00:30:00+01:00', '2025-12-31T23:30:00Z'),
        ('1969-12-31T23:59:59.999999999Z', '1969-12-31T23:59:59.999999999Z'),
        ('1930-05-01T12:00:00+00:20', '1930-05-01T11:40:00Z'),
        ('0001-01-01T00:00:00Z', '0001-01-01T00:00:00Z'),
        ('2026-10-31T23:30:00-14:00', '2026-11-01T13:30:00Z'),
        ('9999-12-31T23:59:59.999999999Z', '9999-12-31T23:59:59.999999999Z'),
      ]) {
        expect('${Instant.parse(text)}', written, reason: text);
      }

      final value = Instant.parse('1970-01-01T00:00:01.000000002Z');
      expect([value.epochSecond, value.nanosecond], [1, 2]);
      expect(Instant.parse('1969-12-31T23:59:59.5Z').epochSecond, -1);
    });

    test('rejects other text, no offset, and a moment outside the years 0001..9999 in UTC (K2.14)', () {
      for (final text in [
        '',
        '2026-10-31',
        '2026-10-31T08:30:00',
        '2026-10-31T08:30:00+01',
        '2026-10-31T08:30:00Z[UTC]',
        '2026-10-31T08:30:00.1234567890Z',
        '2026-10-31T24:00:00Z',
        '0001-01-01T00:30:00+01:00',
        '0000-01-01T00:00:00Z',
        '1930-05-01T12:00:00+00:19:32',
        '2026-10-31T08:30:00+14:01',
        '9999-12-31T23:30:00-01:00',
      ]) {
        expect(Instant.tryParse(text), isNull, reason: text);
        expect(() => Instant.parse(text), failsWith(text), reason: text);
      }

      expect(() => Instant.fromEpochSecond(0, 1000000000), throwsArgumentError);
      expect(() => Instant.fromEpochSecond(253402300800), throwsArgumentError);
      expect(() => Instant.fromEpochSecond(-62135596801), throwsArgumentError);
      expect('${Instant.fromEpochSecond(-62135596800)}', '0001-01-01T00:00:00Z');
    });

    test('compares by the moment, and is a DateTime', () {
      final a = Instant.parse('2026-10-31T09:30:00+01:00');
      final b = Instant.parse('2026-10-31T08:30:00Z');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.isBefore(Instant.parse('2026-10-31T08:30:00.000000001Z')), isTrue);
      expect(Instant.parse('1969-12-31T23:59:59.5Z').isBefore(Instant.parse('1970-01-01T00:00:00Z')), isTrue);
      expect(a.toDateTime(), DateTime.utc(2026, 10, 31, 8, 30));
      final now = DateTime.utc(1969, 7, 20, 20, 17, 40, 123);
      expect(Instant.fromDateTime(now).toDateTime(), now);
      expect('${Instant.fromDateTime(now)}', '1969-07-20T20:17:40.123Z');
    });

    test('is now, and comes from a DateTime within the years 0001..9999 only', () {
      final before = Instant.fromDateTime(DateTime.now());
      final now = Instant.now();
      final after = Instant.fromDateTime(DateTime.now());
      expect(now.isBefore(before) || now.isAfter(after), isFalse);
      expect(after.isAfter(before) || after == before, isTrue);
      expect(() => Instant.fromDateTime(DateTime.utc(10000)), throwsArgumentError);
      expect(() => Instant.fromDateTime(DateTime.utc(-1, 12, 31, 23, 59, 59)), throwsArgumentError);
    });

    test('comes from a DateTime before 1970 to the microsecond', () {
      final value = Instant.fromDateTime(DateTime.utc(1969, 12, 31, 23, 59, 59, 0, 1));
      expect('$value', '1969-12-31T23:59:59.000001Z');
      expect([value.epochSecond, value.nanosecond], [-1, 1000]);
    }, testOn: 'vm');
  });
}
