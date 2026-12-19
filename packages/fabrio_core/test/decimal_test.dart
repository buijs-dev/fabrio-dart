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
      expect(Decimal.parse('-10.5').fits(3, 1), isTrue);
      expect(Decimal.parse('-100').fits(3, 1), isFalse);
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
}
