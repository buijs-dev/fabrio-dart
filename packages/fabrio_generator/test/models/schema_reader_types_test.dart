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

import 'package:test/test.dart';
import 'package:fabrio_generator/src/models/schema_ir.dart';
import 'package:fabrio_generator/src/models/type_ir.dart';
import 'package:fabrio_generator/src/pipeline/problem.dart';

import '../documents.dart';
import 'schema_documents.dart';

/// The types that the schema reader gives the properties of the models, and the problems on the way.
void main() {
  group('types', () {
    test('what is not supported fails, and is any JSON value meanwhile', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        choice: {oneOf: [{type: string}, {type: integer}, {type: 'null'}]}
        several: {type: [string, integer]}
        file: {type: file}
        items: {type: array, items: {type: [string, 'null']}}
        photo: {type: string, format: binary}
        upload: {type: string, contentMediaType: image/png}
        far: {$ref: 'other.yaml#/components/schemas/Far'}
        gone: {$ref: '#/components/schemas/Gone'}
''',
      );
      expect(described(problems), [
        'error /components/schemas/Parcel/properties/choice: oneOf is only supported as "<schema> or null", or as a '
            'union with a discriminator',
        'error /components/schemas/Parcel/properties/several: a schema with several types [string, integer] is not '
            'supported',
        'error /components/schemas/Parcel/properties/file: type "file" is not supported',
        'error /components/schemas/Parcel/properties/items/items: nullable array items are not supported',
        'error /components/schemas/Parcel/properties/photo: binary content has no JSON representation (K2.11), so no '
            'model holds it',
        'error /components/schemas/Parcel/properties/upload: binary content has no JSON representation (K2.11), so no '
            'model holds it',
        'error /components/schemas/Parcel/properties/far: \$ref "other.yaml#/components/schemas/Far" points into '
            'another document, which this generator does not read yet',
        'error /components/schemas/Parcel/properties/gone: cannot resolve \$ref "#/components/schemas/Gone"',
      ]);
      expect(problems[6].hint, 'bundle the OpenAPI document into one file');
      for (final name in ['choice', 'several', 'file', 'photo', 'upload', 'far', 'gone']) {
        expect(property(models, 'Parcel', name).type, const TypeScalarIR(TypeScalarKind.json), reason: name);
      }
    });

    test('the contract type makes a scalar more precise, also of the items of a list, and may be binary', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        weight: {type: number}
        exact: {type: string}
        count: {type: integer}
        at: {type: string}
        days: {type: array, items: {type: string}}
        codes: {type: array, items: {type: string}}
        photo: {type: string}
''',
        contract: (
          types: r'''
types:
  Model0:
    kind: value
    properties:
      weight: {type: 'decimal(20,3)'}
      exact: {type: 'decimal(20,3)'}
      count: {type: int32}
      at: {type: offsetDateTime}
      days: {type: 'list<date>'}
      codes: {type: 'set<uuid>'}
      photo: {type: binary}
''',
          names: ['weight', 'exact', 'count', 'at', 'days', 'codes', 'photo'],
        ),
      );
      expect(described(problems), [
        'warning /components/schemas/Parcel/properties/weight: a decimal(20,3) sent as a JSON number is only exact up '
            'to 15 digits in this client',
        'error /components/schemas/Parcel/properties/photo: binary content has no JSON representation (K2.11), so no '
            'model holds it',
      ]);
      expect(problems.first.hint, 'send it as a string (type: string) to keep every digit');
      final weight = property(models, 'Parcel', 'weight');
      expect((weight.constraints.precision, weight.constraints.scale), (20, 3));
      expect(
        properties(models, 'Parcel', ['weight', 'exact', 'count', 'at', 'days', 'codes'], (property) => property.type),
        {
          'weight': const TypeScalarIR(TypeScalarKind.decimal, precision: 20, scale: 3),
          'exact': const TypeScalarIR(TypeScalarKind.decimal, string: true, precision: 20, scale: 3),
          'count': const TypeScalarIR(TypeScalarKind.int32),
          'at': const TypeScalarIR(TypeScalarKind.offsetDateTime),
          'days': const TypeListIR(TypeScalarIR(TypeScalarKind.date)),
          'codes': const TypeListIR(TypeScalarIR(TypeScalarKind.uuid)),
        },
      );
    });

    test('a localTime or localDateTime fails with the format that has an offset, and is one with the local format', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        opensAt: {type: string, format: time}
        startsOn: {type: string, format: date-time}
        closesAt: {type: string, format: time-local}
        endsOn: {type: string, format: date-time-local}
        plainTime: {type: string}
''',
        contract: (
          types: r'''
types:
  Model0:
    kind: value
    properties:
      opensAt: {type: localTime}
      startsOn: {type: localDateTime}
      closesAt: {type: localTime}
      endsOn: {type: localDateTime}
      plainTime: {type: localTime}
''',
          names: ['opensAt', 'startsOn', 'closesAt', 'endsOn', 'plainTime'],
        ),
      );
      expect(described(problems), [
        'error /components/schemas/Parcel/properties/opensAt: the contract type localTime has no offset, such as '
            '09:30:00, but format: time always has one, such as 09:30:00+01:00 (M3.13)',
        'error /components/schemas/Parcel/properties/startsOn: the contract type localDateTime has no offset, such as '
            '2026-10-31T09:30:00, but format: date-time always has one, such as 2026-10-31T09:30:00+01:00 (M3.13)',
      ]);
      expect(
        [for (final problem in problems) problem.hint],
        [
          'use format: time-local, the format of the OpenAPI registry without an offset',
          'use format: date-time-local, the format of the OpenAPI registry without an offset',
        ],
      );
      expect(
        properties(models, 'Parcel', ['closesAt', 'endsOn', 'plainTime'], (property) => property.type),
        {
          'closesAt': const TypeScalarIR(TypeScalarKind.localTime),
          'endsOn': const TypeScalarIR(TypeScalarKind.localDateTime),
          'plainTime': const TypeScalarIR(TypeScalarKind.localTime),
        },
      );
    });

    test('a property that a converter or authored code maps keeps the type of OpenAPI, as its wire has it', () {
      final (:ir, :problems) = readText(
        r'''
types:
  Opening:
    kind: value
    properties:
      opensAt: {type: localTime}
      closesAt: {type: localTime}
      checkedAt: {type: localTime}
      plain: {type: localTime}
mappings:
  - source: api#/components/schemas/Parcel
    target: Opening
    direction: toTarget
    properties:
      opensAt: {source: opensAt, converter: {toTarget: timeOfDay, nulls: pass, scope: whole}}
      closesAt: {source: shutsAt, converter: {toTarget: timeOfDay}}
      checkedAt: {custom: true}
      plain: {source: plain}
''',
        openApi(r'''
    Parcel:
      type: object
      properties:
        opensAt: {type: string, format: time}
        shutsAt: {type: string, format: time}
        checkedAt: {type: string, format: time}
        plain: {type: string}
'''),
        const {},
      );
      expect(described(problems), isEmpty);
      expect(
        properties(
          ir.apis.single.schemas,
          'Parcel',
          ['opensAt', 'shutsAt', 'checkedAt', 'plain'],
          (property) => (property.type as TypeScalarIR).kind,
        ),
        {
          'opensAt': TypeScalarKind.string,
          'shutsAt': TypeScalarKind.string,
          'checkedAt': TypeScalarKind.string,
          'plain': TypeScalarKind.localTime,
        },
      );
    });

    test('a pattern that does not compile fails, once for each schema, wherever it is used', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        first: {$ref: '#/components/schemas/Code'}
        second: {$ref: '#/components/schemas/Code'}
        third: {type: array, items: {$ref: '#/components/schemas/Code'}}
        own: {type: string, pattern: '(?<n'}
        letters: {type: string, pattern: '^\p{L}+$'}
        next: {$ref: '#/components/schemas/Letters', pattern: '^[A-Z]{2}$'}
    Code: {type: string, pattern: '[a-z'}
    Letters: {type: string, pattern: '^\p{Lu}+$'}
''',
      );
      expect(
        [for (final problem in problems) (problem.severity, problem.location.pointer)],
        [
          (ProblemSeverity.error, '/components/schemas/Code'),
          (ProblemSeverity.error, '/components/schemas/Parcel/properties/own'),
        ],
      );
      expect(problems.first.message, startsWith('the pattern "[a-z" is no regular expression this client can check: '));
      expect(problems.last.message, startsWith('the pattern "(?<n" is no regular expression this client can check: '));
      expect(properties(models, 'Parcel', ['letters', 'next'], (property) => property.constraints.pattern), {
        'letters': r'^\p{L}+$',
        'next': r'^[A-Z]{2}$',
      });
    });

    test('a schema in several entries has the type of the first, and only its names and those of the same type', () {
      final (:ir, :problems) = readText(
        r'''
types:
  Parcel:
    kind: value
    description: A parcel.
    properties:
      weight: {type: 'decimal(8,3)'}
      count: {type: int32}
  ParcelView:
    kind: value
    description: A view.
    properties:
      mass: {type: 'decimal(20,3)'}
mappings:
  - source: api#/components/schemas/Parcel
    target: Parcel
    direction: toTarget
    properties:
      weight: {source: grams}
  - source: api#/components/schemas/Parcel
    target: ParcelView
    direction: toTarget
    properties:
      mass: {source: weight}
  - source: Parcel
    target: api#/components/schemas/Parcel
    direction: toSource
    properties:
      n: {source: count}
''',
        openApi(r'''
    Parcel:
      type: object
      properties:
        grams: {type: number}
        weight: {type: number}
        n: {type: integer}
'''),
      );
      expect(problems, isEmpty);
      final models = ir.apis.single.schemas;
      expect(models['Parcel']!.description, 'A parcel.');
      final grams = property(models, 'Parcel', 'grams').constraints;
      expect((grams.precision, grams.scale), (8, 3));
      // The contract type has a `weight` too, but an equal name does not correspond (M2.11).
      final weight = property(models, 'Parcel', 'weight').constraints;
      expect((weight.precision, weight.scale), (null, null));
      expect(property(models, 'Parcel', 'n').type, const TypeScalarIR(TypeScalarKind.int32));
    });

    test('each type and format is a scalar kind', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        int32: {type: integer, format: int32}
        int64: {type: integer}
        float: {type: number, format: float}
        double: {type: number, format: double}
        decimal: {type: number}
        boolean: {type: boolean}
        uuid: {type: string, format: uuid}
        date: {type: string, format: date}
        time: {type: string, format: time}
        timeLocal: {type: string, format: time-local}
        dateTime: {type: string, format: date-time}
        dateTimeLocal: {type: string, format: date-time-local}
        duration: {type: string, format: duration}
        email: {type: string, format: email}
        uri: {type: string, format: uri}
        uriReference: {type: string, format: uri-reference}
        byte: {type: string, format: byte}
        password: {type: string, format: password}
        string: {type: string}
        json: {}
''',
      );
      expect(problems, isEmpty);
      final kinds = {
        for (final property in (models['Parcel']! as SchemaObjectIR).properties)
          property.wireName: (property.type as TypeScalarIR).kind,
      };
      expect(kinds, {
        'int32': TypeScalarKind.int32,
        'int64': TypeScalarKind.int64,
        'float': TypeScalarKind.float64,
        'double': TypeScalarKind.float64,
        'decimal': TypeScalarKind.decimal,
        'boolean': TypeScalarKind.boolean,
        'uuid': TypeScalarKind.uuid,
        'date': TypeScalarKind.date,
        // format: time always has an offset, and the contract has no type with one: a string (M3.13).
        'time': TypeScalarKind.string,
        'timeLocal': TypeScalarKind.localTime,
        'dateTime': TypeScalarKind.dateTime,
        'dateTimeLocal': TypeScalarKind.localDateTime,
        'duration': TypeScalarKind.duration,
        'email': TypeScalarKind.email,
        'uri': TypeScalarKind.uri,
        'uriReference': TypeScalarKind.uri,
        'byte': TypeScalarKind.bytes,
        'password': TypeScalarKind.string,
        'string': TypeScalarKind.string,
        'json': TypeScalarKind.json,
      });
    });

    test('bounds: a flag in OpenAPI 3.0, the bound itself in 3.1', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        old: {type: integer, minimum: 1, exclusiveMinimum: true, maximum: 9, exclusiveMaximum: false}
        new: {type: integer, exclusiveMinimum: 1, exclusiveMaximum: 9}
        loose: {type: integer, minimum: low}
''',
      );
      expect(problems, isEmpty);
      final old = property(models, 'Parcel', 'old').constraints;
      expect((old.minimum, old.exclusiveMinimum, old.maximum, old.exclusiveMaximum), (1, true, 9, false));
      final now = property(models, 'Parcel', 'new').constraints;
      expect((now.minimum, now.exclusiveMinimum, now.maximum, now.exclusiveMaximum), (1, true, 9, true));
      expect(property(models, 'Parcel', 'loose').constraints.minimum, isNull);
    });

    test("null without quotes is the type 'null' too, as YAML reads it as no text (M2.8)", () {
      const schemas = r'''
    Parcel:
      allOf:
        - $ref: '#/components/schemas/Base'
        - type: object
          properties:
            code: {type: [string, 'null'], maxLength: 8}
            note: {type: [string, 'null']}
            nothing: {type: 'null'}
            either: {anyOf: [{type: integer}, {type: 'null'}]}
            shape: {$ref: '#/components/schemas/Shape'}
    Base: {type: object, properties: {code: {type: [string, "null"]}}}
    Shape: {oneOf: [{$ref: '#/components/schemas/Circle'}], discriminator: {propertyName: kind}}
    Circle: {type: [object, 'null']}
''';
      List<Object?> read(String schemas) {
        final (:models, :problems) = readModels(['Parcel'], schemas);
        expect(problems, isEmpty);
        return [
          for (final property in (models['Parcel']! as SchemaObjectIR).properties)
            (property.wireName, property.type, property.nullable, property.constraints.maxLength),
        ];
      }

      final quoted = read(schemas);
      expect(quoted, [
        ('code', const TypeScalarIR(TypeScalarKind.string), true, 8),
        ('note', const TypeScalarIR(TypeScalarKind.string), true, null),
        ('nothing', const TypeScalarIR(TypeScalarKind.json), true, null),
        ('either', const TypeScalarIR(TypeScalarKind.int64), true, null),
        ('shape', const TypeRefIR('Shape'), false, null),
      ]);
      // Base keeps its quotes, so that the two parts of the allOf write the type of code in both ways.
      expect(read(schemas.replaceAll("'null'", 'null')), quoted);
    });

    test('an alias keeps its constraints, and those of the property win', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        code: {$ref: '#/components/schemas/Code', maxLength: 6, minimum: 2}
        nested: {$ref: '#/components/schemas/Nested'}
    Code: {type: string, minLength: 2, maxLength: 8, maximum: 3, exclusiveMaximum: true, description: A code.}
    Nested: {$ref: '#/components/schemas/Code'}
''',
      );
      expect(problems, isEmpty);
      final code = property(models, 'Parcel', 'code');
      expect((code.description, code.constraints.minLength, code.constraints.maxLength), ('A code.', 2, 6));
      expect((code.constraints.minimum, code.constraints.maximum, code.constraints.exclusiveMaximum), (2, 3, true));
      expect(property(models, 'Parcel', 'nested').constraints.maxLength, 8);
    });
    test('the values of a map take the type of map<K, V> of the contract', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        due: {type: object, additionalProperties: {type: string}}
        weights: {type: object, additionalProperties: {type: string}}
''',
        contract: (
          types: r'''
types:
  Model0:
    kind: value
    properties:
      due: {type: 'map<string, date>'}
      weights: {type: 'map<string, decimal(8,3)>'}
''',
          names: ['due', 'weights'],
        ),
      );
      expect(problems, isEmpty);
      expect(property(models, 'Parcel', 'due').type, const TypeMapIR(TypeScalarIR(TypeScalarKind.date)));
      expect(
        property(models, 'Parcel', 'weights').type,
        const TypeMapIR(TypeScalarIR(TypeScalarKind.decimal, string: true, precision: 8, scale: 3)),
      );
    });

    test('an exclusive flag of OpenAPI 3.0 next to a reference makes the bound of the alias exclusive', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        flag: {allOf: [{$ref: '#/components/schemas/Count'}], exclusiveMinimum: true, exclusiveMaximum: true}
        bound: {allOf: [{$ref: '#/components/schemas/Count'}], minimum: 1}
    Count: {type: integer, minimum: 0, maximum: 9}
''',
      );
      expect(problems, isEmpty);
      final flag = property(models, 'Parcel', 'flag').constraints;
      expect((flag.minimum, flag.exclusiveMinimum, flag.maximum, flag.exclusiveMaximum), (0, true, 9, true));
      final bound = property(models, 'Parcel', 'bound').constraints;
      expect((bound.minimum, bound.exclusiveMinimum, bound.maximum, bound.exclusiveMaximum), (1, false, 9, false));
    });

    test('allOf keeps the stricter bound of each part regardless of order, and rejects conflicting patterns', () {
      final (:models, :problems) = readModels(
        ['Item'],
        r'''
    Base:
      type: object
      properties:
        count: {type: integer, format: int32, minimum: 10, maximum: 50}
        score: {type: integer, format: int32, exclusiveMinimum: 10, maximum: 20}
        code: {type: string, minLength: 4, maxLength: 8, pattern: '^[A-Z]+$'}
        tags: {type: array, items: {type: string}, minItems: 2, maxItems: 5}
    Item:
      allOf:
        - $ref: '#/components/schemas/Base'
        - type: object
          properties:
            count: {minimum: 5, maximum: 100}
            score: {minimum: 10, exclusiveMaximum: 20}
            code: {minLength: 2, maxLength: 12, pattern: '^[A-Z]+$'}
            tags: {minItems: 1, maxItems: 3}
''',
      );
      expect(problems, isEmpty);
      final count = property(models, 'Item', 'count').constraints;
      expect((count.minimum, count.exclusiveMinimum, count.maximum, count.exclusiveMaximum), (10, false, 50, false));
      final score = property(models, 'Item', 'score').constraints;
      expect((score.minimum, score.exclusiveMinimum, score.maximum, score.exclusiveMaximum), (10, true, 20, true));
      final code = property(models, 'Item', 'code').constraints;
      expect((code.minLength, code.maxLength, code.pattern), (4, 8, r'^[A-Z]+$'));
      final tags = property(models, 'Item', 'tags').constraints;
      expect((tags.minItems, tags.maxItems), (2, 3));

      final conflict = readModels(
        ['Item'],
        r'''
    Base:
      type: object
      properties:
        code: {type: string, pattern: '^[A-Z]+$'}
    Item:
      allOf:
        - $ref: '#/components/schemas/Base'
        - type: object
          properties:
            code: {pattern: '^[0-9]+$'}
''',
      );
      expect(conflict.problems, hasLength(1));
      expect(conflict.problems.single.message, contains('another pattern'));
    });
  });
}
