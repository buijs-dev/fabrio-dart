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
/// the contract property that they name for each of its properties, and which of them a converter or authored code
/// maps. See [ContractTyping].
final class ContractTypingSchema {
  /// The contract type or shape that the first entry of the schema maps it with.
  final String target;

  /// The contract property that the entries name for each property, by the name of the property.
  final Map<String, String> _mapped = {};

  /// The contract properties that a converter or authored code maps (M3.7, M2.5): their wire type is not theirs.
  final Set<String> _converted = {};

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

  /// The contract property that the property [wire] of the schema maps with, or null when no entry names one: equal
  /// names never correspond (M2.11).
  String? contractProperty(String wire) => _mapped[wire];

  /// Whether a converter or authored code maps the property [wire] of the schema, rather than it being the contract
  /// property as it is: the wire then has a type of its own, which the contract type does not make more precise.
  bool isConverted(String wire) => _converted.contains(contractProperty(wire));

  /// The contract property that the property [wire] of the schema maps with, resolved in [types]; null when the
  /// entries name none, or the contract type has no such property.
  ContractTypesPath? resolve(ContractTypes types, String wire) => switch (contractProperty(wire)) {
    null => null,
    final path => types.resolvePath(target, path),
  };

  /// The shape of [contract] that the schema maps with, or null when it maps with a contract type.
  Shape? shape(Contract contract) => switch (contract.shapes[target]) {
    final Shape shape => shape,
    _ => null,
  };

  /// Adds the names of [mapping], which maps the schema with [mapped], when that is the contract type or shape of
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
      // A `custom` key names the property of both sides.
      final path = switch (property.source) {
        MappingSourcePath(:final path) => path,
        _ => property.custom ? name : null,
      };
      if (path != null) {
        _mapped.addAll(schemaIsSource ? {path: name} : {name: path});
      }

      if (property.converter != null || property.custom) {
        _converted.add(schemaIsSource ? name : path ?? name);
      }
    }
  }
}
