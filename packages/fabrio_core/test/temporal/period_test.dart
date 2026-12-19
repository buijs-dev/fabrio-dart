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
  group('Period (K2.5)', () {
    test('reads years, months and days, and writes them back', () {
      expect(Period.parse('P1Y2M10D'), Period(years: 1, months: 2, days: 10));
      expect(Period.parse('P3M'), Period(months: 3));
      expect(Period.parse('P0D'), Period.zero);
      for (final text in ['P1Y2M10D', 'P1Y', 'P2M', 'P10D', 'P0D', '-P1Y2M', '-P1Y2M3D', 'P2147483647D']) {
        expect('${Period.parse(text)}', text);
      }

      // The parts stay as they are written: a year is no twelve months.
      expect(Period.parse('P1Y'), isNot(Period.parse('P12M')));
      expect(Period.parse('P1M'), isNot(Period.parse('P30D')));
    });

    test('reads a sign in front or per part, and weeks as seven days (K2.13)', () {
      expect(Period.parse('-P1Y2M'), Period(years: -1, months: -2));
      expect(Period.parse('P-1Y-2M'), Period(years: -1, months: -2));
      expect('${Period.parse('P-1Y-2M')}', '-P1Y2M');
      expect(Period.parse('P-0D'), Period.zero);
      expect(Period.parse('P1Y2M').hashCode, Period(years: 1, months: 2).hashCode);
      expect('${Period.parse('P2W')}', 'P14D');
      expect('${Period.parse('P1Y2W3D')}', 'P1Y17D');
      expect('${Period.parse('-P1W')}', '-P7D');
      expect('${Period.parse('P-1M-1W')}', '-P1M7D');
      expect(Period.parse('P306783378W'), Period(days: 2147483646));
    });

    test('has one sign for all parts (K2.14)', () {
      for (final text in ['P1Y-2M', 'P-1Y2M', '-P-1Y', '-P1Y-2M', 'P1W-1D']) {
        expect(Period.tryParse(text), isNull, reason: text);
      }

      expect(() => Period(years: 1, months: -2), throwsArgumentError);
      expect(() => Period(days: 2147483648), throwsArgumentError);
      expect(Period(years: -1, days: 0), Period.parse('-P1Y'));
    });

    test('rejects the smallest int, whose abs() is itself', () {
      // Not a literal: on the web it cannot be written.
      final smallest = int.parse('-9223372036854775808');
      expect(() => Period(years: smallest), throwsArgumentError);
      expect(() => Period(months: smallest), throwsArgumentError);
      expect(() => Period(days: smallest), throwsArgumentError);
    }, testOn: 'vm');

    test('rejects other text, time and a part beyond 2^31 - 1', () {
      for (final text in [
        '',
        'P',
        '-P',
        '1Y',
        'p1y',
        'P1D1W',
        'P1W1W',
        'p1w',
        'PT1H',
        'P1DT1H',
        'P1M1Y',
        'P1Y1Y',
        'P1',
        'PY',
        'P+1Y',
        'P--1Y',
        'P1.5Y',
        ' P1Y',
        'P1Y ',
        'P2147483648D',
        'P306783379W',
        'P306783378W2D',
        'P99999999999999999999D',
      ]) {
        expect(Period.tryParse(text), isNull, reason: text);
        expect(() => Period.parse(text), failsWith(text), reason: text);
      }
    });

    test('reads a negative period whose other parts are zero without -0, also on the web', () {
      final period = Period.parse('-P1Y');
      expect([period.months.isNegative, period.days.isNegative], [false, false]);
      expect(Period.parse('P-0D').days.isNegative, isFalse);
      expect(Period.parse('P-1M').hashCode, Period(months: -1).hashCode);
    });
  });
}
