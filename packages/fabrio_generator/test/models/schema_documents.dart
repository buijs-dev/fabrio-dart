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

import 'package:fabrio_generator/src/models/schema_ir.dart';
import 'package:fabrio_generator/src/models/property_ir.dart';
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

/// `mappings` that map each schema of [schemas], by its escaped key, with a contract type, toward the contract. Each
/// property of [names] maps with the contract property of that name.
String mapped(
  List<String> schemas, {
  List<String> names = const [],
}) => [
  'mappings:',
  for (final (index, schema) in schemas.indexed)
    '  - {source: api#/components/schemas/$schema, target: Model$index, direction: toTarget, '
        'properties: {${[for (final name in names) '$name: {source: $name}'].join(', ')}}}',
].join('\n');

/// The models of source `api` when the contract maps [schemas] of the OpenAPI [document], and the problems. The
/// [contract] adds its `types`, and the mapping names the properties `names`.
({Map<String, SchemaIR> models, List<Problem> problems}) readModels(
  List<String> schemas,
  String document, {
  ({String types, List<String> names}) contract = (types: '', names: const []),
  Map<String, String> options = const {},
}) {
  final (:ir, :problems) = readText(
    '${contract.types}\n${mapped(schemas, names: contract.names)}\n',
    openApi(document),
    options,
  );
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
