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
  group('OffsetDateTime (K2.3)', () {
    test('reads RFC 3339 with an offset, keeps the offset, and writes it back', () {
      final value = OffsetDateTime.parse('2026-10-31T09:30:00+01:00');
      expect(value.dateTime, LocalDateTime(2026, 10, 31, 9, 30));
      expect(value.offsetSeconds, 3600);
      expect(value.offset, const Duration(hours: 1));
      for (final text in [
        '2026-10-31T09:30:00+01:00',
        '2026-10-31T09:30:00-05:30',
        '2026-10-31T09:30:00Z',
        '2026-10-31T09:30:00.123456789+14:00',
        '0001-01-01T00:00:00-14:00',
        '9999-12-31T23:59:59+14:00',
      ]) {
        expect('${OffsetDateTime.parse(text)}', text);
      }

      // UTC is written as Z, and -00:00 is UTC; seconds that are zero are written (K2.13).
      expect('${OffsetDateTime.parse('2026-10-31T09:30:00+00:00')}', '2026-10-31T09:30:00Z');
      expect(OffsetDateTime.parse('2026-10-31t09:30:00-00:00'), OffsetDateTime.parse('2026-10-31T09:30:00z'));
      expect('${OffsetDateTime.parse('2026-10-31T09:30+01:00')}', '2026-10-31T09:30:00+01:00');
    });

    test('rejects other text, no offset, a zone, and an offset with seconds or beyond ±14:00 (K2.14)', () {
      for (final text in [
        '',
        '2026-10-31T09:30:00',
        '2026-10-31T09:30:00+01',
        '2026-10-31T09:30:00+0100',
        '2026-10-31T09:30:00+01:00:',
        '2026-10-31T09:30:00+01:00:60',
        '2026-10-31T09:30:00+18:00:01',
        '2026-10-31T09:30+',
        '2026-10-31T09:30:00+01:00[Europe/Amsterdam]',
        '2026-10-31T09:30:00Z ',
        '2026-10-31T09:30:00+18:01',
        '2026-10-31T09:30:00+14:01',
        '2026-10-31T09:30:00-14:01',
        '2026-10-31T09:30:00+01:00:00',
        '1930-05-01T12:00:00+00:19:32',
        '2026-10-31T09:30:00+01:60',
        '2026-10-31T09:30:00+0a:00',
        '2026-10-31T09:30:00*01:00',
        '2026-02-29T09:30:00Z',
        '2026-10-31T09:30:00.Z',
      ]) {
        expect(OffsetDateTime.tryParse(text), isNull, reason: text);
        expect(() => OffsetDateTime.parse(text), failsWith(text), reason: text);
      }

      expect(() => OffsetDateTime(LocalDateTime(2026, 1, 1), 14 * 3600 + 60), throwsArgumentError);
      expect(() => OffsetDateTime(LocalDateTime(2026, 1, 1), -14 * 3600 - 60), throwsArgumentError);
      expect(() => OffsetDateTime(LocalDateTime(1930, 5, 1), 1172), throwsArgumentError);
    });

    test('rejects the smallest int as offset, whose abs() is itself', () {
      // Not a literal: on the web it cannot be written.
      final smallest = int.parse('-9223372036854775808');
      expect(() => OffsetDateTime(LocalDateTime(2026, 1, 1), smallest), throwsArgumentError);
    }, testOn: 'vm');

    test('is equal by clock and offset, and compares by the moment', () {
      final amsterdam = OffsetDateTime.parse('2026-10-31T09:30:00+01:00');
      final utc = OffsetDateTime.parse('2026-10-31T08:30:00Z');
      expect(amsterdam, isNot(utc));
      expect(amsterdam.isAtSameMomentAs(utc), isTrue);
      expect(amsterdam.compareTo(utc), isNot(0));
      expect(amsterdam.hashCode, OffsetDateTime.parse('2026-10-31T09:30:00+01:00').hashCode);

      final later = OffsetDateTime.parse('2026-10-31T09:00:00Z');
      expect(amsterdam.isBefore(later), isTrue);
      expect(later.isAfter(amsterdam), isTrue);
      expect(amsterdam.compareTo(later), isNegative);
      // Within a second, and across a day and a year.
      expect(
        OffsetDateTime.parse('2026-10-31T08:30:00.000000001Z').isAfter(amsterdam),
        isTrue,
      );
      expect(
        OffsetDateTime.parse('2027-01-01T00:30:00+01:00').isBefore(OffsetDateTime.parse('2026-12-31T23:59:59-01:00')),
        isTrue,
      );
      // At one offset, the clock decides.
      expect(amsterdam.compareTo(OffsetDateTime.parse('2026-10-31T09:30:01+01:00')), isNegative);
      expect(amsterdam.isAtSameMomentAs(OffsetDateTime.parse('2026-10-31T09:30:00+01:00')), isTrue);
    });

    test('is a DateTime in UTC, and comes from one with its offset', () {
      expect(
        OffsetDateTime.parse('2026-10-31T09:30:00.123456789+01:00').toDateTime(),
        DateTime.utc(2026, 10, 31, 8, 30, 0, 123, 456),
      );
      expect(OffsetDateTime.parse('2026-01-01T00:30:00+01:00').toDateTime(), DateTime.utc(2025, 12, 31, 23, 30));
      final local = DateTime(2026, 7, 1, 12);
      final fromLocal = OffsetDateTime.fromDateTime(local);
      expect(fromLocal.offsetSeconds, local.timeZoneOffset.inSeconds);
      expect(fromLocal.toInstant(), Instant.fromDateTime(local));
      expect(fromLocal.toDateTime(), local.toUtc());
      expect('${OffsetDateTime.fromDateTime(DateTime.utc(2026, 7, 1, 12))}', '2026-07-01T12:00:00Z');
    });

    test('reads -00:00 as UTC, without -0 on the web', () {
      final minus = OffsetDateTime.parse('2026-10-31T08:30:00-00:00');
      final utc = OffsetDateTime.parse('2026-10-31T08:30:00Z');
      expect(minus.offsetSeconds.isNegative, isFalse);
      expect(minus, utc);
      expect([minus.compareTo(utc), utc.compareTo(minus)], [0, 0]);
      expect(minus.hashCode, utc.hashCode);
    });

    test('is within the years 0001..9999 in UTC too, and comes from no DateTime beyond them (K2.14)', () {
      // The clock is within them, the moment in UTC is not.
      for (final text in ['0001-01-01T00:00:00+14:00', '0001-01-01T00:30:00+01:00', '9999-12-31T23:59:59-14:00']) {
        expect(OffsetDateTime.tryParse(text), isNull, reason: text);
      }

      expect(() => OffsetDateTime(LocalDateTime(9999, 12, 31, 23), -3600), throwsArgumentError);
      expect(OffsetDateTime.parse('0001-01-01T00:00:00-01:00').toInstant(), Instant.parse('0001-01-01T01:00:00Z'));
      expect(() => OffsetDateTime.fromDateTime(DateTime.utc(10000)), throwsArgumentError);
      expect(() => OffsetDateTime.fromDateTime(DateTime.utc(-1, 12, 31)), throwsArgumentError);
    });
  });
}
