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
  group('LocalTime', () {
    test('reads HH:MM:SS and a fraction of up to nine digits, and writes it back', () {
      expect(LocalTime.parse('09:30:00'), LocalTime(9, 30));
      // Seconds that are zero may be left out, and are written (K2.13).
      expect(LocalTime.parse('09:30'), LocalTime(9, 30));
      expect('${LocalTime.parse('09:30')}', '09:30:00');
      expect(LocalTime.parse('23:59:59.999999999'), LocalTime(23, 59, 59, 999999999));
      expect(LocalTime.parse('00:00:00.5').nanosecond, 500000000);
      for (final text in ['00:00:00', '09:30:05', '23:59:59.999999999', '12:00:00.1', '12:00:00.000001']) {
        expect('${LocalTime.parse(text)}', text);
      }

      // A fraction is written without trailing zeros (K2.13).
      expect('${LocalTime.parse('12:00:00.120')}', '12:00:00.12');
      expect('${LocalTime.parse('12:00:00.000')}', '12:00:00');
    });

    test('rejects other text, an offset and a time that does not exist', () {
      for (final text in [
        '',
        '9:30:00',
        '09:3',
        '09:30:',
        '09:30:0',
        '09:30.5',
        '09:30Z',
        '09:30:00Z',
        '09:30:00+01:00',
        '09:30:00.',
        '09:30:00.1234567890',
        '09:30:00,5',
        '24:00:00',
        '23:60:00',
        '23:59:60',
        '0a:00:00',
        '00-00-00',
        ' 09:30:00',
      ]) {
        expect(LocalTime.tryParse(text), isNull, reason: text);
        expect(() => LocalTime.parse(text), failsWith(text), reason: text);
      }
    });

    test('has its fields, compares by the time of day, and is checked when it is made', () {
      final time = LocalTime(13, 45, 30, 123);
      expect([time.hour, time.minute, time.second, time.nanosecond], [13, 45, 30, 123]);
      expect(LocalTime.fromNanosecondOfDay(time.nanosecondOfDay), time);
      expect(LocalTime.midnight, LocalTime.parse('00:00:00'));
      expect([LocalTime(10, 0), LocalTime(9, 59, 59, 1), LocalTime(9, 59)]..sort(), [
        LocalTime(9, 59),
        LocalTime(9, 59, 59, 1),
        LocalTime(10, 0),
      ]);
      expect(LocalTime(9, 0).hashCode, LocalTime.parse('09:00:00').hashCode);
      expect(LocalTime(9, 0), isNot(LocalTime(9, 0, 0, 1)));
      for (final make in [
        () => LocalTime(24, 0),
        () => LocalTime(-1, 0),
        () => LocalTime(0, 60),
        () => LocalTime(0, -1),
        () => LocalTime(0, 0, 60),
        () => LocalTime(0, 0, -1),
        () => LocalTime(0, 0, 0, 1000000000),
        () => LocalTime(0, 0, 0, -1),
        () => LocalTime.fromNanosecondOfDay(-1),
        () => LocalTime.fromNanosecondOfDay(86400000000000),
      ]) {
        expect(make, throwsArgumentError);
      }
    });
  });
}
