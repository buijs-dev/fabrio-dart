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

import 'package:fabrio_generator/fabrio_generator.dart';
import 'package:test/test.dart';

void main() {
  test('ApiIR shows its fields and the keys of its schemas, so that a failing expectation says which one differs', () {
    const api = ApiIR(source: 'api', suffix: 'V2', basePath: '/v2');
    expect('$api', 'ApiIR(api, suffix: "V2", basePath: "/v2", schemas: ())');
    const square = ObjectSchemaIR(
      key: 'Square',
      dartName: 'Square',
      pointer: '/components/schemas/Square',
      properties: [],
    );
    expect(
      '${const ApiIR(source: 'api', suffix: '', basePath: '', schemas: {'Square': square})}',
      'ApiIR(api, suffix: "", basePath: "", schemas: (Square))',
    );
  });

  test('a type is a value, and shows itself as the contract writes it', () {
    const types = <TypeIR>[
      ScalarTypeIR(ScalarKind.int64),
      ScalarTypeIR(ScalarKind.int64, string: true),
      RefTypeIR('Line'),
      ListTypeIR(RefTypeIR('Line')),
      ListTypeIR(RefTypeIR('Line'), unique: true),
      MapTypeIR(ScalarTypeIR(ScalarKind.date)),
      MapTypeIR(null),
    ];
    expect(types.map((type) => '$type'), [
      'int64',
      'int64 as string',
      'ref(Line)',
      'list<ref(Line)>',
      'set<ref(Line)>',
      'map<date>',
      'map<json>',
    ]);
    // Built at run time, so that each is equal to the constant without being identical to it.
    final copies = [
      ScalarTypeIR(ScalarKind.values.byName('int64')),
      ScalarTypeIR(ScalarKind.values.byName('int64'), string: true),
      RefTypeIR(String.fromCharCodes('Line'.codeUnits)),
      ListTypeIR(RefTypeIR(String.fromCharCodes('Line'.codeUnits))),
      ListTypeIR(RefTypeIR(String.fromCharCodes('Line'.codeUnits)), unique: true),
      MapTypeIR(ScalarTypeIR(ScalarKind.values.byName('date'))),
      MapTypeIR(null),
    ];
    for (final (index, type) in types.indexed) {
      for (final (other, copy) in copies.indexed) {
        expect(type == copy, index == other, reason: '$type and $copy');
      }

      expect(type.hashCode, copies[index].hashCode, reason: '$type');
    }
  });

  test('ClientIR holds the name and the APIs in their order', () {
    const apis = [ApiIR(source: 'b', suffix: 'B', basePath: ''), ApiIR(source: 'a', suffix: 'A', basePath: '/a')];
    const ir = ClientIR(name: 'shipment', apis: apis);
    expect(ir.name, 'shipment');
    expect(ir.apis.map((api) => api.source), ['b', 'a']);
  });
}
