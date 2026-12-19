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
  group('LocalDateTime', () {
    test('reads a date and a time without offset, and writes it back', () {
      final value = LocalDateTime.parse('2026-10-31T09:30:00');
      expect(value, LocalDateTime(2026, 10, 31, 9, 30));
      expect([value.year, value.month, value.day, value.hour, value.minute, value.second], [2026, 10, 31, 9, 30, 0]);
      expect(value.date, LocalDate(2026, 10, 31));
      expect(value.time, LocalTime(9, 30));
      expect(LocalDateTime.of(value.date, value.time), value);
      expect(LocalDateTime.parse('2026-10-31t09:30:00'), value);
      expect(LocalDateTime.parse('2026-10-31T09:30'), value);
      for (final text in ['0001-01-01T00:00:00', '9999-12-31T23:59:59.999999999', '2024-02-29T12:00:00.5']) {
        expect('${LocalDateTime.parse(text)}', text);
      }
    });

    test('rejects other text, an offset, and a date or time that does not exist', () {
      for (final text in [
        '',
        '2026-10-31',
        '2026-10-31T09',
        '2026-10-31T09:30:5',
        '2026-10-31 09:30:00',
        '2026-10-31T09:30:00Z',
        '2026-10-31T09:30:00+01:00',
        '2026-02-30T09:30:00',
        '2026-10-31T24:00:00',
        '2026-10-31T09:30:00.',
        '2026/10/31T09:30:00',
      ]) {
        expect(LocalDateTime.tryParse(text), isNull, reason: text);
        expect(() => LocalDateTime.parse(text), failsWith(text), reason: text);
      }

      expect(() => LocalDateTime(2026, 2, 30), throwsArgumentError);
      expect(() => LocalDateTime(2026, 1, 1, 24), throwsArgumentError);
    });

    test('compares by the date, then the time, and is the clock of a DateTime', () {
      final values = [
        LocalDateTime(2026, 1, 2),
        LocalDateTime(2026, 1, 1, 23, 59),
        LocalDateTime(2025, 12, 31, 23, 59, 59, 999999999),
      ]..sort();
      expect(values, [
        LocalDateTime(2025, 12, 31, 23, 59, 59, 999999999),
        LocalDateTime(2026, 1, 1, 23, 59),
        LocalDateTime(2026, 1, 2),
      ]);
      expect(LocalDateTime(2026, 1, 1).hashCode, LocalDateTime.parse('2026-01-01T00:00:00').hashCode);
      expect(LocalDateTime(2026, 1, 1), isNot(LocalDateTime(2026, 1, 1, 0, 0, 0, 1)));
      expect(
        LocalDateTime.fromDateTime(DateTime.utc(2026, 3, 1, 8, 15, 30, 250)),
        LocalDateTime(2026, 3, 1, 8, 15, 30, 250000000),
      );
      expect(LocalDateTime.fromDateTime(DateTime(2026, 3, 1, 8)), LocalDateTime(2026, 3, 1, 8));
    });

    test('comes from no DateTime beyond the years 0000..9999', () {
      expect(() => LocalDateTime.fromDateTime(DateTime.utc(10000)), throwsArgumentError);
      expect(() => LocalDateTime.fromDateTime(DateTime.utc(-1, 12, 31)), throwsArgumentError);
    });
  });
}
