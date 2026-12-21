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

import 'property_ir.dart';

/// A schema that becomes a Dart type of its own.
sealed class SchemaIR {
  /// The name under `components/schemas`, such as `Shipment`, or for an inline schema a name after where it is, such
  /// as `DecideShipmentDecision`.
  final String key;
  final String dartName;

  /// Where the schema is in its document.
  final String pointer;
  final String? description;

  const SchemaIR({
    required this.key,
    required this.dartName,
    required this.pointer,
    this.description,
  });
}

/// An object schema: a class with a property per property of the schema, those of its `allOf` included.
final class SchemaObjectIR extends SchemaIR {
  final List<PropertyIR> properties;

  const SchemaObjectIR({
    required super.key,
    required super.dartName,
    required super.pointer,
    required this.properties,
    super.description,
  });
}

/// One value of an [SchemaEnumIR].
final class SchemaEnumValueIR {
  final String wire;
  final String dartName;

  const SchemaEnumValueIR(
    this.wire,
    this.dartName,
  );
}

/// A string enum.
final class SchemaEnumIR extends SchemaIR {
  final List<SchemaEnumValueIR> values;

  /// A value that is not a member is kept, not rejected (K2.7): from the contract type the schema maps to.
  final bool extensible;

  const SchemaEnumIR({
    required super.key,
    required super.dartName,
    required super.pointer,
    required this.values,
    this.extensible = false,
    super.description,
  });
}

/// One variant of a [SchemaUnionIR]: the object schema [schema], told apart by the discriminator value [wire].
final class SchemaUnionVariantIR {
  final String wire;
  final String schema;
  final String dartName;

  const SchemaUnionVariantIR({
    required this.wire,
    required this.schema,
    required this.dartName,
  });
}

/// A `oneOf` of object schemas with a `discriminator` (K2.8): a sealed class with a case per variant.
final class SchemaUnionIR extends SchemaIR {
  final String discriminator;
  final List<SchemaUnionVariantIR> variants;

  const SchemaUnionIR({
    required super.key,
    required super.dartName,
    required super.pointer,
    required this.discriminator,
    required this.variants,
    super.description,
  });
}
