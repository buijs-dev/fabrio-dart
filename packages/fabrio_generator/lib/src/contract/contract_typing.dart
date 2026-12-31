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
import 'contract_typing_schema.dart';

/// What the contract says about the schemas of one OpenAPI source through its `mappings` (M): the contract type of a
/// property, such as `decimal(8,3)` where OpenAPI only says `number`; whether an enum is extensible (K2.7); and the
/// descriptions, which win over those of OpenAPI (K3.2).
///
/// A schema maps with the contract type or shape on the other side of its entry, whichever side it is on. A property
/// of the schema maps with the contract property that its entry names, and with none when no entry names it, as equal
/// names never correspond (M2.11): with the schema as the source, `note: {source: deliveryNote}` maps the schema's `deliveryNote` with `note`, also along a path into a
/// child of the target (M2.10); with the schema as the target, it maps the schema's `note` with `deliveryNote`. When
/// several entries map one schema, the first one in the contract names its contract type, and only the entries with
/// that type name its properties: an entry with another type, such as a projection, names the properties of that.
final class ContractTyping {
  final Contract contract;
  final ContractTypes _types;

  /// What the entries of `mappings` say of each schema, by its key under `components/schemas`.
  final Map<String, ContractTypingSchema> _schemas;

  /// Reads the entries of `mappings` of [contract] that map a schema of [source].
  ContractTyping(
    this.contract,
    String source,
  ) : _types = ContractTypes(contract),
      _schemas = ContractTypingSchema.read(contract, source);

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

  /// The contract type of the property [wire] of the schema [schema]; null when no entry maps the schema, when the
  /// contract type has no such property, or when a converter or authored code maps it: its wire type is then the one
  /// OpenAPI gives.
  TypeExpression? propertyType(String schema, String wire) => switch (_schemas[schema]) {
    final mapped? when !mapped.isConverted(wire) => mapped.resolve(_types, wire)?.property.type,
    _ => null,
  };

  /// The `description` of the contract type or shape that the schema [schema] maps with, or null.
  String? typeDescription(String schema) => switch (_schemas[schema]) {
    null => null,
    final mapped => contract.types[mapped.target]?.description ?? mapped.shape(contract)?.description,
  };

  /// The `description` of the contract property that the property [wire] of the schema [schema] maps with, or null.
  /// A shape gives its own one, else that of its source.
  String? propertyDescription(String schema, String wire) {
    final mapped = _schemas[schema];
    if (mapped == null) {
      return null;
    }

    final own = mapped.shape(contract)?.properties[mapped.contractProperty(wire)]?.json[ContractKey.description];
    return own is String ? own : mapped.resolve(_types, wire)?.property.description;
  }

  /// Whether the schema [schema] maps with an extensible enum (K2.7).
  bool extensibleEnum(String schema) => switch (contract.types[_schemas[schema]?.target]) {
    TypeDeclarationEnum(:final extensible) => extensible,
    _ => false,
  };
}
