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

import 'contract_terms.dart';

/// What the contract says about the schemas of one OpenAPI source through its `mappings` (M): the contract type of a
/// property, such as `decimal(8,3)` where OpenAPI only says `number`; whether an enum is extensible (K2.7); and the
/// descriptions, which win over those of OpenAPI (K3.2).
///
/// A schema maps with the contract type or shape on the other side of its entry, whichever side it is on. A property
/// of the schema maps with the contract property of the same name, or with the one its entry names: with the schema as
/// the source, `note: {source: deliveryNote}` maps the schema's `deliveryNote` with `note`, also along a path into a
/// child of the target (M2.10); with the schema as the target, it maps the schema's `note` with `deliveryNote`. When
/// several entries map one schema, the first one in the contract names its contract type, and only the entries with
/// that type rename its properties: an entry with another type, such as a projection, names the properties of that.
final class ContractTyping {
  final Contract contract;
  final ContractTypes _types;

  /// The contract type or shape of each schema, by its key under `components/schemas`.
  final Map<String, String> _targets = {};

  /// Of each schema, the contract property of each property that its entries name, by the name of the property.
  final Map<String, Map<String, String>> _renamed = {};

  /// Reads the entries of `mappings` of [contract] that map a schema of [source].
  ContractTyping(
    this.contract,
    String source,
  ) : _types = ContractTypes(contract) {
    for (final mapping in contract.mappings.whereType<Mapping>()) {
      final asSource = schemaKey(source, mapping.source);
      final key = asSource ?? schemaKey(source, mapping.target);
      if (key == null) {
        continue;
      }

      final target = asSource == null ? mapping.source : mapping.target;
      if (_targets.putIfAbsent(key, () => target) != target) {
        continue;
      }

      final renamed = _renamed.putIfAbsent(key, () => {});
      for (final MapEntry(key: name, value: property) in mapping.properties.entries) {
        if (property.source case MappingSourcePath(:final path)) {
          renamed.addAll(asSource == null ? {name: path} : {path: name});
        }
      }
    }
  }

  /// The key under `components/schemas` of [reference] when it is a schema of [source], such as `Shipment` of
  /// `api#/components/schemas/Shipment`; null for any other reference, such as a contract type.
  static String? schemaKey(String source, String reference) {
    final prefix = '$source#${OpenApiValue.schemaPointer}';
    if (!reference.startsWith(prefix)) {
      return null;
    }

    final key = reference.substring(prefix.length);
    return key.contains('/') ? null : key.replaceAll('~1', '/').replaceAll('~0', '~');
  }

  /// The contract type of the property [wire] of the schema [schema]; null when no entry maps the schema, or when the
  /// contract type has no such property.
  TypeExpression? propertyType(String schema, String wire) => _resolve(schema, wire)?.property.type;

  /// The `description` of the contract type or shape that the schema [schema] maps with, or null.
  String? typeDescription(String schema) => switch (_targets[schema]) {
    null => null,
    final target => contract.types[target]?.description ?? _shape(target)?.description,
  };

  /// The `description` of the contract property that the property [wire] of the schema [schema] maps with, or null.
  /// A shape gives its own one, else that of its source.
  String? propertyDescription(String schema, String wire) {
    final target = _targets[schema];
    if (target == null) {
      return null;
    }

    final own = _shape(target)?.properties[_contractProperty(schema, wire)]?.json[ContractKey.description];
    return own is String ? own : _resolve(schema, wire)?.property.description;
  }

  /// Whether the schema [schema] maps with an extensible enum (K2.7).
  bool extensibleEnum(String schema) => switch (contract.types[_targets[schema]]) {
    TypeDeclarationEnum(:final extensible) => extensible,
    _ => false,
  };

  ContractTypesPath? _resolve(String schema, String wire) => switch (_targets[schema]) {
    null => null,
    final target => _types.resolvePath(target, _contractProperty(schema, wire)),
  };

  String _contractProperty(String schema, String wire) => _renamed[schema]?[wire] ?? wire;

  Shape? _shape(String name) => switch (contract.shapes[name]) {
    final Shape shape => shape,
    _ => null,
  };
}
