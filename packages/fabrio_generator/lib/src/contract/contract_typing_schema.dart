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

import 'package:rialto_generator/rialto_generator.dart';

import 'contract_typing.dart';

/// What the entries of `mappings` say of one schema of an OpenAPI source: the contract type or shape it maps with,
/// and the contract property of each of its properties that they rename. See [ContractTyping].
final class ContractTypingSchema {
  /// The contract type or shape that the first entry of the schema maps it with.
  final String target;

  /// The contract property of each property that the entries rename, by the name of the property.
  final Map<String, String> _renamed = {};

  ContractTypingSchema(
    this.target,
  );

  /// Of each schema of [source] that an entry of `mappings` of [contract] maps, by its key under
  /// `components/schemas`, what the entries say of it.
  static Map<String, ContractTypingSchema> read(Contract contract, String source) {
    final schemas = <String, ContractTypingSchema>{};
    for (final mapping in contract.mappings.whereType<Mapping>()) {
      final asSource = ContractTyping.schemaKey(source, mapping.source);
      final key = asSource ?? ContractTyping.schemaKey(source, mapping.target);
      if (key != null) {
        final target = asSource == null ? mapping.source : mapping.target;
        schemas
            .putIfAbsent(key, () => ContractTypingSchema(target))
            ._add(mapping, target, schemaIsSource: asSource != null);
      }
    }

    return schemas;
  }

  /// The contract property that the property [wire] of the schema maps with.
  String contractProperty(String wire) => _renamed[wire] ?? wire;

  /// The contract property that the property [wire] of the schema maps with, resolved in [types]; null when the
  /// contract type has no such property.
  ContractTypesPath? resolve(ContractTypes types, String wire) => types.resolvePath(target, contractProperty(wire));

  /// The shape of [contract] that the schema maps with, or null when it maps with a contract type.
  Shape? shape(Contract contract) => switch (contract.shapes[target]) {
    final Shape shape => shape,
    _ => null,
  };

  /// Adds the renames of [mapping], which maps the schema with [mapped], when that is the contract type or shape of
  /// the schema: an entry with another one, such as a projection, names the properties of that. The schema is the
  /// source of [mapping] when [schemaIsSource], else its target.
  void _add(
    Mapping mapping,
    String mapped, {
    required bool schemaIsSource,
  }) {
    if (mapped != target) {
      return;
    }

    for (final MapEntry(key: name, value: property) in mapping.properties.entries) {
      if (property.source case MappingSourcePath(:final path)) {
        _renamed.addAll(schemaIsSource ? {path: name} : {name: path});
      }
    }
  }
}
