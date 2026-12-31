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

import 'package:fabrio_generator/src/models/property_naming.dart';
import 'package:test/test.dart';

import '../documents.dart';
import 'schema_documents.dart';

void main() {
  test('propertyNaming decides the name of a property, and null is no name in Dart', () {
    final cases = {
      'created_at': ['createdAt', 'created_at', 'created_at'],
      'CreatedAt': ['createdAt', 'created_at', 'CreatedAt'],
      'first-name': ['firstName', 'first_name', null],
      'address.city': ['addressCity', 'address_city', null],
      'a/b c': ['aBC', 'a_b_c', null],
      r'$type': ['dollarType', 'dollar_type', r'$type'],
      '@id': ['atId', 'at_id', null],
      '2fa': ['v2fa', 'v2fa', null],
      '-': ['value', 'value', null],
      '_id': ['id', 'id', null],
      'switch': [r'switch$', r'switch$', r'switch$'],
    };
    for (final MapEntry(key: wire, value: expected) in cases.entries) {
      final names = [for (final naming in PropertyNaming.values) PropertyNames(naming: naming).field(wire)];
      expect(names, expected, reason: wire);
    }
  });

  test('a name mapping wins over every strategy, also in the name of an inline model', () {
    for (final naming in PropertyNaming.values) {
      final names = PropertyNames(naming: naming, mappings: const {r'$type': 'kind', 'a': 'class', 'b': 'b-c'});
      expect([names.field(r'$type'), names.field('a'), names.field('b')], ['kind', r'class$', null]);
      expect(names.typePart(r'$type'), 'Kind');
    }

    expect(const PropertyNames().typePart(r'$type'), 'DollarType');
  });

  group('the options of a source', () {
    const document = '''
    Parcel:
      type: object
      properties:
        first-name: {type: string}
        address.city: {type: string}
''';

    test('name the properties of its models, whose wire names stay', () {
      const options = {'api.propertyNaming': 'snake_case', 'api.nameMappings': 'address.city=town, '};
      final (:models, :problems) = readModels(['Parcel'], document, options: options);
      expect(problems, isEmpty);
      expect(
        properties(models, 'Parcel', ['first-name', 'address.city'], (property) => property.dartName),
        {'first-name': 'first_name', 'address.city': 'town'},
      );
    });

    test('fail for a property without a name in Dart', () {
      final problems = readModels(
        ['Parcel'],
        document,
        options: {
          'api.propertyNaming': 'original',
          'api.nameMappings': 'address.city=town',
        },
      ).problems;
      expect(described(problems), [
        'error /components/schemas/Parcel/properties/first-name: the property "first-name" gives no name in Dart',
      ]);
      expect(problems.single.hint, 'name it in the option api.nameMappings, or choose another api.propertyNaming');
    });

    test('fail for an unknown strategy, a pair without two names, and a property that no schema has', () {
      final cases = {
        ('api.propertyNaming', 'camel'): 'the option api.propertyNaming has the unknown value "camel"',
        ('api.nameMappings', '=a'):
            'the option api.nameMappings has "=a", which is not of the form <name in the schema>=<name in Dart>',
        ('api.nameMappings', 'first-name='):
            'the option api.nameMappings has "first-name=", which is not of the form '
            '<name in the schema>=<name in Dart>',
        ('api.nameMappings', 'firstname=a'):
            'the option api.nameMappings names "firstname", which is no property of a schema',
      };
      for (final MapEntry(key: (option, value), value: message) in cases.entries) {
        final (:ir, :problems) = readText('${mapped(['Parcel'])}\n', openApi(document), {option: value});
        expect(ir.apis, isEmpty, reason: value);
        expect(described(problems), ['error /sources/api: $message']);
      }
    });
  });
}
