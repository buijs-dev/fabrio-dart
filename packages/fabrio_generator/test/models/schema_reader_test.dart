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
import 'package:fabrio_generator/src/models/property_ir.dart';
import 'package:fabrio_generator/src/models/type_ir.dart';
import 'package:fabrio_generator/src/pipeline/problem.dart';

import '../documents.dart';

/// An OpenAPI document with the schemas [schemas], written at the indentation of `components/schemas`.
String openApi(String schemas) => '''
openapi: 3.1.0
info: {title: models, version: 1.0.0}
paths: {}
components:
  schemas:
$schemas''';

/// `mappings` that map each schema of [schemas], by its escaped key, with a contract type, toward the contract.
String mapped(List<String> schemas) => [
  'mappings:',
  for (final (index, schema) in schemas.indexed)
    '  - {source: api#/components/schemas/$schema, target: Model$index, direction: toTarget}',
].join('\n');

/// The models of source `api` when the contract maps [schemas] of the OpenAPI [document], and the problems.
({Map<String, SchemaIR> models, List<Problem> problems}) readModels(
  List<String> schemas,
  String document, {
  String contract = '',
  Map<String, String> options = const {},
}) {
  final (:ir, :problems) = readText('$contract\n${mapped(schemas)}\n', openApi(document), options);
  return (models: ir.apis.single.schemas, problems: problems);
}

/// The type of property [name] of the object model [key].
PropertyIR property(Map<String, SchemaIR> models, String key, String name) =>
    (models[key]! as SchemaObjectIR).properties.singleWhere((property) => property.wireName == name);

/// What [select] reads of each property [names] of the object model [key], by its name.
Map<String, Object?> properties(
  Map<String, SchemaIR> models,
  String key,
  List<String> names,
  Object? Function(PropertyIR property) select,
) => {for (final name in names) name: select(property(models, key, name))};

/// Each problem as its severity, message and pointer.
List<String> described(List<Problem> problems) => [
  for (final problem in problems) '${problem.severity.name} ${problem.location.pointer}: ${problem.message}',
];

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
  });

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
        contract: r'''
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
          'weight': const TypeScalarIR(TypeScalarKind.decimal),
          'exact': const TypeScalarIR(TypeScalarKind.decimal, string: true),
          'count': const TypeScalarIR(TypeScalarKind.int32),
          'at': const TypeScalarIR(TypeScalarKind.offsetDateTime),
          'days': const TypeListIR(TypeScalarIR(TypeScalarKind.date)),
          'codes': const TypeListIR(TypeScalarIR(TypeScalarKind.uuid)),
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

    test('a schema in several entries has the type of the first, and only its renames and those of the same type', () {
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
      for (final name in ['grams', 'weight']) {
        final constraints = property(models, 'Parcel', name).constraints;
        expect((constraints.precision, constraints.scale), (8, 3), reason: name);
      }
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
        dateTime: {type: string, format: date-time}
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
        'time': TypeScalarKind.time,
        'dateTime': TypeScalarKind.dateTime,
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
        contract: r'''
types:
  Model0:
    kind: value
    properties:
      due: {type: 'map<string, date>'}
      weights: {type: 'map<string, decimal(8,3)>'}
''',
      );
      expect(problems, isEmpty);
      expect(property(models, 'Parcel', 'due').type, const TypeMapIR(TypeScalarIR(TypeScalarKind.date)));
      expect(
        property(models, 'Parcel', 'weights').type,
        const TypeMapIR(TypeScalarIR(TypeScalarKind.decimal, string: true)),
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
  });
}
