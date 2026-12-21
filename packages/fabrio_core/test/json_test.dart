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

import 'dart:convert';

import 'package:fabrio_core/fabrio_core.dart';
import 'package:test/test.dart';

import 'json_matchers.dart';

void main() {
  group('an object and its properties', () {
    test('an object, also one whose keys are not typed as strings', () {
      expect(Json.object(<String, Object?>{'a': 1}), {'a': 1});
      expect(Json.object(<Object?, Object?>{1: 'a'}), {'1': 'a'});
      expect(() => Json.object([1]), failsAt(r'$', 'object'));
    });

    test('a required property is there, and not null unless its decoder takes null', () {
      expect(Json.nested({'n': 'x'}, 'n', Json.stringValue), 'x');
      expect(Json.nested({'n': null}, 'n', Json.anyValue), isNull);
      expect(() => Json.nested(const {}, 'n', Json.stringValue), failsAt('n', 'value'));
      expect(() => Json.nested({'n': null}, 'n', Json.stringValue), failsAt('n', 'string'));
    });

    test('an optional property is null when it is absent or null, and still of its type', () {
      expect(Json.nestedOrNull(const {}, 'n', Json.stringValue), isNull);
      expect(Json.nestedOrNull({'n': null}, 'n', Json.stringValue), isNull);
      expect(Json.nestedOrNull({'n': 'x'}, 'n', Json.stringValue), 'x');
      expect(() => Json.nestedOrNull({'n': 1}, 'n', Json.stringValue), failsAt('n', 'string'));
    });

    test('a required nullable property is there, but may be null (R2.1)', () {
      expect(Json.nullable({'note': null}, 'note', Json.stringValue), isNull);
      expect(Json.nullable({'note': 'x'}, 'note', Json.stringValue), 'x');
      expect(() => Json.nullable(const {}, 'note', Json.stringValue), failsAt('note', 'value or null'));
      expect(() => Json.nullable({'note': 1}, 'note', Json.stringValue), failsAt('note', 'string'));
    });
  });

  group('lists and maps', () {
    test('a list is unmodifiable, and an item that fails names its index', () {
      final list = Json.listValue([1, 2], Json.integerValue);
      expect(list, [1, 2]);
      expect(() => list.add(3), throwsUnsupportedError);
      expect(() => Json.listValue('x', Json.integerValue), failsAt(r'$', 'array'));
      expect(() => Json.listValue([1, 'x'], Json.integerValue), failsAt('[1]', 'integer'));
    });

    test('a map is unmodifiable, and a value that fails names its key', () {
      final map = Json.mapOf({'a': 1}, Json.integerValue);
      expect(map, {'a': 1});
      expect(() => map['b'] = 2, throwsUnsupportedError);
      expect(() => Json.mapOf([1], Json.integerValue), failsAt(r'$', 'object'));
      expect(() => Json.mapOf({'a': 'x'}, Json.integerValue), failsAt('a', 'integer'));
    });

    test('the path leads through objects and lists', () {
      final json = {
        'lines': [
          {'sku': 'a'},
          {'sku': 1},
        ],
      };
      Object line(Object? json) => Json.nested(Json.object(json), 'sku', Json.stringValue);
      expect(
        () => Json.nested(json, 'lines', (lines) => Json.listValue(lines, line)),
        failsAt('lines[1].sku', 'string'),
      );
    });
  });

  group('scalars', () {
    test('strings, numbers and booleans', () {
      expect(Json.stringValue('x'), 'x');
      expect(() => Json.stringValue(1), failsAt(r'$', 'string'));
      expect(Json.numberValue(1), 1.0);
      expect(() => Json.numberValue('1'), failsAt(r'$', 'number'));
      expect(() => Json.numberValue(double.nan), failsAt(r'$', 'number'));
      expect(() => Json.numberValue(double.infinity), failsAt(r'$', 'number'));
      expect(() => Json.numberValue(double.negativeInfinity), failsAt(r'$', 'number'));
      expect(Json.booleanValue(true), isTrue);
      expect(() => Json.booleanValue('true'), failsAt(r'$', 'boolean'));
    });

    test('an integer, also an integral double as the web decodes it', () {
      expect(Json.integerValue(3), 3);
      expect(Json.integerValue(3.0), 3);
      expect(() => Json.integerValue(3.5), failsAt(r'$', 'integer'));
      expect(() => Json.integerValue(double.nan), failsAt(r'$', 'integer'));
      expect(() => Json.integerValue(double.infinity), failsAt(r'$', 'integer'));
      expect(() => Json.integerValue(double.negativeInfinity), failsAt(r'$', 'integer'));
      expect(() => Json.integerValue(1e30), failsAt(r'$', 'integer'));
      expect(() => Json.integerValue(null), failsAt(r'$', 'integer'));
    });

    test('a secret that is no string fails without its value, also where it is', () {
      expect(Json.secretValue('p4ss'), 'p4ss');
      for (final json in [
        4821,
        {'pin': 4821},
        null,
      ]) {
        try {
          Json.listValue([json], Json.secretValue);
          fail('a secret that is no string fails');
        } on JsonDecodeException catch (e) {
          expect((e.path, e.expected, e.actual), ('[0]', 'string', null));
          expect('$e', 'JsonDecodeException at [0]: expected string, got a value that is not shown');
        }
      }
    });

    test('a decimal(p,s) within its digits, from a number or a string (K2.2)', () {
      final decode = Json.decimalOf(5, 2);
      expect(decode('123.45').value, '123.45');
      expect(decode(-1.5).value, '-1.5');
      for (final json in ['1234.5', '1.234', 1234.5, 'x']) {
        final expected = json == 'x' ? 'decimal' : 'decimal(5,2)';
        expect(() => decode(json), failsAt(r'$', expected), reason: '$json');
      }
    });

    test('encode holds a decimal(p,s) to its digits and a double to a finite value, naming the field', () {
      expect(Json.checkDecimal(Decimal.parse('123.45'), 5, 2, 'price').value, '123.45');
      expect(
        () => Json.checkDecimal(Decimal.parse('1.234'), 5, 2, 'price'),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'price')),
      );
      expect(Json.checkNumber(1.5, 'ratio'), 1.5);
      for (final value in [double.nan, double.infinity, double.negativeInfinity]) {
        expect(
          () => Json.checkNumber(value, 'ratio'),
          throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'ratio')),
          reason: '$value',
        );
      }
    });

    test('an int32 within 32 bits', () {
      expect(Json.int32Value(-2147483648), -2147483648);
      expect(Json.int32Value(2147483647), 2147483647);
      expect(Json.int32Value(7.0), 7);
      for (final json in [-2147483649, 2147483648, 1.5, '1', null, double.nan]) {
        expect(() => Json.int32Value(json), failsAt(r'$', 'int32'), reason: '$json');
      }
      expect(Json.checkInt32(-2147483648, 'count'), -2147483648);
      expect(Json.checkInt32(2147483647, 'count'), 2147483647);
      for (final value in [-2147483649, 2147483648]) {
        expect(
          () => Json.checkInt32(value, 'count'),
          throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'count')),
          reason: '$value',
        );
      }
    });

    test('an int64 from a number or a string (K2.1)', () {
      expect(Json.int64Value(42), 42);
      expect(Json.int64Value('9007199254740991'), 9007199254740991);
      expect(() => Json.int64Value(1.5), failsAt(r'$', 'int64'));
      expect(() => Json.int64Value('x'), failsAt(r'$', 'int64'));
      expect(Json.int64Value('-007'), -7);
      for (final text in ['0x10', '+42', ' 42', '42 ', '4e2', '', '-']) {
        expect(() => Json.int64Value(text), failsAt(r'$', 'int64'), reason: text);
      }
    });

    test('an int64 beyond ±2^53 passes where an int is exact', () {
      expect('${Json.int64Value('9007199254740993')}', '9007199254740993');
      // Parsed, not a literal: dart2js compiles this file too, and rejects a literal it cannot hold exactly.
      final beyond = int.parse('9007199254740993');
      expect('${Json.int64Value(beyond)}', '9007199254740993');
      expect('${Json.integerValue(beyond)}', '9007199254740993');
      expect(() => Json.int64Value(1e30), failsAt(r'$', 'int64'));
    }, testOn: 'vm');

    test('a double beyond ±2^53 fails where an int is exact, as it was rounded', () {
      // As jsonDecode reads them: with a point, or beyond 64 bits, a number is a rounded double.
      for (final json in ['9007199254740993.0', '-9223372036854775809', '9223372036854775808']) {
        final number = jsonDecode(json);
        expect(() => Json.int64Value(number), failsAt(r'$', 'int64'), reason: json);
        expect(() => Json.integerValue(number), failsAt(r'$', 'integer'), reason: json);
      }
      expect(Json.int64Value(9007199254740991.0), 9007199254740991);
      expect(Json.int64Value(-9007199254740991.0), -9007199254740991);
    }, testOn: 'vm');

    test('an int64 beyond ±2^53 fails on the web, where it cannot be read exactly', () {
      expect(() => Json.int64Value(-9007199254740992.0), failsAt(r'$', 'int64 within ±2^53 on the web'));
    }, testOn: 'browser');

    test('a decimal from a number or a string, exact (K2.1)', () {
      expect(Json.decimalValue('12.345').value, '12.345');
      expect(Json.decimalValue(12.345).value, '12.345');
      expect(() => Json.decimalValue(double.nan), failsAt(r'$', 'decimal'));
      expect(() => Json.decimalValue(double.infinity), failsAt(r'$', 'decimal'));
      expect(() => Json.decimalValue(double.negativeInfinity), failsAt(r'$', 'decimal'));
      expect(() => Json.decimalValue(true), failsAt(r'$', 'decimal'));
      // A string as a server writes it, also as BigDecimal.toString of Java does, with an exponent.
      expect(Json.decimalValue('1E-7').value, '0.0000001');
      expect(Json.decimalValue('1E+3').value, '1000');
      expect(Json.decimalValue('-007.50').value, '-7.5');
      for (final text in [' 1.5', '1.5 ', '+1.5', '.5', '5.', '1,5', '1e', '']) {
        expect(() => Json.decimalValue(text), failsAt(r'$', 'decimal'), reason: text);
      }

      // The text of a form field may have more.
      expect(Decimal.tryParse(' +1.5 '), Decimal.parse('1.5'));
      // Text that would throw, or become a string of a gigabyte, fails as any other, where it is.
      for (final text in ['1e99999999999999999999', '1e1000000000', '1e-1000000000']) {
        expect(() => Json.nested({'d': text}, 'd', Json.decimalValue), failsAt('d', 'decimal'), reason: text);
      }
    });

    test('a time, a local date-time, an offset or zoned date-time and a period, each of its own type (K2.3)', () {
      expect(Json.localTimeValue('09:30:00'), LocalTime(9, 30));
      expect(Json.localDateTimeValue('2026-10-31T09:30:00'), LocalDateTime(2026, 10, 31, 9, 30));
      expect(Json.offsetDateTimeValue('2026-10-31T09:30:00+01:00').offsetSeconds, 3600);
      expect(Json.zonedDateTimeValue('2026-10-31T09:30:00+01:00[Europe/Amsterdam]').zone, 'Europe/Amsterdam');
      expect(Json.periodValue('P1Y2M'), Period(years: 1, months: 2));
      // One type is never read as another: an offset is no local time, and a local time no point in time (K2.4).
      for (final (decode, expected, text) in [
        (Json.localTimeValue, 'localTime', '09:30:00Z'),
        (Json.localDateTimeValue, 'localDateTime', '2026-10-31T09:30:00Z'),
        (Json.offsetDateTimeValue, 'offsetDateTime', '2026-10-31T09:30:00'),
        (Json.zonedDateTimeValue, 'zonedDateTime', '2026-10-31T09:30:00'),
        (Json.periodValue, 'period', 'PT1H'),
      ]) {
        expect(() => decode(text), failsAt(r'$', expected), reason: text);
        expect(() => decode(1), failsAt(r'$', expected), reason: expected);
      }
    });

    test('a date, an instant, a duration and a uri', () {
      expect(Json.dateValue('2026-10-11'), LocalDate(2026, 10, 11));
      expect(() => Json.dateValue('2026-02-30'), failsAt(r'$', 'date'));
      expect(() => Json.dateValue(1), failsAt(r'$', 'date'));
      expect(Json.instantValue('2026-10-11T21:30:00+02:00'), Instant.parse('2026-10-11T19:30:00Z'));
      expect(() => Json.instantValue('2026-10-11T19:30:00'), failsAt(r'$', 'instant'));
      expect(() => Json.instantValue(1), failsAt(r'$', 'instant'));
      expect(Json.durationValue('PT1H'), IsoDuration.ofSeconds(3600));
      expect(() => Json.durationValue('P2W'), failsAt(r'$', 'duration'));
      expect(() => Json.durationValue(1), failsAt(r'$', 'duration'));
      for (final text in ['P999999999999999999999999D', 'PT1${'0' * 310}S', 'P104249991375D']) {
        expect(() => Json.nested({'t': text}, 't', Json.durationValue), failsAt('t', 'duration'), reason: text);
      }
      expect(Json.uriValue('/labels/1'), Uri.parse('/labels/1'));
      expect(() => Json.uriValue('http://[::1'), failsAt(r'$', 'uri'));
      expect(() => Json.uriValue(1), failsAt(r'$', 'uri'));
    });

    test('a free object and any value are unmodifiable copies, also within', () {
      final source = <Object?, Object?>{
        1: <Object?>[
          {'a': true},
        ],
        'b': 'x',
      };
      final object = Json.objectValue(source);
      expect(object, {
        '1': [
          {'a': true},
        ],
        'b': 'x',
      });
      expect(() => object['c'] = 1, throwsUnsupportedError);
      expect(() => (object['1']! as List<Object?>).add(1), throwsUnsupportedError);
      expect(() => ((object['1']! as List<Object?>).single! as Map<String, Object?>)['a'] = 1, throwsUnsupportedError);
      (source[1]! as List<Object?>).add(2);
      expect(object['1'], hasLength(1));
      expect(() => Json.objectValue([1]), failsAt(r'$', 'object'));

      final any = Json.anyValue([
        1,
        {'a': null},
      ]);
      expect(any, [
        1,
        {'a': null},
      ]);
      expect(() => (any! as List<Object?>).add(1), throwsUnsupportedError);
      expect(Json.anyValue('x'), 'x');
    });

    test('bytes in base64, unmodifiable, and any value unchecked', () {
      final bytes = Json.bytesValue('AQID');
      expect(bytes, [1, 2, 3]);
      expect(() => bytes[0] = 9, throwsUnsupportedError);
      expect(() => Json.bytesValue('***'), failsAt(r'$', 'base64'));
      expect(() => Json.bytesValue(1), failsAt(r'$', 'base64'));
      expect(Json.anyValue({'a': 1}), {'a': 1});
    });
  });

  test('an exception names where, what was expected and what was found', () {
    expect(
      '${JsonDecodeException('date', 'x', const ['day'])}',
      'JsonDecodeException at day: expected date, got string "x"',
    );
    expect('${JsonDecodeException('value', null)}', r'JsonDecodeException at $: expected value, got null');
    expect(
      '${JsonDecodeException('string', 1).at('[0]').at('tags')}',
      'JsonDecodeException at tags[0]: expected string, got int 1',
    );
  });
}
