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

import 'json_matchers.dart';

void main() {
  const id = '6f1c2b3a-0d4e-4f5a-9b8c-7d6e5f4a3b2c';

  group('Uuid', () {
    // RFC 9562, Appendices A and B.1, plus a synthetic example for legacy DCE v2.
    const versions = {
      'v1 (Gregorian time)': 'c232ab00-9414-11ec-b3c8-9f6bdeced846',
      'v2 (DCE security)': '000003e8-9414-21ec-b300-9f6bdeced846',
      'v3 (name-based, MD5)': '5df41881-3aed-3515-88a7-2f4a814cf09e',
      'v4 (random)': '919108f7-52d1-4320-9bac-f847db4148a8',
      'v5 (name-based, SHA-1)': '2ed6657d-e927-568b-95e1-2665a8aea6a2',
      'v6 (ordered Gregorian time)': '1ec9414c-232a-6b00-b3c8-9f6bdeced846',
      'v7 (Unix epoch milliseconds)': '017f22e2-79b0-7cc3-98c4-dc0c0c07398f',
      'v8 (custom)': '2489e9ad-2ee2-8e00-8ec9-32d5f69181c0',
    };
    for (final MapEntry(key: version, value: text) in versions.entries) {
      test('accepts $version in the parser, JSON and form fields', () {
        expect(Uuid.parse(text).value, text);
        expect(Uuid.tryParse(text.toUpperCase())?.value, text);
        expect(Json.uuidValue(text).value, text);
        expect(const UiFieldValidation(format: UiFieldFormat.uuid).check(text), isNull);
      });
    }

    test('v7 preserves chronological text order across distinct millisecond timestamps', () {
      // The first 48 bits range from the Unix epoch to 2^48 - 1 milliseconds.
      // The middle pair crosses a 16-bit boundary while the random bits decrease.
      final values = [
        '00000000-0000-7000-8000-000000000000',
        '017f22ea-ffff-7fff-bfff-ffffffffffff',
        '017F22EB-0000-7000-8000-000000000000',
        'ffffffff-ffff-7fff-bfff-ffffffffffff',
      ].map((text) => Uuid.parse(text).value).toList();
      for (var i = 1; i < values.length; i++) {
        expect(values[i - 1].compareTo(values[i]), isNegative, reason: '${values[i - 1]} before ${values[i]}');
      }
    });

    test('normalizes upper-case and mixed-case hexadecimal digits to lower case', () {
      for (final text in [id, id.toUpperCase(), '6F1c2B3a-0D4e-4f5A-9B8c-7d6E5F4a3B2c']) {
        expect(Uuid.parse(text).value, id, reason: text);
        expect(Uuid.tryParse(text), const Uuid.trusted(id), reason: text);
      }
    });

    test('accepts the nil and max UUIDs', () {
      for (final text in ['00000000-0000-0000-0000-000000000000', 'ffffffff-ffff-ffff-ffff-ffffffffffff']) {
        expect(Uuid.parse(text).value, text);
      }
    });

    test('requires exactly 8-4-4-4-12 hexadecimal digits separated by hyphens', () {
      for (final text in [
        '',
        'x',
        '6f1c2b3a',
        id.replaceAll('-', ''),
        id.replaceFirst('-', '_'),
        '6f1c2b3-0d4e0-4f5a-9b8c-7d6e5f4a3b2c',
        '6f1c2b3a-0d4e-4f5-09b8c-7d6e5f4a3b2c',
        '6f1c2b3a-0d4e-4f5a-9b8c-7d6e5f4a3b2',
        '${id}0',
        id.replaceFirst('f', 'g'),
        id.replaceFirst('c', 'Z'),
        id.replaceFirst('0', '/'),
        id.replaceFirst('9', ':'),
        id.replaceFirst('a', '@'),
        id.replaceFirst('b', 'G'),
        id.replaceFirst('c', '`'),
        id.replaceFirst('6', '-'),
        id.replaceFirst('a', 'é'),
        id.replaceFirst('a', ' '),
        ' $id',
        '$id ',
        '$id\n',
        '{$id}',
        'urn:uuid:$id',
      ]) {
        expect(Uuid.tryParse(text), isNull, reason: text);
        expect(
          () => Uuid.parse(text),
          throwsA(isA<FormatException>().having((e) => e.source, 'source', text)),
          reason: text,
        );
      }
    });

    test('trusted keeps the input verbatim without validation', () {
      const uuid = Uuid.trusted('INVALID');
      expect(uuid.value, 'INVALID');
    });
  });

  test('Json.uuidValue normalizes case and reports malformed or non-string values', () {
    expect(Json.uuidValue(id.toUpperCase()), const Uuid.trusted(id));
    for (final value in ['x', '', ' $id', null, 1, true, <Object?>[], <String, Object?>{}]) {
      expect(() => Json.uuidValue(value), failsAt(r'$', 'uuid'), reason: '$value');
    }
    expect(() => Json.nested({'id': 'x'}, 'id', Json.uuidValue), failsAt('id', 'uuid'));
  });

  test('UiFieldFormat.uuid and form fields accept upper case and reject surrounding whitespace', () {
    const rules = UiFieldValidation(format: UiFieldFormat.uuid);
    expect(UiFieldFormat.uuid.matches(id), isTrue);
    expect(UiFieldFormat.uuid.matches(' $id'), isFalse);
    expect(rules.check(id.toUpperCase()), isNull);
    expect(rules.check('nope'), const UiFieldError.format(UiFieldFormat.uuid));
    expect(rules.check('$id '), const UiFieldError.format(UiFieldFormat.uuid));
  });

  test('an empty UUID fails the format check but may be omitted in an optional field', () {
    const rules = UiFieldValidation(format: UiFieldFormat.uuid);
    expect(UiFieldFormat.uuid.matches(''), isFalse);
    expect(rules.check(null), isNull);
    expect(rules.check(''), isNull);
  });
}
