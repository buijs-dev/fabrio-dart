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

import 'package:fabrio_generator/src/contract/client_ir.dart';
import 'package:fabrio_generator/src/models/schema_ir.dart';
import 'package:test/test.dart';

void main() {
  test('ApiIR shows its fields and the keys of its schemas, so that a failing expectation says which one differs', () {
    const api = ApiIR(source: 'api', suffix: 'V2', basePath: '/v2');
    expect('$api', 'ApiIR(api, suffix: "V2", basePath: "/v2", schemas: ())');
    const square = SchemaObjectIR(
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

  test('ClientIR holds the name and the APIs in their order', () {
    const apis = [ApiIR(source: 'b', suffix: 'B', basePath: ''), ApiIR(source: 'a', suffix: 'A', basePath: '/a')];
    const ir = ClientIR(name: 'shipment', apis: apis);
    expect(ir.name, 'shipment');
    expect(ir.apis.map((api) => api.source), ['b', 'a']);
  });
}
