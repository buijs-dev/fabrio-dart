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

import '../documents.dart';
import 'schema_documents.dart';

void main() {
  group('which schemas become models', () {
    test('those a mapping names, on either side, and those they refer to; no alias and no other schema', () {
      final (:ir, :problems) = readText(
        r'''
mappings:
  - {source: api#/components/schemas/Parcel, target: Parcel, direction: toTarget}
  - {source: Note, target: api#/components/schemas/Note, direction: toSource}
  - {source: api#/components/schemas/ParcelId, target: ParcelId, direction: toTarget}
  - {source: api#/components/schemas/Missing, target: Missing, direction: toTarget}
  - {source: other#/components/schemas/Loose, target: Loose, direction: toTarget}
  - {source: Parcel, target: Note, direction: toTarget}
''',
        openApi(r'''
    Parcel: {type: object, properties: {id: {$ref: '#/components/schemas/ParcelId'}, line: {$ref: '#/components/schemas/Line'}}}
    ParcelId: {type: string, format: uuid, minLength: 36}
    Line: {type: object, properties: {sku: {type: string}}}
    Note: {type: object, properties: {text: {type: string}}}
    Loose: {type: object, properties: {text: {type: string}}}
'''),
      );
      expect(problems, isEmpty);
      final models = ir.apis.single.schemas;
      expect(models.keys, ['Line', 'Note', 'Parcel']);
      expect(properties(models, 'Parcel', ['id', 'line'], (property) => property.type), {
        'id': const TypeScalarIR(TypeScalarKind.uuid),
        'line': const TypeRefIR('Line'),
      });
      expect(
        (property(models, 'Parcel', 'id').constraints.minLength, models['Parcel']!.pointer),
        (36, '/components/schemas/Parcel'),
      );
    });

    test('a suffix follows the name of every model', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel: {type: object, properties: {size: {type: string, enum: [S]}}}
''',
        options: {'api.suffix': 'V2'},
      );
      expect(problems, isEmpty);
      expect(models.values.map((model) => model.dartName), ['ParcelV2', 'ParcelSizeV2']);
    });

    test('a key with a slash or a tilde is read through its escaped pointer', () {
      final (:models, :problems) = readModels(
        ['a~1b', 'c~0d'],
        r'''
    a/b: {type: object, properties: {}}
    c~d: {type: object, properties: {}}
''',
      );
      expect(problems, isEmpty);
      expect(models.keys, ['a/b', 'c~d']);
      expect(models.values.map((model) => model.pointer), ['/components/schemas/a~1b', '/components/schemas/c~0d']);
    });
  });

  group('aliases', () {
    test('an alias that contains itself fails where the cycle closes, instead of without end', () {
      String contains(String pointer, String cycle) =>
          'error $pointer: the alias "${cycle.split(' ').first}" contains itself ($cycle); only a schema with '
          'properties can, as a model';
      final cases = {
        r"A: {$ref: '#/components/schemas/A'}": contains('/components/schemas/A', 'A → A'),
        r"A: {$ref: '#/components/schemas/B'}"
            "\n    "
            r"B: {$ref: '#/components/schemas/A'}": contains(
          '/components/schemas/B',
          'A → B → A',
        ),
        r"A: {anyOf: [{$ref: '#/components/schemas/A'}, {type: 'null'}]}": contains(
          '/components/schemas/A/anyOf/0',
          'A → A',
        ),
        r"A: {type: array, items: {$ref: '#/components/schemas/A'}}": contains('/components/schemas/A/items', 'A → A'),
        r"A: {type: object, additionalProperties: {$ref: '#/components/schemas/A'}}": contains(
          '/components/schemas/A/additionalProperties',
          'A → A',
        ),
      };
      const parcel = r"    Parcel: {type: object, properties: {p: {$ref: '#/components/schemas/A'}}}";
      for (final MapEntry(key: schemas, value: expected) in cases.entries) {
        final (:problems, models: _) = readModels(['Parcel'], '$parcel\n    $schemas\n');
        expect(described(problems), [expected], reason: schemas);
      }
    });

    test('an alias may hold itself through a model, and an alias may be used twice or refer to another', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        tree: {$ref: '#/components/schemas/Tree'}
        id: {$ref: '#/components/schemas/Id'}
        again: {$ref: '#/components/schemas/Id'}
        node: {$ref: '#/components/schemas/Node'}
    Tree: {type: array, items: {type: object, properties: {children: {$ref: '#/components/schemas/Tree'}}}}
    Id: {$ref: '#/components/schemas/Uuid'}
    Uuid: {type: string, format: uuid}
    Node: {type: object, properties: {parent: {$ref: '#/components/schemas/Node'}}}
''',
      );
      expect(problems, isEmpty);
      expect(properties(models, 'Parcel', ['tree', 'id', 'again'], (property) => property.type), {
        'tree': const TypeListIR(TypeRefIR('TreeItem')),
        'id': const TypeScalarIR(TypeScalarKind.uuid),
        'again': const TypeScalarIR(TypeScalarKind.uuid),
      });
      expect(property(models, 'TreeItem', 'children').type, const TypeListIR(TypeRefIR('TreeItem')));
      expect(property(models, 'Node', 'parent').type, const TypeRefIR('Node'));
    });
  });

  group('names', () {
    test('two schemas that would get one Dart name fail', () {
      final (:models, :problems) = readModels(
        ['parcel_line', 'ParcelLine'],
        r'''
    parcel_line: {type: object, properties: {}}
    ParcelLine: {type: object, properties: {}}
''',
      );
      expect(described(problems), [
        'error /components/schemas/ParcelLine: schema "parcel_line" and schema "ParcelLine" both map to ParcelLine',
      ]);
      expect(models.keys, ['parcel_line']);
    });

    test('an inline schema and a component schema with one name fail, whichever comes first', () {
      for (final order in [
        ['Parcel', 'ParcelLine'],
        ['ParcelLine', 'Parcel'],
      ]) {
        final (:problems, models: _) = readModels(order, r'''
    Parcel: {type: object, properties: {line: {type: object, properties: {sku: {type: string}}}}}
    ParcelLine: {type: object, properties: {code: {type: string}}}
''');
        expect(problems.single.message, contains('would both be the model ParcelLine'), reason: '$order');
      }
    });

    test('two properties with one Dart name: the second gets a dollar sign', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel: {type: object, properties: {a-b: {type: string}, aB: {type: string}}}
''',
      );
      expect(problems, isEmpty);
      expect((models['Parcel']! as SchemaObjectIR).properties.map((property) => property.dartName), ['aB', r'aB$']);
    });
    test(
      'a schema key that starts with a digit names a model that does not, and one without letters or digits fails',
      () {
        final (:models, :problems) = readModels(
          ['2faToken', '---'],
          '''
    2faToken: {type: object, properties: {}}
    '---': {type: object, properties: {}}
''',
        );
        expect(described(problems), [
          'error /components/schemas/---: the schema key "---" has no letter or digit to name a model after',
        ]);
        expect(models.keys, ['2faToken']);
        expect(models['2faToken']!.dartName, 'V2faToken');
      },
    );
  });

  group('enums', () {
    test('string values, null left out; another value fails', () {
      final (:models, :problems) = readModels(
        ['Size'],
        r'''
    Size: {type: [string, 'null'], enum: [S, 1, null, M]}
''',
      );
      expect(described(problems), ['error /components/schemas/Size: only string enums are supported, found 1']);
      expect((models['Size']! as SchemaEnumIR).values.map((value) => value.wire), ['S', 'M']);
    });

    test('an enum without a string value fails, once: Dart has no enum without values', () {
      final cases = {
        '{type: string, enum: S}': ['error /components/schemas/Size: enum must be a list of values'],
        '{type: string, enum: []}': ['error /components/schemas/Size: an enum needs at least one string value'],
        "{type: [string, 'null'], enum: [null]}": [
          'error /components/schemas/Size: an enum needs at least one string value',
        ],
        '{type: string, enum: [1, 2]}': [
          'error /components/schemas/Size: only string enums are supported, found 1',
          'error /components/schemas/Size: only string enums are supported, found 2',
        ],
      };
      for (final MapEntry(key: schema, value: expected) in cases.entries) {
        final (:models, :problems) = readModels(['Size'], '    Size: $schema\n');
        expect(described(problems), expected, reason: schema);
        expect((models['Size']! as SchemaEnumIR).values, isEmpty, reason: schema);
      }
    });

    test('a value listed twice is a warning, and the enum has it once', () {
      final (:models, :problems) = readModels(
        ['Size'],
        '''
    Size: {type: string, enum: [a, b, a, b, c]}
''',
      );
      expect(described(problems), [
        'warning /components/schemas/Size: the value "a" is listed twice; the enum has it once',
        'warning /components/schemas/Size: the value "b" is listed twice; the enum has it once',
      ]);
      expect((models['Size']! as SchemaEnumIR).values.map((value) => (value.wire, value.dartName)), [
        ('a', 'a'),
        ('b', 'b'),
        ('c', 'c'),
      ]);
    });
  });

  group('unions', () {
    test('need a propertyName', () {
      final (:models, :problems) = readModels(
        ['Shape'],
        r'''
    Shape: {oneOf: [{$ref: '#/components/schemas/Circle'}], discriminator: {}}
    Circle: {type: object, properties: {}}
''',
      );
      expect(described(problems), [
        'error /components/schemas/Shape/discriminator: the discriminator of a oneOf needs a propertyName',
      ]);
      expect((models['Shape']! as SchemaUnionIR).variants, isEmpty);
    });

    test('of schemas under components/schemas only, each a reference', () {
      final (:models, :problems) = readModels(
        ['Shape'],
        r'''
    Shape:
      oneOf:
        - {type: object, properties: {}}
        - $ref: '#/components/schemas/Holder/properties/inner'
        - $ref: '#/components/schemas/Gone'
        - $ref: '#/info'
        - $ref: '#/components/schemas/Circle'
      discriminator: {propertyName: kind}
    Holder: {type: object, properties: {inner: {type: object}}}
    Circle: {type: object, properties: {}}
''',
      );
      expect(described(problems), [
        'error /components/schemas/Shape/oneOf/0: every alternative of a oneOf with a discriminator must be a \$ref to '
            'an object schema',
        'error /components/schemas/Shape/oneOf/1: every alternative of a oneOf with a discriminator must be a schema '
            'of components/schemas',
        'error /components/schemas/Shape/oneOf/2: cannot resolve \$ref "#/components/schemas/Gone"',
        'error /components/schemas/Shape/oneOf/3: every alternative of a oneOf with a discriminator must be a schema '
            'of components/schemas',
      ]);
      final shape = models['Shape']! as SchemaUnionIR;
      expect(shape.variants.map((variant) => (variant.wire, variant.schema, variant.dartName)), [
        ('Circle', 'Circle', 'ShapeCircle'),
      ]);
    });

    test('of object schemas only: an enum, a union, a map or a scalar fails, and becomes no model', () {
      final (:models, :problems) = readModels(
        ['Shape'],
        r'''
    Shape:
      oneOf:
        - $ref: '#/components/schemas/Size'
        - $ref: '#/components/schemas/Inner'
        - $ref: '#/components/schemas/Labels'
        - $ref: '#/components/schemas/Code'
        - $ref: '#/components/schemas/Count'
        - $ref: '#/components/schemas/Codes'
        - $ref: '#/components/schemas/Anything'
        - $ref: '#/components/schemas/Either'
        - $ref: '#/components/schemas/AliasOfSize'
        - $ref: '#/components/schemas/Loop'
        - $ref: '#/components/schemas/Broken'
        - $ref: '#/components/schemas/Circle'
      discriminator: {propertyName: kind}
    Size: {type: string, enum: [S, M]}
    Inner: {oneOf: [{$ref: '#/components/schemas/Circle'}], discriminator: {propertyName: form}}
    Labels: {type: object, additionalProperties: {type: string}}
    Code: {type: string}
    Count: {type: [integer, 'null']}
    Codes: {type: array, items: {type: string}}
    Anything: {}
    Either: {type: [string, integer]}
    AliasOfSize: {$ref: '#/components/schemas/Size'}
    Loop: {$ref: '#/components/schemas/Loop'}
    Broken: {$ref: '#/components/schemas/Gone'}
    Circle: {type: object, properties: {}}
''',
      );
      String notAnObject(int index, String what) =>
          'error /components/schemas/Shape/oneOf/$index: every alternative of a oneOf with a discriminator must be a '
          '\$ref to an object schema; $what';
      expect(described(problems), [
        notAnObject(0, '"Size" is an enum'),
        notAnObject(1, '"Inner" is a union'),
        notAnObject(2, '"Labels" is a map'),
        notAnObject(3, '"Code" is a string'),
        notAnObject(4, '"Count" is an integer'),
        notAnObject(5, '"Codes" is an array'),
        notAnObject(6, '"Anything" is a schema without a type'),
        notAnObject(7, '"Either" is a schema of the types [string, integer]'),
        notAnObject(8, '"AliasOfSize" is an enum'),
        notAnObject(9, '"Loop" is a cycle of references'),
        'error /components/schemas/Broken: cannot resolve \$ref "#/components/schemas/Gone"',
        notAnObject(10, '"Broken" is a reference that cannot be resolved'),
      ]);
      expect((models['Shape']! as SchemaUnionIR).variants.map((variant) => variant.schema), ['Circle']);
      expect(models.keys, unorderedEquals(['Shape', 'Circle']));
    });

    test('an object is a schema with properties or allOf, of type object, or a reference to one', () {
      final (:models, :problems) = readModels(
        ['Shape'],
        r'''
    Shape:
      oneOf:
        - $ref: '#/components/schemas/Circle'
        - $ref: '#/components/schemas/Square'
        - $ref: '#/components/schemas/Free'
        - $ref: '#/components/schemas/Maybe'
        - $ref: '#/components/schemas/Composed'
        - $ref: '#/components/schemas/Round'
      discriminator: {propertyName: kind}
    Circle: {properties: {radius: {type: number}}}
    Square: {type: object}
    Free: {type: object, additionalProperties: true}
    Maybe: {type: [object, 'null']}
    Composed: {allOf: [{$ref: '#/components/schemas/Circle'}]}
    Round: {$ref: '#/components/schemas/Circle'}
''',
      );
      expect(problems, isEmpty);
      expect((models['Shape']! as SchemaUnionIR).variants.map((variant) => variant.schema), [
        'Circle',
        'Square',
        'Free',
        'Maybe',
        'Composed',
        'Round',
      ]);
      expect((models['Round']! as SchemaObjectIR).properties.single.wireName, 'radius');
    });

    test('a case that would get the name of a schema fails', () {
      final (:problems, models: _) = readModels(
        ['Shape', 'ShapeCircle'],
        r'''
    Shape: {oneOf: [{$ref: '#/components/schemas/Circle'}], discriminator: {propertyName: kind}}
    Circle: {type: object, properties: {}}
    ShapeCircle: {type: object, properties: {}}
''',
      );
      expect(described(problems), [
        'error /components/schemas/ShapeCircle: case "Circle" of "Shape" and schema "ShapeCircle" both map to '
            'ShapeCircle',
      ]);
    });

    test('a schema that has the name of a case first fails the case', () {
      final (:problems, models: _) = readModels(
        ['ShapeCircle', 'Shape'],
        r'''
    Shape: {oneOf: [{$ref: '#/components/schemas/Circle'}], discriminator: {propertyName: kind}}
    Circle: {type: object, properties: {}}
    ShapeCircle: {type: object, properties: {}}
''',
      );
      expect(described(problems), [
        'error /components/schemas/Shape/oneOf/0: schema "ShapeCircle" and case "Circle" of "Shape" both map to '
            'ShapeCircle',
      ]);
    });

    test('an inline union is a model named after where it is; it is a oneOf', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        shape: {oneOf: [{$ref: '#/components/schemas/Circle'}], discriminator: {propertyName: kind}}
        other: {anyOf: [{$ref: '#/components/schemas/Circle'}], discriminator: {propertyName: kind}}
    Circle: {type: object, properties: {}}
''',
      );
      expect(described(problems), [
        'error /components/schemas/Parcel/properties/other: a union must be a oneOf with a discriminator',
      ]);
      expect(property(models, 'Parcel', 'shape').type, const TypeRefIR('ParcelShape'));
      expect(property(models, 'Parcel', 'other').type, const TypeScalarIR(TypeScalarKind.json));
    });

    test('an anyOf with a discriminator fails as a component too, as it does inline (K2.8)', () {
      final (:models, :problems) = readModels(
        ['Shape'],
        r'''
    Shape: {anyOf: [{$ref: '#/components/schemas/Circle'}], discriminator: {propertyName: kind}}
    Circle: {type: object, properties: {}}
''',
      );
      expect(described(problems), ['error /components/schemas/Shape: a union must be a oneOf with a discriminator']);
      expect((models['Shape']! as SchemaUnionIR).variants, isEmpty);
      expect(models.keys, ['Shape']);
    });
    test('without alternatives fails: a union needs a variant', () {
      final (:models, :problems) = readModels(
        ['Shape'],
        '''
    Shape: {oneOf: [], discriminator: {propertyName: kind}}
''',
      );
      expect(described(problems), ['error /components/schemas/Shape: a union needs at least one variant']);
      expect((models['Shape']! as SchemaUnionIR).variants, isEmpty);
    });

    test('two variants with one discriminator value fail, and so do two values of one variant', () {
      final (:models, :problems) = readModels(
        ['Shape'],
        r'''
    Shape:
      oneOf:
        - $ref: '#/components/schemas/Circle'
        - $ref: '#/components/schemas/Round'
        - $ref: '#/components/schemas/Square'
      discriminator:
        propertyName: kind
        mapping:
          Round: '#/components/schemas/Circle'
          box: '#/components/schemas/Square'
          block: '#/components/schemas/Square'
    Circle: {type: object, properties: {}}
    Round: {type: object, properties: {}}
    Square: {type: object, properties: {}}
''',
      );
      expect(described(problems), [
        'error /components/schemas/Shape/discriminator/mapping: the discriminator values "box" and "block" both map '
            'to #/components/schemas/Square; a variant has one value',
        'error /components/schemas/Shape/oneOf/1: the variants "Circle" and "Round" both have the discriminator value '
            '"Round"',
      ]);
      final shape = models['Shape']! as SchemaUnionIR;
      expect(shape.variants.map((variant) => (variant.wire, variant.schema)), [('Round', 'Circle'), ('box', 'Square')]);
    });
  });

  group('wrappers keep what they say', () {
    test('an allOf of one part, and a schema or null, have the description and the bounds next to them', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        code: {allOf: [{$ref: '#/components/schemas/Code'}], description: The code., maxLength: 6}
        plain: {allOf: [{$ref: '#/components/schemas/Code'}]}
        address: {allOf: [{$ref: '#/components/schemas/Address'}], description: Where it goes.}
        inherited: {allOf: [{$ref: '#/components/schemas/Address'}]}
        maybe: {anyOf: [{$ref: '#/components/schemas/Code'}, {type: 'null'}], maxLength: 4, description: Or none.}
        either: {oneOf: [{type: 'null'}, {type: integer, minimum: 1}], maximum: 9}
    Code: {type: string, minLength: 2, maxLength: 8, description: A code.}
    Address: {type: object, description: An address., properties: {city: {type: string}}}
''',
      );
      expect(problems, isEmpty);
      expect(
        properties(
          models,
          'Parcel',
          ['code', 'plain', 'maybe'],
          (property) => (property.description, property.constraints.minLength, property.constraints.maxLength),
        ),
        {'code': ('The code.', 2, 6), 'plain': ('A code.', 2, 8), 'maybe': ('Or none.', 2, 4)},
      );
      final address = property(models, 'Parcel', 'address');
      expect(
        (address.description, address.type, property(models, 'Parcel', 'inherited').description),
        ('Where it goes.', const TypeRefIR('Address'), 'An address.'),
      );
      final (maybe, either) = (property(models, 'Parcel', 'maybe'), property(models, 'Parcel', 'either'));
      expect(
        (maybe.nullable, either.nullable, either.constraints.minimum, either.constraints.maximum),
        (true, true, 1, 9),
      );
    });

    test('a map with nullable values fails, as an array with nullable items does', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        v31: {type: object, additionalProperties: {type: [string, 'null']}}
        v30: {type: object, additionalProperties: {type: string, nullable: true}}
        reference: {additionalProperties: {anyOf: [{$ref: '#/components/schemas/Code'}, {type: 'null'}]}}
        fine: {type: object, additionalProperties: {type: string}}
    Code: {type: string}
''',
      );
      expect(described(problems), [
        for (final name in ['v31', 'v30', 'reference'])
          'error /components/schemas/Parcel/properties/$name/additionalProperties: nullable map values are not supported',
      ]);
      expect(property(models, 'Parcel', 'fine').type, const TypeMapIR(TypeScalarIR(TypeScalarKind.string)));
    });
    test('readOnly and writeOnly, through an alias, an allOf of one part and "a schema or null"', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      properties:
        createdAt: {$ref: '#/components/schemas/CreatedAt'}
        nested: {$ref: '#/components/schemas/Nested'}
        wrapped: {allOf: [{$ref: '#/components/schemas/Secret'}]}
        either: {anyOf: [{type: string, writeOnly: true}, {type: 'null'}]}
        own: {$ref: '#/components/schemas/Line', readOnly: true}
        plain: {$ref: '#/components/schemas/Line'}
    CreatedAt: {type: string, format: date-time, readOnly: true}
    Nested: {$ref: '#/components/schemas/CreatedAt'}
    Secret: {type: string, writeOnly: true}
    Line: {type: object, properties: {}}
''',
      );
      expect(problems, isEmpty);
      final flags = {
        for (final property in (models['Parcel']! as SchemaObjectIR).properties)
          property.wireName: (property.readOnly, property.writeOnly),
      };
      expect(flags, {
        'createdAt': (true, false),
        'nested': (true, false),
        'wrapped': (false, true),
        'either': (false, true),
        'own': (true, false),
        'plain': (false, false),
      });
    });

    test('a reference to a model that is nullable, read-only or write-only makes the property so', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      type: object
      required: [status, sealed, seal]
      properties:
        status: {$ref: '#/components/schemas/NullableStatus'}
        legacy: {$ref: '#/components/schemas/LegacyStatus'}
        sealed: {$ref: '#/components/schemas/Sealed'}
        seal: {$ref: '#/components/schemas/Seal'}
    NullableStatus: {type: [string, 'null'], enum: [open, closed]}
    LegacyStatus: {type: string, nullable: true, enum: [open]}
    Sealed: {type: object, readOnly: true, properties: {}}
    Seal: {type: object, writeOnly: true, properties: {}}
''',
      );
      expect(problems, isEmpty);
      expect(
        properties(models, 'Parcel', [
          'status',
          'legacy',
          'sealed',
          'seal',
        ], (p) => (p.nullable, p.readOnly, p.writeOnly)),
        {
          'status': (true, false, false),
          'legacy': (true, false, false),
          'sealed': (false, true, false),
          'seal': (false, false, true),
        },
      );
    });

    test('a part of allOf may describe or bound an inherited property, not change its type', () {
      final (:models, :problems) = readModels(
        ['Parcel'],
        r'''
    Parcel:
      allOf:
        - $ref: '#/components/schemas/Base'
        - type: object
          properties:
            size: {description: The size., maximum: 9}
            code: {type: string, readOnly: true}
            kind: {type: string}
    Base:
      type: object
      properties:
        size: {type: integer, format: int32, minimum: 1}
        code: {type: string}
        kind: {type: integer}
''',
      );
      expect(
        properties(models, 'Parcel', ['size', 'code', 'kind'], (p) => (p.type, p.readOnly, p.description)),
        {
          'size': (const TypeScalarIR(TypeScalarKind.int32), false, 'The size.'),
          'code': (const TypeScalarIR(TypeScalarKind.string), true, null),
          'kind': (const TypeScalarIR(TypeScalarKind.int64), false, null),
        },
      );
      final size = property(models, 'Parcel', 'size').constraints;
      expect((size.minimum, size.maximum), (1, 9));
      expect(described(problems), [
        'error /components/schemas/Parcel/allOf/1/properties/kind: the parts of allOf give this property another type '
            'than /components/schemas/Base/properties/kind does',
      ]);
    });
  });
}
