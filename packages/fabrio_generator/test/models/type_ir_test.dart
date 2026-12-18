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

import 'package:fabrio_generator/src/models/type_ir.dart';
import 'package:test/test.dart';

void main() {
  test('a type is a value, and shows itself as the contract writes it', () {
    const types = <TypeIR>[
      TypeScalarIR(TypeScalarKind.int64),
      TypeScalarIR(TypeScalarKind.int64, string: true),
      TypeRefIR('Line'),
      TypeListIR(TypeRefIR('Line')),
      TypeListIR(TypeRefIR('Line'), unique: true),
      TypeMapIR(TypeScalarIR(TypeScalarKind.date)),
      TypeMapIR(null),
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
      TypeScalarIR(TypeScalarKind.values.byName('int64')),
      TypeScalarIR(TypeScalarKind.values.byName('int64'), string: true),
      TypeRefIR(String.fromCharCodes('Line'.codeUnits)),
      TypeListIR(TypeRefIR(String.fromCharCodes('Line'.codeUnits))),
      TypeListIR(TypeRefIR(String.fromCharCodes('Line'.codeUnits)), unique: true),
      TypeMapIR(TypeScalarIR(TypeScalarKind.values.byName('date'))),
      TypeMapIR(null),
    ];
    for (final (index, type) in types.indexed) {
      for (final (other, copy) in copies.indexed) {
        expect(type == copy, index == other, reason: '$type and $copy');
      }

      expect(type.hashCode, copies[index].hashCode, reason: '$type');
    }
  });
}
