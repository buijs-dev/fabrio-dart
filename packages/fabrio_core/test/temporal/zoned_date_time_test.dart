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
  group('ZonedDateTime (K2.3)', () {
    test('reads RFC 3339 with a zone of RFC 9557, keeps the zone, and writes it back', () {
      final value = ZonedDateTime.parse('2026-10-31T09:30:00+01:00[Europe/Amsterdam]');
      expect(value.dateTime, LocalDateTime(2026, 10, 31, 9, 30));
      expect(value.offsetSeconds, 3600);
      expect(value.offset, const Duration(hours: 1));
      expect(value.zone, 'Europe/Amsterdam');
      expect(value.offsetDateTime, OffsetDateTime.parse('2026-10-31T09:30:00+01:00'));
      for (final text in [
        '2026-10-31T09:30:00+01:00[Europe/Amsterdam]',
        '2026-10-31T09:30:00Z[UTC]',
        '2026-10-31T09:30:00.5-03:00[America/Argentina/Buenos_Aires]',
        '2026-10-31T09:30:00-10:00[Etc/GMT+10]',
        '2026-10-31T09:30:00+05:45[Asia/Kathmandu]',
        '2026-10-31T09:30:00-05:00[America/Port-au-Prince]',
        '2026-10-31T09:30:00+01:00[+01:00]',
        '2026-10-31T09:30:00+01:00[.a]',
        '2026-10-31T09:30:00Z[GMT+0]',
        '2026-10-31T09:30:00Z[+00:00]',
        '2026-10-31T09:30:00+14:00[Pacific/Kiritimati]',
        // RFC 9557 sets no length of a part: whether the name exists is for the server (K2.15).
        '2026-10-31T09:30:00+01:00[Abcdefghijklmnopqrstu/Vwxyz]',
        '0001-01-01T00:00:00-01:00[-01:00]',
      ]) {
        expect('${ZonedDateTime.parse(text)}', text);
      }
    });

    test('reads the forms that are no written form, and writes the written one (K2.13)', () {
      for (final (text, written) in [
        ('2026-10-31T09:30+01:00[Europe/Amsterdam]', '2026-10-31T09:30:00+01:00[Europe/Amsterdam]'),
        ('2026-10-31T09:30:00+01:00', '2026-10-31T09:30:00+01:00[+01:00]'),
        ('2026-10-31T08:30:00Z', '2026-10-31T08:30:00Z[+00:00]'),
        ('2026-10-31T09:30:00-00:00', '2026-10-31T09:30:00Z[+00:00]'),
        ('2026-10-31T09:30:00+01:00[UTC+01:00]', '2026-10-31T09:30:00+01:00[+01:00]'),
        ('2026-10-31T09:30:00+01:00[GMT+01:00]', '2026-10-31T09:30:00+01:00[+01:00]'),
        ('2026-10-31T09:30:00+01:00[UT+01:00]', '2026-10-31T09:30:00+01:00[+01:00]'),
        ('2026-10-31T08:30:00Z[UTC+00:00]', '2026-10-31T08:30:00Z[+00:00]'),
        ('2026-10-31T09:30:00+01:00[!Europe/Amsterdam]', '2026-10-31T09:30:00+01:00[Europe/Amsterdam]'),
        ('2026-10-31T09:30:00+01:00[Europe/Amsterdam][u-ca=iso8601]', '2026-10-31T09:30:00+01:00[Europe/Amsterdam]'),
        ('2026-10-31T09:30:00+01:00[Europe/Amsterdam][!u-ca=iso8601]', '2026-10-31T09:30:00+01:00[Europe/Amsterdam]'),
        (
          '2026-10-31T09:30:00+01:00[Europe/Amsterdam][x-note=a][_k=b-c]',
          '2026-10-31T09:30:00+01:00[Europe/Amsterdam]',
        ),
        ('2026-10-31t09:30:00z[UTC]', '2026-10-31T09:30:00Z[UTC]'),
      ]) {
        expect('${ZonedDateTime.parse(text)}', written, reason: text);
      }

      expect(ZonedDateTime(LocalDateTime(2026, 1, 1), 3600).zone, '+01:00');
      expect(ZonedDateTime(LocalDateTime(2026, 1, 1), 3600, 'UTC+01:00').zone, '+01:00');
    });

    test('rejects other text, no zone, a zone RFC 9557 does not allow, and other suffixes', () {
      for (final text in [
        '',
        '2026-10-31T09:30:00[Europe/Amsterdam]',
        '2026-10-31T09:30:00+01:00[+02:00]',
        '2026-10-31T09:30:00+01:00[UTC+02:00]',
        '2026-10-31T09:30:00+01:00 ',
        '2026-10-31T09:30:00+01:00[Europe/Amsterdam][u-ca=japanese]',
        '2026-10-31T09:30:00+01:00[Europe/Amsterdam][!x-note=a]',
        '2026-10-31T09:30:00+01:00[Europe/Amsterdam][X-note=a]',
        '2026-10-31T09:30:00+01:00[Europe/Amsterdam][x-note=]',
        '2026-10-31T09:30:00+01:00[Europe/Amsterdam][x-note]',
        '2026-10-31T09:30:00+01:00[Europe/Amsterdam][x-note=a',
        '2026-10-31T09:30:00+01:00[Europe/Amsterdam]x',
        '2026-10-31T09:30:00+01:00[!!Europe/Amsterdam]',
        '2026-10-31T09:30:00+01:00[]',
        '2026-10-31T09:30:00+01:00[Europe/Amsterdam',
        '2026-10-31T09:30:00+01:00Europe/Amsterdam]',
        '2026-10-31T09:30:00+01:00[Europe//Amsterdam]',
        '2026-10-31T09:30:00+01:00[/Europe]',
        '2026-10-31T09:30:00+01:00[Europe/]',
        '2026-10-31T09:30:00+01:00[1Europe]',
        '2026-10-31T09:30:00+01:00[-Europe]',
        '2026-10-31T09:30:00+01:00[Europe Amsterdam]',
        '2026-10-31T09:30:00+01:00[+01:00:00]',
        '1930-05-01T12:00:00+00:19:32[Europe/Amsterdam]',
        '1930-05-01T12:00:00+00:19:32[+00:19:32]',
        '2026-10-31T09:30:00+14:30[+14:30]',
        '2026-10-31T09:30:00+01:00[.]',
        '2026-10-31T09:30:00+01:00[..]',
        '2026-10-31T09:30:00+01:00[+01]',
        '2026-10-31T09:30:00+01:00[+19:00]',
        '2026-10-31T09:30:00+01:00[Europe/Amstérdam]',
        '2026-02-30T09:30:00+01:00[Europe/Amsterdam]',
        '2026-10-31T09:30:00+19:00[Europe/Amsterdam]',
      ]) {
        expect(ZonedDateTime.tryParse(text), isNull, reason: text);
        expect(() => ZonedDateTime.parse(text), failsWith(text), reason: text);
      }

      final clock = LocalDateTime(2026, 1, 1);
      expect(() => ZonedDateTime(clock, 3600, 'Europe Amsterdam'), throwsArgumentError);
      expect(() => ZonedDateTime(clock, 3600, '+02:00'), throwsArgumentError);
      expect(() => ZonedDateTime(clock, 14 * 3600 + 60, 'Pacific/Kiritimati'), throwsArgumentError);
      expect(() => ZonedDateTime(clock, -14 * 3600 - 60), throwsArgumentError);
      expect(() => ZonedDateTime(clock, 1172, 'Europe/Amsterdam'), throwsArgumentError);
      expect(
        ZonedDateTime(clock, 3600, 'Europe/Amsterdam'),
        ZonedDateTime.parse('2026-01-01T00:00:00+01:00[Europe/Amsterdam]'),
      );
    });

    test('rejects the smallest int as offset, whose abs() is itself', () {
      // Not a literal: on the web it cannot be written.
      final smallest = int.parse('-9223372036854775808');
      expect(() => ZonedDateTime(LocalDateTime(2026, 1, 1), smallest), throwsArgumentError);
      expect(() => ZonedDateTime(LocalDateTime(2026, 1, 1), smallest, 'Europe/Amsterdam'), throwsArgumentError);
    }, testOn: 'vm');

    test('is equal by clock, offset and zone, and compares by the moment', () {
      final amsterdam = ZonedDateTime.parse('2026-10-31T09:30:00+01:00[Europe/Amsterdam]');
      final paris = ZonedDateTime.parse('2026-10-31T09:30:00+01:00[Europe/Paris]');
      final london = ZonedDateTime.parse('2026-10-31T08:30:00Z[Europe/London]');
      expect(amsterdam, isNot(paris));
      expect(amsterdam.isAtSameMomentAs(paris) && amsterdam.isAtSameMomentAs(london), isTrue);
      expect(amsterdam.compareTo(paris), isNegative);
      expect(amsterdam.compareTo(london), isPositive);
      expect(amsterdam.compareTo(ZonedDateTime.parse('2026-10-31T09:30:00+01:00[Europe/Amsterdam]')), 0);
      expect(amsterdam.hashCode, ZonedDateTime.parse('2026-10-31T09:30:00+01:00[Europe/Amsterdam]').hashCode);
      final later = ZonedDateTime.parse('2026-10-31T09:00:00Z[UTC]');
      expect(amsterdam.isBefore(later) && later.isAfter(amsterdam), isTrue);
      expect(later.compareTo(amsterdam), isPositive);
      expect(amsterdam.toDateTime(), DateTime.utc(2026, 10, 31, 8, 30));
      expect(amsterdam.toInstant(), Instant.parse('2026-10-31T08:30:00Z'));
    });

    test('reads a fixed zone with suffix tags, and -00:00 without -0 on the web', () {
      for (final text in [
        '2026-10-31T09:30:00+01:00[+01:00][u-ca=iso8601]',
        '2026-10-31T09:30:00+01:00[UTC+01:00][x-note=a]',
        '2026-10-31T09:30:00+01:00[!+01:00]',
      ]) {
        expect('${ZonedDateTime.parse(text)}', '2026-10-31T09:30:00+01:00[+01:00]', reason: text);
      }

      final minus = ZonedDateTime.parse('2026-10-31T08:30:00-00:00[UTC]');
      final utc = ZonedDateTime.parse('2026-10-31T08:30:00Z[UTC]');
      expect(minus.offsetSeconds.isNegative, isFalse);
      expect([minus.compareTo(utc), utc.compareTo(minus)], [0, 0]);
    });

    test('rejects suffix tags without a zone before them, which K2.13 does not read', () {
      for (final text in [
        '2026-10-31T09:30:00+01:00[u-ca=iso8601]',
        '2026-10-31T09:30:00+01:00[x-note=a]',
        '2026-10-31T09:30:00+01:00[+02:00][u-ca=iso8601]',
      ]) {
        expect(ZonedDateTime.tryParse(text), isNull, reason: text);
      }
    });

    test('is within the years 0001..9999 in UTC too (K2.14)', () {
      // The clock is within them, the moment in UTC is not.
      for (final text in ['0001-01-01T00:00:00+14:00[+14:00]', '9999-12-31T23:59:59-14:00[Etc/GMT+14]']) {
        expect(ZonedDateTime.tryParse(text), isNull, reason: text);
      }

      expect(() => ZonedDateTime(LocalDateTime(1, 1, 1), 3600, 'Europe/Amsterdam'), throwsArgumentError);
      expect(
        ZonedDateTime.parse('9999-12-31T23:59:59+01:00[+01:00]').toInstant(),
        Instant.parse('9999-12-31T22:59:59Z'),
      );
    });
  });
}
